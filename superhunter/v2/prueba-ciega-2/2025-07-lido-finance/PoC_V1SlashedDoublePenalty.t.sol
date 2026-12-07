// SPDX-License-Identifier: GPL-3.0
pragma solidity 0.8.24;

import { NexusStack } from "./NexusStack.sol";

/// N-01: CSM v1 ya quemó INITIAL_SLASHING_PENALTY (1 ETH) al reportar el slashing inicial y dejó
/// `_isValidatorSlashed[pointer] = true`, contando con devolverlo al reportar el retiro
/// (`amount += INITIAL_SLASHING_PENALTY` en v1). v2 dejó de leer ese mapa: el retiro posterior a la
/// actualización vuelve a cobrar 32 ETH - amount completo, y el operador paga el 1 ETH dos veces.
contract PoC_V1SlashedDoublePenalty is NexusStack {
    // slot del mapping _isValidatorSlashed en CSModule (forge inspect CSModule storageLayout)
    uint256 internal constant IS_VALIDATOR_SLASHED_SLOT = 8;
    uint256 internal constant V1_INITIAL_SLASHING_PENALTY = 1 ether; // DEPOSIT_SIZE / 32

    function setUp() public {
        _deployStack();
    }

    function test_v1SlashedValidatorIsPenalizedTwice() public {
        address op = address(0xA11CE);
        uint256 noId = _createNO(op, 3, 0);
        _deposit(3);

        // Estado heredado de v1 (antes del upgrade): submitInitialSlashing quemó 1 ETH del bono
        // y marcó la llave como slasheada.
        uint256 pointer = (noId << 128) | 0;
        vm.store(
            address(csm),
            keccak256(abi.encode(pointer, IS_VALIDATOR_SLASHED_SLOT)),
            bytes32(uint256(1))
        );
        vm.prank(address(csm));
        accounting.penalize(noId, V1_INITIAL_SLASHING_PENALTY);

        uint256 bondAfterInitialPenalty = accounting.getBond(noId);

        // Después del upgrade: el validador slasheado se retira con 30.9 ETH.
        // Pérdida real en la capa de consenso: 1.1 ETH (de los cuales 1 ETH ya se quemó en v1).
        uint256 withdrawn = 30.9 ether;
        _withdraw(noId, 0, withdrawn);

        uint256 bondFinal = accounting.getBond(noId);
        uint256 burnedAtWithdrawal = bondAfterInitialPenalty - bondFinal;
        uint256 totalBurned = burnedAtWithdrawal + V1_INITIAL_SLASHING_PENALTY;
        uint256 realLoss = 32 ether - withdrawn;

        emit log_named_decimal_uint("perdida real CL     ", realLoss, 18);
        emit log_named_decimal_uint("quemado en v1       ", V1_INITIAL_SLASHING_PENALTY, 18);
        emit log_named_decimal_uint("quemado en retiro v2", burnedAtWithdrawal, 18);
        emit log_named_decimal_uint("total quemado       ", totalBurned, 18);

        // v2 cobra otra vez la perdida completa sin descontar lo ya quemado en v1
        assertApproxEqAbs(burnedAtWithdrawal, realLoss, 10);
        assertApproxEqAbs(totalBurned - realLoss, V1_INITIAL_SLASHING_PENALTY, 10);
        assertGt(totalBurned, realLoss);
    }
}
