// SPDX-License-Identifier: MIT
pragma solidity ^0.8.13;

// Generado por superhunter/v2/harness/gen_handler.py. Revísalo antes de confiar en él.
import {NexusBase} from "./NexusBase.sol";

contract HandlerBuyBackBurnerUniswap is NexusBase {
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

    /// público: buyBack(address,uint256,int24)
    function h_buyBack(uint256 sActor, uint256[3] calldata s) external fijado {
        address quien = _actor(sActor);
        address a0 = _direccion(s[0]);
        uint256 a1 = uint256(_monto(s[1], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        int24 a2 = int24(int256(_borde(s[2], 0, uint256(uint24(type(int24).max)) * 2)) - int256(type(int24).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("buyBack(address,uint256,int24)", a0, a1, a2));
        if (ok) exitos["buyBack(address,uint256,int24)"]++;
    }

    /// público: buyBack(address,uint256)
    function h_buyBack2(uint256 sActor, uint256[2] calldata s) external fijado {
        address quien = _actor(sActor);
        address a0 = _direccion(s[0]);
        uint256 a1 = uint256(_monto(s[1], MONTO_MAX < type(uint256).max ? MONTO_MAX : type(uint256).max));
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("buyBack(address,uint256)", a0, a1));
        if (ok) exitos["buyBack(address,uint256)"]++;
    }

    /// dueño: changeImplementation(address)
    function h_changeImplementation(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        address a0 = _direccion(s[0]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("changeImplementation(address)", a0));
        if (ok) exitos["changeImplementation(address)"]++;
    }

    /// dueño: changeOwner(address)
    function h_changeOwner(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = DUENO;
        address a0 = _direccion(s[0]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("changeOwner(address)", a0));
        if (ok) exitos["changeOwner(address)"]++;
    }

    /// público: initialize(bytes)
    function h_initialize(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = _actor(sActor);
        bytes memory a0 = bytes("");
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("initialize(bytes)", a0));
        if (ok) exitos["initialize(bytes)"]++;
    }

    /// público: transfer(address)
    function h_transfer(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = _actor(sActor);
        address a0 = _direccion(s[0]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("transfer(address)", a0));
        if (ok) exitos["transfer(address)"]++;
    }

    /// público: updateOraclePrice(address)
    function h_updateOraclePrice(uint256 sActor, uint256[1] calldata s) external fijado {
        address quien = _actor(sActor);
        address a0 = _direccion(s[0]);
        bool ok = _como(quien, objetivo, abi.encodeWithSignature("updateOraclePrice(address)", a0));
        if (ok) exitos["updateOraclePrice(address)"]++;
    }

    // Hacer a mano (structs o arreglos): setV2Oracles(address[],address[]), setV3PoolStatuses(address[],bool[])
    // Omitidas (solo las llama otro contrato del protocolo): ninguna
}
