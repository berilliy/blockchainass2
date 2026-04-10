// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "./MockERC20.sol";

contract TokenB is MockERC20 {
    constructor() MockERC20("TokenB", "TKB", 18) {}
}
