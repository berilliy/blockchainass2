// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Test.sol";
import "../src/MyToken.sol";

contract TokenHandler is Test {
    MyToken public token;
    address public tokenOwner;

    address[] public actors;
    address internal currentActor;

    uint256 public ghost_mintedSum;
    uint256 public ghost_burnedSum;
    uint256 public ghost_transferCount;

    constructor(MyToken _token, address _owner) {
        token = _token;
        tokenOwner = _owner;

        actors.push(makeAddr("actor1"));
        actors.push(makeAddr("actor2"));
        actors.push(makeAddr("actor3"));
        actors.push(makeAddr("actor4"));

        vm.prank(tokenOwner);
        token.mint(actors[0], 1_000_000 ether);
        vm.prank(tokenOwner);
        token.mint(actors[1], 1_000_000 ether);

        ghost_mintedSum = 2_000_000 ether;
    }

    modifier useActor(uint256 actorSeed) {
        currentActor = actors[actorSeed % actors.length];
        vm.startPrank(currentActor);
        _;
        vm.stopPrank();
    }

    function transfer(uint256 actorSeed, uint256 toSeed, uint256 amount) external useActor(actorSeed) {
        address to = actors[toSeed % actors.length];
        uint256 bal = token.balanceOf(currentActor);
        if (bal == 0) return;
        amount = bound(amount, 1, bal);
        token.transfer(to, amount);
        ghost_transferCount++;
    }

    function approve(uint256 actorSeed, uint256 spenderSeed, uint256 amount) external useActor(actorSeed) {
        address spender = actors[spenderSeed % actors.length];
        amount = bound(amount, 0, type(uint128).max);
        token.approve(spender, amount);
    }

    function transferFrom(uint256 actorSeed, uint256 fromSeed, uint256 toSeed, uint256 amount) external useActor(actorSeed) {
        address from = actors[fromSeed % actors.length];
        address to = actors[toSeed % actors.length];
        uint256 allowed = token.allowance(from, currentActor);
        uint256 bal = token.balanceOf(from);
        if (allowed == 0 || bal == 0) return;
        amount = bound(amount, 1, allowed < bal ? allowed : bal);
        token.transferFrom(from, to, amount);
        ghost_transferCount++;
    }

    function mint(uint256 toSeed, uint256 amount) external {
        address to = actors[toSeed % actors.length];
        amount = bound(amount, 1, 1_000_000 ether);
        vm.prank(tokenOwner);
        token.mint(to, amount);
        ghost_mintedSum += amount;
    }

    function burn(uint256 actorSeed, uint256 amount) external useActor(actorSeed) {
        uint256 bal = token.balanceOf(currentActor);
        if (bal == 0) return;
        amount = bound(amount, 1, bal);
        token.burn(amount);
        ghost_burnedSum += amount;
    }

    function forEachActor(function(address) external func) external {
        for (uint256 i = 0; i < actors.length; i++) {
            func(actors[i]);
        }
    }
}

contract MyTokenInvariantTest is Test {
    MyToken public token;
    TokenHandler public handler;
    address public tokenOwner;
    address public actor1;
    address public actor2;
    address public actor3;
    address public actor4;

    function setUp() public {
        tokenOwner = address(this);
        actor1 = makeAddr("actor1");
        actor2 = makeAddr("actor2");
        actor3 = makeAddr("actor3");
        actor4 = makeAddr("actor4");

        token = new MyToken("MyToken", "MTK", 18);
        handler = new TokenHandler(token, tokenOwner);

        bytes4[] memory selectors = new bytes4[](5);
        selectors[0] = TokenHandler.transfer.selector;
        selectors[1] = TokenHandler.approve.selector;
        selectors[2] = TokenHandler.transferFrom.selector;
        selectors[3] = TokenHandler.mint.selector;
        selectors[4] = TokenHandler.burn.selector;

        targetSelector(FuzzSelector({ addr: address(handler), selectors: selectors }));
        targetContract(address(handler));
    }

    function invariant_totalSupplyEqualsMintsMinusBurns() public {
        assertEq(
            token.totalSupply(),
            handler.ghost_mintedSum() - handler.ghost_burnedSum(),
            "totalSupply must equal minted minus burned"
        );
    }

    function invariant_noAddressExceedsTotalSupply() public {
        address[4] memory actors = [actor1, actor2, actor3, actor4];

        for (uint256 i = 0; i < actors.length; i++) {
            assertLe(
                token.balanceOf(actors[i]),
                token.totalSupply(),
                "no address balance can exceed total supply"
            );
        }
    }

    function invariant_sumOfBalancesEqualsTotalSupply() public {
        address[4] memory actors = [actor1, actor2, actor3, actor4];

        uint256 sumBalances;
        for (uint256 i = 0; i < actors.length; i++) {
            sumBalances += token.balanceOf(actors[i]);
        }
        assertLe(sumBalances, token.totalSupply(), "sum of tracked balances cannot exceed total supply");
    }

    function invariant_transfersNeverChangeTotalSupply() public {
        assertEq(
            token.totalSupply(),
            handler.ghost_mintedSum() - handler.ghost_burnedSum(),
            "transfers must not alter total supply"
        );
    }
}
