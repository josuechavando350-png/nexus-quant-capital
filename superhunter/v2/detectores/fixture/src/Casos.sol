// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

// Casos sintéticos para probar los detectores. "Mal*" deben marcarse; "Bien*" no.

interface IToken {
    function approve(address, uint256) external returns (bool);
    function transfer(address, uint256) external returns (bool);
}

abstract contract Shares {
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;
    function _burn(address from, uint256 x) internal { balanceOf[from] -= x; }
    function _spendAllowance(address owner, address spender, uint256 x) internal { allowance[owner][spender] -= x; }
}

contract MalVault is Shares {
    function withdraw(uint256 x, address receiver, address owner) external {
        _burn(owner, x);
        receiver;
    }
}

contract BienVault is Shares {
    function withdraw(uint256 x, address receiver, address owner) external {
        if (msg.sender != owner) _spendAllowance(owner, msg.sender, x);
        _burn(owner, x);
        receiver;
    }
}

contract MalPuente {
    struct Datos { address destino; bytes llamada; }
    function cobrar(Datos calldata d) external { _enviar(d); }
    function _enviar(Datos calldata d) internal { (bool ok,) = d.destino.call(d.llamada); require(ok); }
}

contract BienPuente {
    address public owner = msg.sender;
    modifier onlyOwner() { require(msg.sender == owner); _; }
    function ejecutar(address t, bytes calldata data) external onlyOwner { (bool ok,) = t.call(data); require(ok); }
}

contract MalAprobar {
    function preparar(IToken t, address s) external { t.approve(s, type(uint256).max); }
}

contract BienAprobar {
    function preparar(IToken t, address s) external { require(t.approve(s, type(uint256).max)); }
}

contract Staking {
    mapping(address => bool) public restricted;
    mapping(address => uint256) public stake;
    address public composer;
    function deposit(uint256 x) external { require(!restricted[msg.sender]); _deposit(msg.sender, x); }
    function depositFor(address who, uint256 x) external { require(msg.sender == composer); _deposit(who, x); }
    function _deposit(address who, uint256 x) internal { stake[who] += x; }
}

contract MalComposer {
    Staking public staking;
    function compose(address who, uint256 x) external { staking.depositFor(who, x); }
}

contract MalLoteria {
    address public owner = msg.sender;
    uint256 public fee;
    uint256 public roundId;
    mapping(uint256 => uint256) public pot;
    modifier onlyOwner() { require(msg.sender == owner); _; }
    function setFee(uint256 f) external onlyOwner { fee = f; }
    function buy() external payable { pot[roundId] += msg.value - fee; }
}

contract MalPool {
    address public owner = msg.sender;
    uint256 public cap = 100;
    uint256 public total;
    modifier onlyOwner() { require(msg.sender == owner); _; }
    function setCap(uint256 c) external onlyOwner { require(c >= total); cap = c; }
    function deposit(uint256 x) external { total += x; require(total <= cap); }
}
