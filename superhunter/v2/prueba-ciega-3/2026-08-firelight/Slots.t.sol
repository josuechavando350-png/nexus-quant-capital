// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;
import {Test, console} from "forge-std/Test.sol";
contract SlotsTest is Test {
    function _s(string memory ns) internal pure returns (bytes32) {
        return keccak256(abi.encode(uint256(keccak256(bytes(ns))) - 1)) & ~bytes32(uint256(0xff));
    }
    function test_slots() public pure {
        assertEq(_s("firelight.coverorderallocator.storage"), 0x89fd6609332cbe19e528bcd8d4a7f5648af9fc2ad8e8f65d6e02fc4dfabfd000);
        assertEq(_s("firelight.incidentmanager.storage"), 0xb6f563f2177a2296ef417ede66b7ea0704c1a671ddd9f25275dcd155f1fd2a00);
        assertEq(_s("firelight.covernft.storage"), 0x426682ee43cf77999495f05d99a85f0091c30c5f2afdd681b11771286cb00b00);
        assertEq(_s("firelight.vaultrewarddistributor.storage"), 0x651ce661f7078ecd2e4440f466af8c7b90ea5bb0ee816595039a0e5aea2c8b00);
    }
}
