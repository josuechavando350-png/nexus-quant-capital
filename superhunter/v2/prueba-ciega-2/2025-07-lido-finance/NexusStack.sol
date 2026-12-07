// SPDX-License-Identifier: GPL-3.0
pragma solidity 0.8.24;

// SUPERHUNTER v2 - stack real (CSModule + CSAccounting + CSParametersRegistry + CSExitPenalties
// + CSFeeDistributor + PermissionlessGate) sobre los mocks de Lido del propio repo.
import "forge-std/Test.sol";
import { Fixtures } from "../helpers/Fixtures.sol";
import { Utilities } from "../helpers/Utilities.sol";
import { LidoMock } from "../helpers/mocks/LidoMock.sol";
import { WstETHMock } from "../helpers/mocks/WstETHMock.sol";
import { LidoLocatorMock } from "../helpers/mocks/LidoLocatorMock.sol";
import { BurnerMock } from "../helpers/mocks/BurnerMock.sol";
import { WithdrawalQueueMock } from "../helpers/mocks/WithdrawalQueueMock.sol";

import { CSModule } from "../../src/CSModule.sol";
import { CSAccounting } from "../../src/CSAccounting.sol";
import { CSParametersRegistry } from "../../src/CSParametersRegistry.sol";
import { CSExitPenalties } from "../../src/CSExitPenalties.sol";
import { CSFeeDistributor } from "../../src/CSFeeDistributor.sol";
import { PermissionlessGate } from "../../src/PermissionlessGate.sol";
import { ICSParametersRegistry } from "../../src/interfaces/ICSParametersRegistry.sol";
import { ICSBondCurve } from "../../src/interfaces/ICSBondCurve.sol";
import { NodeOperatorManagementProperties, ValidatorWithdrawalInfo } from "../../src/interfaces/ICSModule.sol";

contract NexusStack is Test, Fixtures, Utilities {
    LidoLocatorMock internal locator;
    WstETHMock internal wstETH;
    LidoMock internal stETH;
    BurnerMock internal burner;
    WithdrawalQueueMock internal wq;

    CSParametersRegistry internal registry;
    CSFeeDistributor internal distributor;
    CSAccounting internal accounting;
    CSModule internal csm;
    CSExitPenalties internal exitPenalties;
    PermissionlessGate internal gate;

    address internal chargeRecipient = address(0xC4A2);
    address internal rebateRecipient = address(0xEBA7E);
    address internal strikes = address(0x57121E5);

    uint256 internal constant QUEUE_LOWEST = 5;

    function _deployStack() internal {
        (locator, wstETH, stETH, burner, wq) = initLido();

        registry = new CSParametersRegistry(QUEUE_LOWEST);
        _enableInitializers(address(registry));
        registry.initialize(
            address(this),
            ICSParametersRegistry.InitializationData({
                keyRemovalCharge: 0.05 ether,
                elRewardsStealingAdditionalFine: 0.1 ether,
                keysLimit: 1000,
                rewardShare: 10000,
                performanceLeeway: 500,
                strikesLifetime: 6,
                strikesThreshold: 3,
                defaultQueuePriority: QUEUE_LOWEST,
                defaultQueueMaxDeposits: 10,
                badPerformancePenalty: 0.1 ether,
                attestationsWeight: 54,
                blocksWeight: 8,
                syncWeight: 2,
                defaultAllowedExitDelay: 4 days,
                defaultExitDelayPenalty: 0.1 ether,
                defaultMaxWithdrawalRequestFee: 0.1 ether
            })
        );

        uint64 n = vm.getNonce(address(this));
        address predDistributor = vm.computeCreateAddress(address(this), n);
        address predAccounting = vm.computeCreateAddress(address(this), n + 1);
        address predModule = vm.computeCreateAddress(address(this), n + 2);
        address predPenalties = vm.computeCreateAddress(address(this), n + 3);

        distributor = new CSFeeDistributor(
            address(stETH),
            predAccounting,
            address(this)
        );
        accounting = new CSAccounting(
            address(locator),
            predModule,
            predDistributor,
            1 days,
            365 days
        );
        csm = new CSModule(
            "community-staking-module",
            address(locator),
            address(registry),
            address(accounting),
            predPenalties
        );
        exitPenalties = new CSExitPenalties(
            address(csm),
            address(registry),
            strikes
        );
        require(address(distributor) == predDistributor, "pred dist");
        require(address(accounting) == predAccounting, "pred acc");
        require(address(csm) == predModule, "pred csm");
        require(address(exitPenalties) == predPenalties, "pred pen");

        ICSBondCurve.BondCurveIntervalInput[]
            memory curve = new ICSBondCurve.BondCurveIntervalInput[](2);
        curve[0] = ICSBondCurve.BondCurveIntervalInput(1, 2.4 ether);
        curve[1] = ICSBondCurve.BondCurveIntervalInput(2, 1.3 ether);

        _enableInitializers(address(accounting));
        accounting.initialize(curve, address(this), 8 weeks, chargeRecipient);
        _enableInitializers(address(distributor));
        distributor.initialize(address(this), rebateRecipient);
        _enableInitializers(address(csm));
        csm.initialize(address(this));

        gate = new PermissionlessGate(address(csm), address(this));

        csm.grantRole(csm.CREATE_NODE_OPERATOR_ROLE(), address(gate));
        csm.grantRole(csm.RESUME_ROLE(), address(this));
        csm.grantRole(csm.STAKING_ROUTER_ROLE(), address(this));
        csm.grantRole(csm.VERIFIER_ROLE(), address(this));
        csm.grantRole(csm.REPORT_EL_REWARDS_STEALING_PENALTY_ROLE(), address(this));
        csm.grantRole(csm.SETTLE_EL_REWARDS_STEALING_PENALTY_ROLE(), address(this));
        accounting.grantRole(accounting.SET_BOND_CURVE_ROLE(), address(this));
        accounting.grantRole(accounting.MANAGE_BOND_CURVES_ROLE(), address(this));
        csm.resume();
    }

    function _keys(uint256 count, uint256 start)
        internal
        pure
        returns (bytes memory k, bytes memory s)
    {
        (k, s) = keysSignatures(count, start);
    }

    /// Crea un NO por la puerta permisionless con `keys` llaves pagadas en ETH.
    function _createNO(address who, uint256 keys, uint256 keyStart)
        internal
        returns (uint256 noId)
    {
        uint256 amount = accounting.getBondAmountByKeysCount(
            keys,
            accounting.DEFAULT_BOND_CURVE_ID()
        );
        (bytes memory k, bytes memory s) = _keys(keys, keyStart);
        vm.deal(who, amount);
        vm.prank(who);
        noId = gate.addNodeOperatorETH{ value: amount }(
            keys,
            k,
            s,
            NodeOperatorManagementProperties(address(0), address(0), false),
            address(0)
        );
    }

    function _deposit(uint256 count) internal {
        csm.obtainDepositData(count, "");
    }

    function _withdraw(uint256 noId, uint256 keyIndex, uint256 amount) internal {
        ValidatorWithdrawalInfo[] memory infos = new ValidatorWithdrawalInfo[](1);
        infos[0] = ValidatorWithdrawalInfo(noId, keyIndex, amount);
        csm.submitWithdrawals(infos);
    }
}
