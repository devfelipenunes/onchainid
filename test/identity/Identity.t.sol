// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

import "forge-std/Test.sol";
import "../../src/identity/IdentityProxy.sol";

contract IdentityTest is Test {
    IdentityProxy public identity;
    address public admin = address(0x1);

    function setUp() public {
        identity = new IdentityProxy(admin);
    }

    function testManagementKey() public {
        bytes32 key = keccak256(abi.encode(admin));
        assertTrue(identity.keyHasPurpose(key, 1));
    }
}
