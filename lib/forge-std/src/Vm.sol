// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

address constant HEVM_ADDRESS = address(uint160(uint256(keccak256("hevm cheat code"))));

interface Vm {
    function prank(address) external;
    function startPrank(address) external;
    function stopPrank() external;
    function expectRevert(bytes calldata) external;
    function assume(bool) external;
    function deal(address, uint256) external;
    function createSelectFork(string calldata, uint256) external returns (uint256);
    function rollFork(uint256) external;
    function envString(string calldata) external returns (string memory);
    function envUint(string calldata) external returns (uint256);
    function addr(uint256) external returns (address);
    function startBroadcast(uint256) external;
    function stopBroadcast() external;
}
