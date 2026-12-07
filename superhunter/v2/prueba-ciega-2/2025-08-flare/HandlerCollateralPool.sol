// SPDX-License-Identifier: MIT
pragma solidity ^0.8.13;

// Generado por superhunter/v2/harness/gen_handler.py. Revísalo antes de confiar en él.
import {NexusBase} from "./NexusBase.sol";

contract HandlerCollateralPool is NexusBase {
    address public objetivo;
    uint256 internal constant MONTO_MAX = 1 * 10 ** 24;
    mapping(string => uint256) public exitos;

    constructor(address _objetivo, address dueno, uint256 nUsuarios) {
        objetivo = _objetivo;
        _iniciarActores(dueno, nUsuarios);
        _agregarDireccion(_objetivo);
    }

    /// El harness registra montos que importan (depósito del testigo, topes, saldos iniciales).
    function agregarMonto(uint256 m) external {
        _agregarMonto(m);
    }

    /// El tiempo avanza; con sesgo a la frontera que devuelva frontera() (sobrescríbela en el harness si aplica).
    function h_avanzar(uint256 s) external {
        _avanzar(s, frontera());
    }

    function frontera() public view virtual returns (uint256) {
        return 0;
    }

    /// dueño: depositNat()
    function h_depositNat(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        uint256 valor = _borde(sActor >> 8, 0, 100 ether);
        vm.deal(quien, quien.balance + valor);
        vm.prank(quien);
        (bool ok,) = objetivo.call{value: valor}(abi.encodeWithSignature("depositNat()"));
        if (ok) exitos["depositNat()"]++;
    }

    /// dueño: destroy(address)
    function h_destroy(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        address a0 = _direccion(s[0]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("destroy(address)", a0));
        if (ok) exitos["destroy(address)"]++;
    }

    /// público: enter()
    function h_enter(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 valor = _borde(sActor >> 8, 0, 100 ether);
        vm.deal(quien, quien.balance + valor);
        vm.prank(quien);
        (bool ok,) = objetivo.call{value: valor}(abi.encodeWithSignature("enter()"));
        if (ok) exitos["enter()"]++;
    }

    /// público: exit(uint256)
    function h_exit(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("exit(uint256)", a0));
        if (ok) exitos["exit(uint256)"]++;
    }

    /// público: exitTo(uint256,address)
    function h_exitTo(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        address a1 = _direccion(s[1]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("exitTo(uint256,address)", a0, a1));
        if (ok) exitos["exitTo(uint256,address)"]++;
    }

    /// dueño: fAssetFeeDeposited(uint256)
    function h_fAssetFeeDeposited(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("fAssetFeeDeposited(uint256)", a0));
        if (ok) exitos["fAssetFeeDeposited(uint256)"]++;
    }

    /// público: initialize(address,address,address,uint32)
    function h_initialize(uint256 sActor, uint256[4] calldata s) external fijado {
        address quien = _actor(sActor);
        address a0 = _direccion(s[0]);
        address a1 = _direccion(s[1]);
        address a2 = _direccion(s[2]);
        uint32 a3 = uint32(_borde(s[3], 0, type(uint32).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("initialize(address,address,address,uint32)", a0, a1, a2, a3));
        if (ok) exitos["initialize(address,address,address,uint32)"]++;
    }

    /// público: payFAssetFeeDebt(uint256)
    function h_payFAssetFeeDebt(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("payFAssetFeeDebt(uint256)", a0));
        if (ok) exitos["payFAssetFeeDebt(uint256)"]++;
    }

    /// dueño: payout(address,uint256,uint256)
    function h_payout(uint256 sActor, uint256[3] calldata s) external fijado {
        address quien = DUENO;
        address a0 = _direccion(s[0]);
        uint256 a1 = uint256(_monto(s[1], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        uint256 a2 = uint256(_monto(s[2], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("payout(address,uint256,uint256)", a0, a1, a2));
        if (ok) exitos["payout(address,uint256,uint256)"]++;
    }

    /// público: selfCloseExit(uint256,bool,string,address)
    function h_selfCloseExit(uint256 sActor, uint256[4] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool a1 = (s[1] % 2 == 0);
        string memory a2 = string("");
        address a3 = _direccion(s[3]);
        uint256 valor = _borde(sActor >> 8, 0, 100 ether);
        vm.deal(quien, quien.balance + valor);
        vm.prank(quien);
        (bool ok,) = objetivo.call{value: valor}(abi.encodeWithSignature("selfCloseExit(uint256,bool,string,address)", a0, a1, a2, a3));
        if (ok) exitos["selfCloseExit(uint256,bool,string,address)"]++;
    }

    /// público: selfCloseExitTo(uint256,bool,address,string,address)
    function h_selfCloseExitTo(uint256 sActor, uint256[5] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool a1 = (s[1] % 2 == 0);
        address a2 = _direccion(s[2]);
        string memory a3 = string("");
        address a4 = _direccion(s[4]);
        uint256 valor = _borde(sActor >> 8, 0, 100 ether);
        vm.deal(quien, quien.balance + valor);
        vm.prank(quien);
        (bool ok,) = objetivo.call{value: valor}(abi.encodeWithSignature("selfCloseExitTo(uint256,bool,address,string,address)", a0, a1, a2, a3, a4));
        if (ok) exitos["selfCloseExitTo(uint256,bool,address,string,address)"]++;
    }

    /// dueño: setExitCollateralRatioBIPS(uint256)
    function h_setExitCollateralRatioBIPS(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("setExitCollateralRatioBIPS(uint256)", a0));
        if (ok) exitos["setExitCollateralRatioBIPS(uint256)"]++;
    }

    /// dueño: setPoolToken(address)
    function h_setPoolToken(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        address a0 = _direccion(s[0]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("setPoolToken(address)", a0));
        if (ok) exitos["setPoolToken(address)"]++;
    }

    /// dueño: upgradeTo(address)
    function h_upgradeTo(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        address a0 = _direccion(s[0]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("upgradeTo(address)", a0));
        if (ok) exitos["upgradeTo(address)"]++;
    }

    /// dueño: upgradeToAndCall(address,bytes)
    function h_upgradeToAndCall(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = DUENO;
        address a0 = _direccion(s[0]);
        bytes memory a1 = bytes("");
        uint256 valor = _borde(sActor >> 8, 0, 100 ether);
        vm.deal(quien, quien.balance + valor);
        vm.prank(quien);
        (bool ok,) = objetivo.call{value: valor}(abi.encodeWithSignature("upgradeToAndCall(address,bytes)", a0, a1));
        if (ok) exitos["upgradeToAndCall(address,bytes)"]++;
    }

    /// dueño: upgradeWNatContract(address)
    function h_upgradeWNatContract(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        address a0 = _direccion(s[0]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("upgradeWNatContract(address)", a0));
        if (ok) exitos["upgradeWNatContract(address)"]++;
    }

    /// público: withdrawFees(uint256)
    function h_withdrawFees(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("withdrawFees(uint256)", a0));
        if (ok) exitos["withdrawFees(uint256)"]++;
    }

    /// público: withdrawFeesTo(uint256,address)
    function h_withdrawFeesTo(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = _actor(sActor);
        uint256 a0 = uint256(_monto(s[0], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        address a1 = _direccion(s[1]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("withdrawFeesTo(uint256,address)", a0, a1));
        if (ok) exitos["withdrawFeesTo(uint256,address)"]++;
    }

    // Hacer a mano (structs o arreglos): ninguna
    // Omitidas (solo las llama otro contrato del protocolo): claimAirdropDistribution(address,uint256), claimDelegationRewards(address,uint24,tuple[]), delegate(address,uint256), delegateGovernance(address), optOutOfAirdrop(address), undelegateAll(), undelegateGovernance()
}
