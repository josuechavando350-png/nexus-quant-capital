// SPDX-License-Identifier: MIT
pragma solidity 0.8.13;

import {Test, stdError} from "forge-std/Test.sol";
import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";

import {Black} from "contracts/Black.sol";
import {PermissionsRegistry} from "contracts/PermissionsRegistry.sol";
import {TokenHandler} from "contracts/TokenHandler.sol";
import {VotingEscrow} from "contracts/VotingEscrow.sol";
import {RewardsDistributor} from "contracts/RewardsDistributor.sol";
import {PairGenerator} from "contracts/PairGenerator.sol";
import {PairFactory} from "contracts/factories/PairFactory.sol";
import {GaugeFactory} from "contracts/factories/GaugeFactory.sol";
import {GaugeManager} from "contracts/GaugeManager.sol";
import {VoterV3} from "contracts/VoterV3.sol";
import {MinterUpgradeable} from "contracts/MinterUpgradeable.sol";
import {BribeFactoryV3} from "contracts/factories/BribeFactoryV3.sol";
import {AutoVotingEscrowManager} from "contracts/AVM/AutoVotingEscrowManager.sol";
import {SetterTopNPoolsStrategy} from "contracts/SetterTopNPoolsStrategy.sol";
import {SetterVoteWeightStrategy} from "contracts/SetterVoteWeightStrategy.sol";
import {BlackTimeLibrary} from "contracts/libraries/BlackTimeLibrary.sol";

contract MockERC20 is ERC20 {
    constructor(string memory n) ERC20(n, n) {}
    function mint(address to, uint256 a) external { _mint(to, a); }
}

/// Despliegue real del sistema (sin mocks de logica): Black, VE, RewardsDistributor, PairFactory, GaugeFactory,
/// GaugeManager, VoterV3, Minter, BribeFactory, AVM manager + estrategias. address(this) es team/multisig/gobernanza.
abstract contract BlackholeBase is Test {
    uint256 internal constant WEEK = 1800; // = BlackTimeLibrary.WEEK (en alcance)
    uint256 internal constant MAXTIME = 86400 * 365 * 4; // = MAX_LOCK_DURATION

    Black internal black;
    PermissionsRegistry internal pr;
    TokenHandler internal th;
    VotingEscrow internal ve;
    RewardsDistributor internal rd;
    PairFactory internal pf;
    GaugeFactory internal gf;
    GaugeManager internal gm;
    VoterV3 internal voter;
    MinterUpgradeable internal minter;
    BribeFactoryV3 internal bf;
    AutoVotingEscrowManager internal avmMgr;
    MockERC20 internal tokA;
    MockERC20 internal tokB;
    address internal pair;
    address internal gauge;
    address internal intBribe;
    address internal extBribe;

    function _deploy() internal {
        // tiempo y bloque realistas (Avalanche): timestamp ~1.75e9, bloque ~6e7
        vm.warp(1_750_000_000 - (1_750_000_000 % WEEK) + 600);
        vm.roll(60_000_000);

        black = new Black();
        black.initialMint(address(this)); // 500M BLACK

        pr = new PermissionsRegistry();
        pr.setRoleFor(address(this), "GOVERNANCE");
        pr.setRoleFor(address(this), "VOTER_ADMIN");
        pr.setRoleFor(address(this), "GAUGE_ADMIN");
        pr.setRoleFor(address(this), "GENESIS_MANAGER");

        th = new TokenHandler(address(pr));
        ve = new VotingEscrow(address(black), address(0), address(0));
        rd = new RewardsDistributor(address(ve));

        PairGenerator pg = new PairGenerator();
        pf = new PairFactory();
        pf.initialize(address(pg));
        gf = new GaugeFactory();
        gf.initialize(address(pr));

        gm = new GaugeManager();
        gm.initialize(address(ve), address(th), address(gf), address(0xC1), address(pf), address(0xC2), address(pr));

        voter = new VoterV3();
        voter.initialize(address(ve), address(th), address(gm), address(pr));

        minter = new MinterUpgradeable();
        minter.initialize(address(gm), address(ve), address(rd));
        black.setMinter(address(minter));
        rd.setDepositor(address(minter));

        gm.setVoter(address(voter));
        gm.setMinter(address(minter));
        ve.setVoter(address(voter));

        bf = new BribeFactoryV3();
        bf.initialize(address(voter), address(gm), address(pr), address(th));
        gm.setBribeFactory(address(bf));

        avmMgr = new AutoVotingEscrowManager();
        avmMgr.initialize(address(ve), address(voter), address(rd));
        ve.setAVM(address(avmMgr));
        voter.setAVM();
        rd.setAVM(address(avmMgr));
        gm.setAVM(address(avmMgr));

        // Pool + gauge reales
        tokA = new MockERC20("A");
        tokB = new MockERC20("B");
        address[] memory toks = new address[](2);
        toks[0] = address(tokA);
        toks[1] = address(tokB);
        th.whitelistTokens(toks);
        th.whitelistConnector(address(tokA));
        pair = pf.createPair(address(tokA), address(tokB), false);
        (gauge, intBribe, extBribe) = gm.createGauge(pair, 0);

        // minter listo para emitir
        address[] memory c = new address[](0);
        uint256[] memory a = new uint256[](0);
        minter._initialize(c, a, 0);
    }

    function _lock(address who, uint256 amount, uint256 dur, bool sm) internal returns (uint256 id) {
        black.transfer(who, amount);
        vm.startPrank(who);
        black.approve(address(ve), amount);
        id = ve.create_lock(amount, dur, sm);
        vm.stopPrank();
    }

    function _toEpochStart(uint256 extra) internal {
        uint256 next = block.timestamp - (block.timestamp % WEEK) + WEEK;
        vm.warp(next + extra);
        vm.roll(block.number + 100);
    }

    function _setupAVMStrategies() internal {
        avmMgr.setTopN(5);
        SetterTopNPoolsStrategy tops = new SetterTopNPoolsStrategy(address(voter), address(avmMgr));
        SetterVoteWeightStrategy ws = new SetterVoteWeightStrategy(address(avmMgr));
        avmMgr.setTopPoolsStrategy(address(tops));
        avmMgr.setVoteWeightStrategy(address(ws));
        address[] memory pools = new address[](1);
        pools[0] = pair;
        uint256[] memory w = new uint256[](1);
        w[0] = 100;
        tops.setTopNPools(pools);
        ws.setVoteWeights(w);
    }
}
