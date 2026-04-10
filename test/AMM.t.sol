// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Test.sol";
import "../src/AMM.sol";
import "../src/TokenA.sol";
import "../src/TokenB.sol";

contract AMMTest is Test {
    TokenA public tokenA;
    TokenB public tokenB;
    AMM public amm;

    address public alice;
    address public bob;
    address public carol;

    uint256 public constant INITIAL_SUPPLY = 1_000_000 ether;

    function setUp() public {
        tokenA = new TokenA();
        tokenB = new TokenB();
        amm = new AMM(address(tokenA), address(tokenB), "AMM LP", "ALP");

        alice = makeAddr("alice");
        bob = makeAddr("bob");
        carol = makeAddr("carol");

        tokenA.mint(alice, INITIAL_SUPPLY);
        tokenA.mint(bob, INITIAL_SUPPLY);
        tokenA.mint(carol, INITIAL_SUPPLY);

        tokenB.mint(alice, INITIAL_SUPPLY);
        tokenB.mint(bob, INITIAL_SUPPLY);
        tokenB.mint(carol, INITIAL_SUPPLY);
    }

    function test_addLiquidityFirstProvider() public {
        vm.startPrank(alice);
        tokenA.approve(address(amm), 1_000 ether);
        tokenB.approve(address(amm), 1_000 ether);

        uint256 minted = amm.addLiquidity(1_000 ether, 1_000 ether, 1);

        assertEq(minted, 1_000 ether);
        assertEq(amm.lpToken().balanceOf(alice), 1_000 ether);

        (uint256 reserveA, uint256 reserveB) = amm.getReserves();
        assertEq(reserveA, 1_000 ether);
        assertEq(reserveB, 1_000 ether);
        vm.stopPrank();
    }

    function test_addLiquiditySubsequentProvider() public {
        vm.startPrank(alice);
        tokenA.approve(address(amm), 1_000 ether);
        tokenB.approve(address(amm), 1_000 ether);
        amm.addLiquidity(1_000 ether, 1_000 ether, 1);
        vm.stopPrank();

        vm.startPrank(bob);
        tokenA.approve(address(amm), 500 ether);
        tokenB.approve(address(amm), 500 ether);
        uint256 minted = amm.addLiquidity(500 ether, 500 ether, 1);

        assertEq(minted, 500 ether);
        assertEq(amm.lpToken().balanceOf(bob), 500 ether);
        vm.stopPrank();
    }

    function test_removeLiquidityPartial() public {
        vm.startPrank(alice);
        tokenA.approve(address(amm), 1_000 ether);
        tokenB.approve(address(amm), 1_000 ether);
        amm.addLiquidity(1_000 ether, 1_000 ether, 1);
        amm.removeLiquidity(500 ether, 500 ether, 500 ether);
        vm.stopPrank();

        assertEq(tokenA.balanceOf(alice), INITIAL_SUPPLY - 500 ether);
        assertEq(tokenB.balanceOf(alice), INITIAL_SUPPLY - 500 ether);
        assertEq(amm.lpToken().balanceOf(alice), 500 ether);
    }

    function test_removeLiquidityFull() public {
        vm.startPrank(alice);
        tokenA.approve(address(amm), 1_000 ether);
        tokenB.approve(address(amm), 1_000 ether);
        amm.addLiquidity(1_000 ether, 1_000 ether, 1);
        amm.removeLiquidity(1_000 ether, 1_000 ether, 1_000 ether);
        vm.stopPrank();

        assertEq(tokenA.balanceOf(alice), INITIAL_SUPPLY);
        assertEq(tokenB.balanceOf(alice), INITIAL_SUPPLY);
        assertEq(amm.lpToken().balanceOf(alice), 0);

        (uint256 reserveA, uint256 reserveB) = amm.getReserves();
        assertEq(reserveA, 0);
        assertEq(reserveB, 0);
    }

    function test_swapTokenAtoB() public {
        vm.startPrank(alice);
        tokenA.approve(address(amm), 1_000 ether);
        tokenB.approve(address(amm), 1_000 ether);
        amm.addLiquidity(1_000 ether, 1_000 ether, 1);
        vm.stopPrank();

        uint256 amountIn = 100 ether;
        uint256 expectedOut = amm.getAmountOut(amountIn, 1_000 ether, 1_000 ether);

        vm.startPrank(bob);
        tokenA.approve(address(amm), amountIn);
        amm.swap(address(tokenA), amountIn, expectedOut);
        vm.stopPrank();

        assertEq(tokenB.balanceOf(bob), expectedOut);
    }

    function test_swapTokenBtoA() public {
        vm.startPrank(alice);
        tokenA.approve(address(amm), 1_000 ether);
        tokenB.approve(address(amm), 1_000 ether);
        amm.addLiquidity(1_000 ether, 1_000 ether, 1);
        vm.stopPrank();

        uint256 amountIn = 100 ether;
        uint256 expectedOut = amm.getAmountOut(amountIn, 1_000 ether, 1_000 ether);

        vm.startPrank(bob);
        tokenB.approve(address(amm), amountIn);
        amm.swap(address(tokenB), amountIn, expectedOut);
        vm.stopPrank();

        assertEq(tokenA.balanceOf(bob), expectedOut);
    }

    function test_kIncreasesAfterSwap() public {
        vm.startPrank(alice);
        tokenA.approve(address(amm), 1_000 ether);
        tokenB.approve(address(amm), 1_000 ether);
        amm.addLiquidity(1_000 ether, 1_000 ether, 1);
        vm.stopPrank();

        (uint256 reserveA0, uint256 reserveB0) = amm.getReserves();
        uint256 k0 = reserveA0 * reserveB0;

        vm.startPrank(bob);
        tokenA.approve(address(amm), 100 ether);
        amm.swap(address(tokenA), 100 ether, 1);
        vm.stopPrank();

        (uint256 reserveA1, uint256 reserveB1) = amm.getReserves();
        uint256 k1 = reserveA1 * reserveB1;

        assertGe(k1, k0);
    }

    function test_swap_revertsWhenOutputBelowMinimum() public {
        vm.startPrank(alice);
        tokenA.approve(address(amm), 1_000 ether);
        tokenB.approve(address(amm), 1_000 ether);
        amm.addLiquidity(1_000 ether, 1_000 ether, 1);
        vm.stopPrank();

        vm.startPrank(bob);
        tokenA.approve(address(amm), 100 ether);
        vm.expectRevert(abi.encodeWithSelector(AMM.InsufficientOutputAmount.selector));
        amm.swap(address(tokenA), 100 ether, 200 ether);
        vm.stopPrank();
    }

    function test_addLiquidity_revertsOnZeroAmount() public {
        vm.expectRevert(abi.encodeWithSelector(AMM.ZeroAmount.selector));
        amm.addLiquidity(0, 100 ether, 1);
    }

    function test_swap_revertsOnZeroAmount() public {
        vm.expectRevert(abi.encodeWithSelector(AMM.ZeroAmount.selector));
        amm.swap(address(tokenA), 0, 1);
    }

    function test_largeSwapHasPriceImpact() public {
        vm.startPrank(alice);
        tokenA.approve(address(amm), 1_000 ether);
        tokenB.approve(address(amm), 1_000 ether);
        amm.addLiquidity(1_000 ether, 1_000 ether, 1);
        vm.stopPrank();

        vm.startPrank(bob);
        tokenA.approve(address(amm), 900 ether);
        uint256 amountOut = amm.getAmountOut(900 ether, 1_000 ether, 1_000 ether);
        assertLt(amountOut, 900 ether);
        amm.swap(address(tokenA), 900 ether, 1);
        vm.stopPrank();
    }

    function testFuzz_swap(address trader, uint256 amountIn, bool direction) public {
        vm.assume(trader != address(0));
        amountIn = bound(amountIn, 1 ether, 500 ether);

        vm.startPrank(alice);
        tokenA.approve(address(amm), 1_000 ether);
        tokenB.approve(address(amm), 1_000 ether);
        amm.addLiquidity(1_000 ether, 1_000 ether, 1);
        vm.stopPrank();

        if (direction) {
            tokenA.mint(trader, amountIn);
            vm.startPrank(trader);
            tokenA.approve(address(amm), amountIn);
            uint256 output = amm.swap(address(tokenA), amountIn, 1);
            assertGt(output, 0);
            assertEq(tokenB.balanceOf(trader), output);
            vm.stopPrank();
        } else {
            tokenB.mint(trader, amountIn);
            vm.startPrank(trader);
            tokenB.approve(address(amm), amountIn);
            uint256 output = amm.swap(address(tokenB), amountIn, 1);
            assertGt(output, 0);
            assertEq(tokenA.balanceOf(trader), output);
            vm.stopPrank();
        }
    }
}
