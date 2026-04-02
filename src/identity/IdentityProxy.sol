// SPDX-License-Identifier: GPL-3.0
pragma solidity 0.8.17;

import "@onchainid/Identity.sol";

contract IdentityProxy is Identity {
    constructor(address _initialManagementKey) Identity(_initialManagementKey, false) {}
}
