// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

// SUPERHUNTER v2 - harness a mano para FirelightVault (basado en Plantilla.t.sol + NexusBase).
// Reglas: solvencia (saldo >= pendientes), reclamos <= pendientes, siempre se puede reclamar,
// checkpoint de totalAssets consistente, el testigo no pierde (sin payouts).
import {Test} from "forge-std/Test.sol";
import {console} from "forge-std/console.sol";
import {NexusBase} from "./NexusBase.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {FirelightVault} from "../../contracts/core/FirelightVault.sol";
import {MockERC20} from "../../contracts/test/MockERC20.sol";

contract HandlerVault is NexusBase {
    FirelightVault public v;
    MockERC20 public t;
    bool public conPayout;
    address public receptor = address(0xFEE);
    uint256 public pagado;
    mapping(string => uint256) public exitos;
    // (periodo, cuenta) con algo por reclamar
    uint256[] public perList;
    address[] public ctaList;

    constructor(FirelightVault _v, MockERC20 _t, address dueno, bool _conPayout) {
        v = _v;
        t = _t;
        conPayout = _conPayout;
        _iniciarActores(dueno, 3);
    }

    function agregarMonto(uint256 m) external {
        _agregarMonto(m);
    }

    function frontera() public view returns (uint256) {
        return uint256(v.currentPeriodEnd());
    }

    function h_avanzar(uint256 s) external {
        uint256 f = frontera();
        uint256 k = s % 4;
        if (k == 0) relojT = f;
        else if (k == 1) relojT = f - 1;
        else relojT = relojT + 1 + (s >> 3) % 2 days;
        relojB += 1;
        vm.warp(relojT);
        vm.roll(relojB);
    }

    function _reg(uint256 per, address a) internal {
        perList.push(per);
        ctaList.push(a);
    }

    function nReg() external view returns (uint256) {
        return perList.length;
    }

    function h_deposit(uint256 sa, uint256 sm) external fijado {
        address a = _actor(sa);
        uint256 m = _monto(sm, 1e15);
        if (_como(a, address(v), abi.encodeCall(v.deposit, (m, a)))) exitos["deposit"]++;
    }

    function h_mint(uint256 sa, uint256 sm) external fijado {
        address a = _actor(sa);
        uint256 m = _monto(sm, 1e15);
        if (_como(a, address(v), abi.encodeCall(v.mint, (m, a)))) exitos["mint"]++;
    }

    function h_redeem(uint256 sa, uint256 sm, uint256 sr) external fijado {
        address a = _actor(sa);
        uint256 bal = v.balanceOf(a);
        uint256 m = sm % 3 == 0 ? bal : _monto(sm, bal);
        address r = sr % 4 == 0 ? _actor(sr >> 2) : a;
        uint256 per = v.currentPeriod() + 1;
        if (_como(a, address(v), abi.encodeCall(v.redeem, (m, r, a)))) {
            exitos["redeem"]++;
            _reg(per, r);
        }
    }

    function h_withdraw(uint256 sa, uint256 sm) external fijado {
        address a = _actor(sa);
        uint256 mx = v.maxWithdraw(a);
        uint256 m = _monto(sm, mx);
        uint256 per = v.currentPeriod() + 1;
        if (_como(a, address(v), abi.encodeCall(v.withdraw, (m, a, a)))) {
            exitos["withdraw"]++;
            _reg(per, a);
        }
    }

    function h_claim(uint256 si) external fijado {
        if (perList.length == 0) return;
        uint256 i = si % perList.length;
        if (_como(ctaList[i], address(v), abi.encodeCall(v.claimWithdraw, (perList[i])))) exitos["claim"]++;
    }

    function h_transfer(uint256 sa, uint256 sb, uint256 sm) external fijado {
        address a = _actor(sa);
        address b = _actor(sb);
        uint256 m = _monto(sm, v.balanceOf(a));
        if (_como(a, address(v), abi.encodeCall(v.transfer, (b, m)))) exitos["transfer"]++;
    }

    // recompensas por el distribuidor: transferir al vault + checkpoint (rol CHECKPOINT)
    function h_reward(uint256 sm) external fijado {
        uint256 m = _monto(sm, 1e13);
        if (m == 0) return;
        t.mint(address(v), m);
        vm.prank(DUENO);
        v.checkpointTotalAssets();
        exitos["reward"]++;
    }

    function h_payout(uint256 sm, uint256 sts) external fijado {
        if (!conPayout) return;
        uint256 m = _monto(sm, 1e15);
        // captura en el periodo actual o el anterior
        uint48 start = uint48(v.currentPeriodEnd() - 1 days);
        uint48 ts = sts % 2 == 0 ? uint48(relojT) : uint48(start - 1 - (sts % 1 days));
        uint256 antes = t.balanceOf(receptor);
        if (_como(DUENO, address(v), abi.encodeCall(v.payout, (receptor, m, ts)))) {
            exitos["payout"]++;
            pagado += t.balanceOf(receptor) - antes;
        }
    }
}

abstract contract VaultFuzzBase is Test {
    FirelightVault v;
    MockERC20 t;
    HandlerVault h;
    address constant TESTIGO = address(0x7E571C0);
    uint256 valorInicial;

    function _deploy(bool conPayout) internal {
        vm.warp(1_700_000_000);
        t = new MockERC20("FXRP", "FXRP", 6);
        FirelightVault impl = new FirelightVault();
        FirelightVault.InitParams memory p = FirelightVault.InitParams({
            defaultAdmin: address(this),
            limitUpdater: address(this),
            blocklister: address(this),
            pauser: address(this),
            periodConfigurationUpdater: address(this),
            rescuer: address(this),
            depositLimit: 1e30,
            periodConfigurationDuration: 1 days
        });
        bytes memory init = abi.encodeCall(FirelightVault.initialize, (IERC20(address(t)), "fv", "fv", abi.encode(p)));
        v = FirelightVault(address(new ERC1967Proxy(address(impl), init)));
        v.grantRole(v.PAYOUT_ROLE(), address(this));
        v.grantRole(v.CHECKPOINT_ROLE(), address(this));
        v.grantRole(v.INCIDENT_ROLE(), address(this));
        v.grantRole(v.PAYOUT_ALLOWLIST_ROLE(), address(this));
        h = new HandlerVault(v, t, address(this), conPayout);
        v.addToPayoutAllowlist(h.receptor());
        address[6] memory todos = [address(0xB0B0), address(0xB0B1), address(0xB0B2), address(0x5AB07EAD0), address(0xA7AC4E7E), TESTIGO];
        for (uint256 i = 0; i < todos.length; i++) {
            t.mint(todos[i], 1e18);
            vm.prank(todos[i]);
            t.approve(address(v), type(uint256).max);
        }
        vm.prank(TESTIGO);
        v.deposit(1e12, TESTIGO);
        h.agregarMonto(1e12);
        valorInicial = v.convertToAssets(v.balanceOf(TESTIGO));
        targetContract(address(h));
        bytes4[] memory sel = new bytes4[](10);
        sel[0] = h.h_avanzar.selector;
        sel[1] = h.h_deposit.selector;
        sel[2] = h.h_mint.selector;
        sel[3] = h.h_redeem.selector;
        sel[4] = h.h_withdraw.selector;
        sel[5] = h.h_claim.selector;
        sel[6] = h.h_transfer.selector;
        sel[7] = h.h_reward.selector;
        sel[8] = h.h_payout.selector;
        sel[9] = h.h_claim.selector;
        targetSelector(FuzzSelector({addr: address(h), selectors: sel}));
    }

    function afterInvariant() public view {
        console.log("deposit", h.exitos("deposit"), "mint", h.exitos("mint"));
        console.log("redeem", h.exitos("redeem"), "withdraw", h.exitos("withdraw"));
        console.log("claim", h.exitos("claim"), "payout", h.exitos("payout"));
        console.log("reward", h.exitos("reward"), "periodo", v.currentPeriod());
    }

    function invariant_solvencia() public view {
        assertGe(t.balanceOf(address(v)), v.pendingWithdrawAssets(), "saldo < pendientes");
    }

    function invariant_reclamos_cubiertos() public view {
        uint256 n = h.nReg();
        uint256 suma;
        // puede haber duplicados (periodo, cuenta); se cuentan una vez con un barrido simple
        for (uint256 i = 0; i < n; i++) {
            uint256 per = h.perList(i);
            address a = h.ctaList(i);
            bool dup;
            for (uint256 j = 0; j < i; j++) {
                if (h.perList(j) == per && h.ctaList(j) == a) {
                    dup = true;
                    break;
                }
            }
            if (dup || v.isWithdrawClaimed(per, a)) continue;
            suma += v.withdrawalsOf(per, a);
        }
        assertLe(suma, v.pendingWithdrawAssets(), "reclamos > pendientes");
    }

    function invariant_checkpoint_consistente() public view {
        assertEq(v.totalAssetsAt(uint48(block.timestamp)), v.totalAssets(), "checkpoint != totalAssets");
    }

    function invariant_siempre_se_puede_reclamar() public {
        uint256 n = h.nReg();
        uint256 cur = v.currentPeriod();
        for (uint256 i = 0; i < n && i < 20; i++) {
            uint256 per = h.perList(i);
            address a = h.ctaList(i);
            if (per >= cur || v.isWithdrawClaimed(per, a) || v.withdrawalsOf(per, a) == 0) continue;
            assertTrue(h.sePuede(a, address(v), abi.encodeCall(v.claimWithdraw, (per))), "reclamo bloqueado");
        }
    }
}

contract VaultFuzzSinPayout is VaultFuzzBase {
    function setUp() public {
        _deploy(false);
    }

    function invariant_testigo_no_pierde() public view {
        assertGe(v.convertToAssets(v.balanceOf(TESTIGO)) + 1, valorInicial, "el testigo perdio sin actuar");
    }
}

contract VaultFuzzConPayout is VaultFuzzBase {
    function setUp() public {
        _deploy(true);
    }
}
