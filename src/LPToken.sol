// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "./MockERC20.sol";

contract LPToken is MockERC20 {
    constructor(string memory name, string memory symbol) MockERC20(name, symbol, 18) {}
}
