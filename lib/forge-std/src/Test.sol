// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "./Vm.sol";
import "./console.sol";

struct FuzzSelector {
    address addr;
    bytes4[] selectors;
}

contract Test {
    Vm public constant vm = Vm(HEVM_ADDRESS);

    function makeAddr(string memory name) internal pure returns (address) {
        return address(uint160(uint256(keccak256(abi.encodePacked(name)))));
    }

    function targetContract(address) internal pure {}
    function targetSelector(FuzzSelector memory) internal pure {}

    function assertEq(uint256 a, uint256 b) internal pure {
        if (a != b) revert("assertEq uint");
    }

    function assertEq(uint256 a, uint256 b, string memory) internal pure {
        if (a != b) revert("assertEq uint");
    }

    function assertEq(address a, address b) internal pure {
        if (a != b) revert("assertEq address");
    }

    function assertEq(address a, address b, string memory) internal pure {
        if (a != b) revert("assertEq address");
    }

    function assertEq(string memory a, string memory b) internal pure {
        if (keccak256(bytes(a)) != keccak256(bytes(b))) revert("assertEq string");
    }

    function assertEq(string memory a, string memory b, string memory) internal pure {
        if (keccak256(bytes(a)) != keccak256(bytes(b))) revert("assertEq string");
    }

    function assertEq(bool a, bool b, string memory) internal pure {
        if (a != b) revert("assertEq bool");
    }

    function bound(uint256 x, uint256 min, uint256 max) internal pure returns (uint256) {
        if (min > max) revert("bound: min > max");
        if (x < min) return min;
        if (x > max) return max;
        return x;
    }

    function assertGt(uint256 a, uint256 b) internal pure {
        if (!(a > b)) revert("assertGt");
    }

    function assertGe(uint256 a, uint256 b) internal pure {
        if (!(a >= b)) revert("assertGe");
    }

    function assertLt(uint256 a, uint256 b) internal pure {
        if (!(a < b)) revert("assertLt");
    }

    function assertLe(uint256 a, uint256 b, string memory) internal pure {
        if (!(a <= b)) revert("assertLe");
    }

    function assertNotEq(address a, address b, string memory) internal pure {
        if (a == b) revert("assertNotEq");
    }

    function assertTrue(bool cond) internal pure {
        if (!cond) revert("assertTrue");
    }
}
