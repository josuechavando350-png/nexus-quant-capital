import json, sys
TODOS = ["permisos","dueno","bloqueos","contabilidad","oraculos","integraciones","cadenas","inicializacion","reentrada","economia","docs"]
base = "/home/claude/c4/2026-01-olas/"
plan = {
 "autonolas-tokenomics": {
   "BuyBackBurnerUniswap": "*", "BuyBackBurnerBalancer": "*", "LiquidityManagerETH": "*", "LiquidityManagerOptimism": "*",
   "BalancerPriceOracle": "*", "Bridge2BurnerGnosis": "*", "Bridge2BurnerOptimism": "*",
   "LiquidityManagerProxy": ["permisos","dueno","inicializacion","docs"], "BuyBackBurnerProxy": ["permisos","dueno","inicializacion","docs"],
   "Tokenomics": {"checkpoint()": ["permisos","dueno","bloqueos","contabilidad","docs"],
                   "updateInflationPerSecondAndFractions(uint256,uint256,uint256,uint256)": ["permisos","dueno","bloqueos","contabilidad","docs"]},
 },
 "autonolas-registries": {
   "RecoveryModule": "*", "SafeMultisigWithRecoveryModule": "*", "PolySafeCreatorWithRecoveryModule": "*",
   "ServiceManager": ["permisos","dueno","bloqueos","contabilidad","reentrada","inicializacion","docs","integraciones"],
   "ServiceManagerProxy": ["permisos","inicializacion"],
 },
 "autonolas-governance": {
   "Burner": "*", "WormholeRelayerTimelock": "*", "ProcessBridgedDataWormhole": "*",
   "GuardCM": {"checkTransaction(address,uint256,bytes,enum Enum.Operation,uint256,uint256,uint256,address,address payable,bytes,address)": "*",
               "setTargetSelectorChainIds(address[],bytes4[],uint256[],bool[])": "*",
               "setBridgeMediatorL1BridgeParams(address[],address[],uint256[],address[])": "*"},
   "GovernorOLAS": {"queue(address[],uint256[],bytes[],bytes32)": ["permisos","dueno","bloqueos","docs"],
                    "updateGovernorDelay(uint256)": ["permisos","dueno","bloqueos","docs"]},
   "WormholeMessenger": {"receiveWormholeMessages(bytes,bytes[],bytes32,uint16,bytes32)": ["permisos","cadenas"]},
 },
}
for proj, cs in plan.items():
    p = base + proj + "/superhunter/revision.json"
    r = json.load(open(p))
    for c, spec in cs.items():
        if c not in r: print("falta contrato", proj, c); continue
        for f in r[c]:
            if isinstance(spec, dict):
                if f not in spec: continue
                v = spec[f]
            else:
                v = spec
            r[c][f] = TODOS if v == "*" else v
    json.dump(r, open(p, "w"), indent=1, ensure_ascii=False)
print("ok")
