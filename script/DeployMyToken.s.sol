// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Script.sol";
import "../src/MyToken.sol";

contract DeployMyToken is Script {
    function run() external returns (MyToken token) {
        uint256 deployerKey = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(deployerKey);

        vm.startBroadcast(deployerKey);

        token = new MyToken("MyToken", "MTK", 18);

        uint256 initialSupply = 1_000_000 ether;
        token.mint(deployer, initialSupply);

        vm.stopBroadcast();

        console.log("MyToken deployed at:", address(token));
        console.log("Owner:", deployer);
        console.log("Initial supply:", initialSupply);
    }
}
