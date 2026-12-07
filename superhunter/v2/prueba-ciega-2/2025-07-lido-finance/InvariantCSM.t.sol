// SPDX-License-Identifier: GPL-3.0
pragma solidity 0.8.24;

// SUPERHUNTER v2 - fuzz de invariantes sobre el stack real (CSModule + CSAccounting + registry +
// exit penalties + gate). Reglas de la plantilla: testigo que no pierde, solvencia, topes (bono
// requerido tras cada reclamo), contabilidad de la cola.
import "forge-std/Test.sol";
import { NexusStack } from "./NexusStack.sol";
import { InvariantAsserts } from "../helpers/InvariantAsserts.sol";
import { CSModule } from "../../src/CSModule.sol";
import { CSAccounting } from "../../src/CSAccounting.sol";
import { NodeOperator, NodeOperatorManagementProperties, ValidatorWithdrawalInfo } from "../../src/interfaces/ICSModule.sol";
import { ICSAccounting } from "../../src/interfaces/ICSAccounting.sol";
import { LidoMock } from "../helpers/mocks/LidoMock.sol";

contract CSMHandler is Test {
    CSModule internal csm;
    CSAccounting internal accounting;
    LidoMock internal stETH;
    address internal owner;
    address[3] internal actors = [address(0xB0B0), address(0x5AB07EAD0), address(0xA7AC4E7E)];
    uint256 internal keyNonce = 1000;

    uint256 public claimViolations;
    uint256 public calls;

    constructor(CSModule _csm, CSAccounting _acc, LidoMock _steth) {
        csm = _csm;
        accounting = _acc;
        stETH = _steth;
        owner = msg.sender;
    }

    function _keys(uint256 n) internal returns (bytes memory k, bytes memory s) {
        for (uint256 i; i < n; ++i) {
            bytes memory idx = abi.encodePacked(++keyNonce);
            k = bytes.concat(k, new bytes(48 - idx.length), idx);
            s = bytes.concat(s, new bytes(96 - idx.length), idx);
        }
    }

    function _no(uint256 seed) internal view returns (bool ok, uint256 noId) {
        uint256 cnt = csm.getNodeOperatorsCount();
        if (cnt <= 1) return (false, 0); // 0 es el testigo
        return (true, 1 + (seed % (cnt - 1)));
    }

    function createNO(uint256 actorSeed, uint256 keys) external {
        calls++;
        keys = bound(keys, 1, 6);
        address a = actors[actorSeed % 3];
        uint256 noId = csm.getNodeOperatorsCount();
        vm.prank(owner);
        csm.createNodeOperator(a, NodeOperatorManagementProperties(address(0), address(0), false), address(0));
        uint256 amount = accounting.getRequiredBondForNextKeys(noId, keys);
        (bytes memory k, bytes memory s) = _keys(keys);
        vm.deal(owner, amount);
        vm.prank(owner);
        csm.addValidatorKeysETH{ value: amount }(a, noId, keys, k, s);
    }

    function addKeys(uint256 seed, uint256 keys) external {
        calls++;
        (bool ok, uint256 noId) = _no(seed);
        if (!ok) return;
        keys = bound(keys, 1, 5);
        address m = csm.getNodeOperator(noId).managerAddress;
        uint256 amount = accounting.getRequiredBondForNextKeys(noId, keys);
        (bytes memory k, bytes memory s) = _keys(keys);
        vm.deal(m, amount);
        vm.prank(m);
        try csm.addValidatorKeysETH{ value: amount }(m, noId, keys, k, s) {} catch {}
    }

    function deposit(uint256 count) external {
        calls++;
        (, , uint256 depositable) = csm.getStakingModuleSummary();
        if (depositable == 0) return;
        count = bound(count, 1, depositable);
        vm.prank(owner);
        csm.obtainDepositData(count, "");
    }

    function removeKeys(uint256 seed, uint256 count) external {
        calls++;
        (bool ok, uint256 noId) = _no(seed);
        if (!ok) return;
        NodeOperator memory no = csm.getNodeOperator(noId);
        uint256 nonDep = no.totalAddedKeys - no.totalDepositedKeys;
        if (nonDep == 0) return;
        count = bound(count, 1, nonDep);
        vm.prank(no.managerAddress);
        csm.removeKeys(noId, no.totalDepositedKeys, count);
    }

    function topUp(uint256 seed, uint256 amount) external {
        calls++;
        (bool ok, uint256 noId) = _no(seed);
        if (!ok) return;
        amount = bound(amount, 1, 5 ether);
        vm.deal(address(this), amount);
        accounting.depositETH{ value: amount }(noId);
    }

    function claim(uint256 seed, uint256 amount, uint8 kind) external {
        calls++;
        (bool ok, uint256 noId) = _no(seed);
        if (!ok) return;
        address m = csm.getNodeOperator(noId).managerAddress;
        amount = bound(amount, 0, 10 ether);
        bool okc;
        vm.startPrank(m);
        if (kind % 3 == 0) {
            try accounting.claimRewardsStETH(noId, amount, 0, new bytes32[](0)) { okc = true; } catch {}
        } else if (kind % 3 == 1) {
            try accounting.claimRewardsWstETH(noId, amount, 0, new bytes32[](0)) { okc = true; } catch {}
        } else {
            try accounting.claimRewardsUnstETH(noId, amount, 0, new bytes32[](0)) { okc = true; } catch {}
        }
        vm.stopPrank();
        // tope: si el reclamo paso, el bono sigue cubriendo lo requerido (10 wei de tolerancia)
        if (okc) {
            (uint256 cur, uint256 req) = accounting.getBondSummary(noId);
            if (cur + 10 < req) claimViolations++;
        }
    }

    function withdraw(uint256 seed, uint256 keySeed, uint256 amount) external {
        calls++;
        (bool ok, uint256 noId) = _no(seed);
        if (!ok) return;
        NodeOperator memory no = csm.getNodeOperator(noId);
        if (no.totalDepositedKeys == 0) return;
        uint256 keyIndex = keySeed % no.totalDepositedKeys;
        amount = bound(amount, 20 ether, 33 ether);
        ValidatorWithdrawalInfo[] memory infos = new ValidatorWithdrawalInfo[](1);
        infos[0] = ValidatorWithdrawalInfo(noId, keyIndex, amount);
        vm.prank(owner);
        csm.submitWithdrawals(infos);
    }

    function elPenalty(uint256 seed, uint256 amount, uint8 action) external {
        calls++;
        (bool ok, uint256 noId) = _no(seed);
        if (!ok) return;
        amount = bound(amount, 1, 3 ether);
        vm.startPrank(owner);
        if (action % 3 == 0) {
            csm.reportELRewardsStealingPenalty(noId, bytes32(0), amount);
        } else if (action % 3 == 1) {
            uint256 locked = accounting.getActualLockedBond(noId);
            if (locked > 0) csm.cancelELRewardsStealingPenalty(noId, bound(amount, 1, locked));
        } else {
            uint256[] memory ids = new uint256[](1);
            ids[0] = noId;
            csm.settleELRewardsStealingPenalty(ids);
        }
        vm.stopPrank();
    }

    function compensate(uint256 seed, uint256 amount) external {
        calls++;
        (bool ok, uint256 noId) = _no(seed);
        if (!ok) return;
        uint256 locked = accounting.getActualLockedBond(noId);
        if (locked == 0) return;
        amount = bound(amount, 1, locked);
        address m = csm.getNodeOperator(noId).managerAddress;
        vm.deal(m, amount);
        vm.prank(m);
        csm.compensateELRewardsStealingPenalty{ value: amount }(noId);
    }

    function clean(uint256 maxItems) external {
        calls++;
        maxItems = bound(maxItems, 1, 50);
        csm.cleanDepositQueue(maxItems);
    }

    function migrate(uint256 seed) external {
        calls++;
        (bool ok, uint256 noId) = _no(seed);
        if (!ok) return;
        try csm.migrateToPriorityQueue(noId) {} catch {}
    }

    function setCurve(uint256 seed, uint256 curve) external {
        calls++;
        (bool ok, uint256 noId) = _no(seed);
        if (!ok) return;
        curve = curve % accounting.getCurvesCount();
        vm.prank(owner);
        accounting.setBondCurve(noId, curve);
    }

    function target(uint256 seed, uint8 mode, uint256 limit) external {
        calls++;
        (bool ok, uint256 noId) = _no(seed);
        if (!ok) return;
        vm.prank(owner);
        csm.updateTargetValidatorsLimits(noId, mode % 3, bound(limit, 0, 20));
    }

    function unvet(uint256 seed, uint256 to) external {
        calls++;
        (bool ok, uint256 noId) = _no(seed);
        if (!ok) return;
        NodeOperator memory no = csm.getNodeOperator(noId);
        if (no.totalVettedKeys == no.totalDepositedKeys) return;
        to = bound(to, no.totalDepositedKeys, no.totalVettedKeys - 1);
        vm.prank(owner);
        csm.decreaseVettedSigningKeysCount(
            bytes.concat(bytes8(uint64(noId))),
            bytes.concat(bytes16(uint128(to)))
        );
    }

    function rebase(int256 bps) external {
        calls++;
        bps = bound(bps, -50, 100); // -0.5% .. +1%
        uint256 tpe = stETH.totalPooledEther();
        uint256 newTpe = uint256(int256(tpe) + (int256(tpe) * bps) / 10000);
        vm.store(address(stETH), bytes32(uint256(0)), bytes32(newTpe));
    }

    function warp(uint256 secs) external {
        calls++;
        vm.warp(block.timestamp + bound(secs, 1, 30 days));
    }

    function update(uint256 seed) external {
        calls++;
        (bool ok, uint256 noId) = _no(seed);
        if (!ok) return;
        csm.updateDepositableValidatorsCount(noId);
    }
}

contract InvariantCSM is NexusStack, InvariantAsserts {
    CSMHandler internal h;
    uint256 internal witnessShares;

    function setUp() public {
        _deployStack();
        // curva prioritaria extra para el fuzz (id 1): prioridad 0, maxDeposits 3
        csm.grantRole(csm.CREATE_NODE_OPERATOR_ROLE(), address(this));
        h = new CSMHandler(csm, accounting, stETH);
        csm.grantRole(csm.CREATE_NODE_OPERATOR_ROLE(), address(h));
        csm.grantRole(csm.STAKING_ROUTER_ROLE(), address(h));
        csm.grantRole(csm.VERIFIER_ROLE(), address(h));
        csm.grantRole(csm.REPORT_EL_REWARDS_STEALING_PENALTY_ROLE(), address(h));
        csm.grantRole(csm.SETTLE_EL_REWARDS_STEALING_PENALTY_ROLE(), address(h));
        accounting.grantRole(accounting.SET_BOND_CURVE_ROLE(), address(h));
        // the handler pranks as its creator (this) for privileged calls
        // TESTIGO: NO 0, nunca actua
        _createNO(address(0x7E571C0), 2, 0);
        witnessShares = accounting.getBondShares(0);

        ICSBondCurveLike.addCurve(accounting);
        registry.setQueueConfig(1, 0, 3);

        targetContract(address(h));
    }

    function invariant_testigo_no_pierde() public view {
        assertGe(accounting.getBondShares(0), witnessShares, "el testigo perdio shares");
    }

    function invariant_solvencia() public {
        assertAccountingTotalBondShares(csm.getNodeOperatorsCount(), stETH, accounting);
    }

    function invariant_cola() public {
        assertCSMEnqueuedCount(csm);
        assertCSMKeys(csm);
    }

    function invariant_reclamos() public view {
        assertEq(h.claimViolations(), 0, "reclamo dejo llaves sin bono");
    }
}

library ICSBondCurveLike {
    function addCurve(CSAccounting acc) internal {
        ICSAccountingCurves.BondCurveIntervalInput[] memory c = new ICSAccountingCurves.BondCurveIntervalInput[](2);
        c[0] = ICSAccountingCurves.BondCurveIntervalInput(1, 1.5 ether);
        c[1] = ICSAccountingCurves.BondCurveIntervalInput(3, 1 ether);
        ICSAccountingCurves(address(acc)).addBondCurve(c);
    }
}

interface ICSAccountingCurves {
    struct BondCurveIntervalInput {
        uint256 minKeysCount;
        uint256 trend;
    }
    function addBondCurve(BondCurveIntervalInput[] calldata) external returns (uint256);
}

contract HandlerSmoke is NexusStack {
    function test_smoke() public {
        _deployStack();
        csm.grantRole(csm.CREATE_NODE_OPERATOR_ROLE(), address(this));
        CSMHandler h = new CSMHandler(csm, accounting, stETH);
        h.createNO(0, 4);
        h.createNO(1, 3);
        _createNO(address(0x7E571C0), 2, 0);
        h.deposit(5);
        h.removeKeys(0, 1);
        h.withdraw(0, 0, 31 ether);
        h.elPenalty(1, 1 ether, 0);
        h.compensate(1, 0.5 ether);
        h.claim(0, 1 ether, 0);
        h.clean(10);
        (uint256 ex, uint256 dep, uint256 depable) = csm.getStakingModuleSummary();
        emit log_named_uint("nos", csm.getNodeOperatorsCount());
        emit log_named_uint("deposited", dep);
        emit log_named_uint("depositable", depable);
        emit log_named_uint("no0 bond", accounting.getBond(0));
        emit log_named_uint("no1 locked", accounting.getActualLockedBond(1));
        ex;
    }
}
