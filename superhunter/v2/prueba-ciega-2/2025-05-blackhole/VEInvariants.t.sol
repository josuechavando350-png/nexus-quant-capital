// SPDX-License-Identifier: MIT
pragma solidity 0.8.13;

// Suite SUPERHUNTER v2 sobre VotingEscrow: handler generado (HandlerVotingEscrow) + reglas de la plantilla.
import "./BlackholeBase.sol";
import {HandlerVotingEscrow} from "./HandlerVotingEscrow.sol";
import {console} from "forge-std/console.sol";

contract HandlerVE is HandlerVotingEscrow {
    constructor(address o, address d, uint256 n) HandlerVotingEscrow(o, d, n) {}
    /// frontera = cambio de epoca (bordes exactos de voto/rebase)
    function frontera() public view override returns (uint256) {
        return relojT - (relojT % 1800) + 1800;
    }
}

contract VEInvariantsSuite is BlackholeBase {
    HandlerVE h;
    address constant TESTIGO = address(0x7E571C0);
    uint256 idTestigo;
    int128 montoTestigo;
    address[] todos;

    function setUp() public {
        _deploy();
        h = new HandlerVE(address(ve), address(this), 3);
        ve.toggleSplit(address(0), true);
        todos.push(address(0xB0B0));
        todos.push(address(0xB0B1));
        todos.push(address(0xB0B2));
        todos.push(address(0x5AB07EAD0));
        todos.push(address(0xA7AC4E7E));
        todos.push(TESTIGO);
        for (uint256 i = 0; i < todos.length; i++) {
            black.transfer(todos[i], 10_000_000e18);
            vm.prank(todos[i]);
            black.approve(address(ve), type(uint256).max);
        }
        todos.push(address(ve));
        todos.push(address(this));
        // el testigo tiene un lock normal de 4 anios y nunca actua
        vm.prank(TESTIGO);
        idTestigo = ve.create_lock(1_000e18, MAXTIME, false);
        (montoTestigo,,,) = ve.locked(idTestigo);
        // montos que importan: ids de tokens, duraciones y cantidades
        for (uint256 i = 1; i <= 8; i++) h.agregarMonto(i);
        h.agregarMonto(MAXTIME);
        h.agregarMonto(10 * WEEK);
        h.agregarMonto(1_000e18);
        targetContract(address(h));
    }

    function afterInvariant() public view {
        string[8] memory f = ["create_lock(uint256,uint256,bool)", "create_lock_for(uint256,uint256,address,bool)", "delegate(address)",
            "transferFrom(address,address,uint256)", "merge(uint256,uint256)", "split(uint256,uint256)", "withdraw(uint256)", "increase_unlock_time(uint256,uint256,bool)"];
        for (uint256 i = 0; i < f.length; i++) console.log(f[i], h.exitos(f[i]));
    }

    /// Solvencia del VE: BLACK en custodia + lo quemado en smNFT cubre el `supply` contable.
    function invariant_solvencia_ve() public view {
        assertGe(black.balanceOf(address(ve)) + ve.smNFTBalance(), ve.supply(), "VE insolvente");
    }

    /// El testigo no pierde su lock ni su monto.
    function invariant_testigo_no_pierde() public view {
        assertEq(ve.ownerOf(idTestigo), TESTIGO, "el testigo perdio su veNFT");
        (int128 m,,,) = ve.locked(idTestigo);
        assertGe(m, montoTestigo, "el monto del testigo bajo"); // deposit_for de terceros puede subirlo
    }

    /// Conservacion de votos delegados: la suma de getVotes de todas las cuentas = suma del poder de todos los veNFT vivos.
    function invariant_votos_delegados_conservados() public view {
        uint256 sumaVotos;
        for (uint256 i = 0; i < todos.length; i++) sumaVotos += ve.getVotes(todos[i]);
        uint256 sumaPoder;
        for (uint256 id = 1; id < 120; id++) {
            if (ve.ownerOf(id) != address(0)) sumaPoder += ve.balanceOfNFTAt(id, block.timestamp);
        }
        assertEq(sumaVotos, sumaPoder, "votos delegados perdidos o duplicados");
    }
}

/// Handler guiado (a mano): solo acciones validas de usuario, para que el fuzz llegue a estados profundos.
contract HandlerVEGuiado is Test {
    VotingEscrow ve;
    address[] public actores;
    uint256 public t;
    uint256 public b;
    constructor(VotingEscrow _ve, address[] memory _a) {
        ve = _ve;
        actores = _a;
        t = block.timestamp;
        b = block.number;
    }
    function _a(uint256 s) internal view returns (address) { return actores[s % actores.length]; }
    function _tok(address who, uint256 s) internal view returns (uint256) {
        uint256 n = ve.balanceOf(who);
        if (n == 0) return 0;
        return ve.tokenOfOwnerByIndex(who, s % n);
    }
    modifier fijo() { vm.warp(t); vm.roll(b); _; }
    function avanzar(uint256 s) external {
        t += 1 + (s % 3) * 900; // pasos cortos para no romper el bucle de 255 semanas
        b += 1 + (s % 7);
    }
    function crear(uint256 sA, uint256 amt, uint256 dur, bool sm) external fijo {
        address w = _a(sA);
        amt = bound(amt, 1e18, 100_000e18);
        dur = bound(dur, 2 * 1800, 86400 * 365 * 4);
        vm.prank(w);
        try ve.create_lock(amt, dur, sm) {} catch {}
    }
    function delegar(uint256 sA, uint256 sB) external fijo {
        vm.prank(_a(sA));
        try ve.delegate(_a(sB)) {} catch {}
    }
    function transferir(uint256 sA, uint256 sI, uint256 sB) external fijo {
        address w = _a(sA);
        uint256 id = _tok(w, sI);
        if (id == 0) return;
        vm.prank(w);
        try ve.transferFrom(w, _a(sB), id) {} catch {}
    }
    function fusionar(uint256 sA, uint256 s1, uint256 s2) external fijo {
        address w = _a(sA);
        uint256 x = _tok(w, s1);
        uint256 y = _tok(w, s2);
        if (x == 0 || y == 0 || x == y) return;
        vm.prank(w);
        try ve.merge(x, y) {} catch {}
    }
    function partir(uint256 sA, uint256 sI, uint256 amt) external fijo {
        address w = _a(sA);
        uint256 id = _tok(w, sI);
        if (id == 0) return;
        vm.prank(w);
        try ve.split(id, bound(amt, 1, 50_000e18)) {} catch {}
    }
    function permanente(uint256 sA, uint256 sI, bool lockIt) external fijo {
        address w = _a(sA);
        uint256 id = _tok(w, sI);
        if (id == 0) return;
        vm.prank(w);
        if (lockIt) { try ve.lockPermanent(id) {} catch {} } else { try ve.unlockPermanent(id) {} catch {} }
    }
}

contract VEGuiadoSuite is BlackholeBase {
    HandlerVEGuiado h;
    address[] actores;

    function setUp() public {
        _deploy();
        ve.toggleSplit(address(0), true);
        actores.push(address(0xB0B0));
        actores.push(address(0xB0B1));
        actores.push(address(0xB0B2));
        actores.push(address(0xA7AC4E7E));
        for (uint256 i = 0; i < actores.length; i++) {
            black.transfer(actores[i], 10_000_000e18);
            vm.prank(actores[i]);
            black.approve(address(ve), type(uint256).max);
        }
        h = new HandlerVEGuiado(ve, actores);
        targetContract(address(h));
    }

    function invariant_solvencia_ve() public view {
        assertGe(black.balanceOf(address(ve)) + ve.smNFTBalance(), ve.supply(), "VE insolvente");
    }

    function invariant_votos_delegados_conservados() public {
        vm.warp(h.t());
        uint256 sumaVotos;
        for (uint256 i = 0; i < actores.length; i++) sumaVotos += ve.getVotes(actores[i]);
        uint256 sumaPoder;
        for (uint256 id = 1; id < 200; id++) {
            if (ve.ownerOf(id) != address(0)) sumaPoder += ve.balanceOfNFTAt(id, block.timestamp);
        }
        assertEq(sumaVotos, sumaPoder, "votos delegados perdidos o duplicados");
    }

    /// Ida y vuelta: partir y fusionar no crea poder de voto (permanente/smNFT incluidos)
    function invariant_supply_votos_no_supera_bloqueado() public {
        vm.warp(h.t());
        uint256 sumaPoder;
        for (uint256 id = 1; id < 200; id++) {
            if (ve.ownerOf(id) != address(0)) sumaPoder += ve.balanceOfNFTAt(id, block.timestamp);
        }
        uint256 sm = ve.smNFTBalance();
        assertLe(sumaPoder, ve.supply() + ve.calculate_sm_nft_bonus(sm) + 1e6, "poder de voto > bloqueado");
    }
}
