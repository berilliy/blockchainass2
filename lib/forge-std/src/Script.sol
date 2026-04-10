// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "./Vm.sol";
import "./console.sol";

contract Script {
    Vm public constant vm = Vm(HEVM_ADDRESS);
}
