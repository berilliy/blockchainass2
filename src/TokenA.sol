// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "./MockERC20.sol";

contract TokenA is MockERC20 {
    constructor() MockERC20("TokenA", "TKA", 18) {}
}
