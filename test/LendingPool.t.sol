// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Test.sol";
import "../src/LendingPool.sol";
import "../src/MockPriceOracle.sol";
import "../src/TokenA.sol";
import "../src/TokenB.sol";

contract LendingPoolTest is Test {
    TokenA public collateralToken;
    TokenB public borrowToken;
    MockPriceOracle public oracle;
    LendingPool public pool;

    address public alice;
    address public liquidator;

    uint256 public constant INITIAL_SUPPLY = 1_000_000 ether;

    function setUp() public {
        collateralToken = new TokenA();
        borrowToken = new TokenB();
        oracle = new MockPriceOracle(1e18);
        pool = new LendingPool(IERC20(address(collateralToken)), IERC20(address(borrowToken)), oracle);

        alice = makeAddr("alice");
        liquidator = makeAddr("liquidator");

        collateralToken.mint(alice, INITIAL_SUPPLY);
        borrowToken.mint(alice, INITIAL_SUPPLY);
        borrowToken.mint(liquidator, INITIAL_SUPPLY);
        borrowToken.mint(address(pool), INITIAL_SUPPLY);
    }

    function test_depositAndWithdraw() public {
        vm.startPrank(alice);
        collateralToken.approve(address(pool), 1_000 ether);
        pool.deposit(1_000 ether);
        pool.withdraw(500 ether);
        vm.stopPrank();

        assertEq(collateralToken.balanceOf(alice), INITIAL_SUPPLY - 500 ether);
        (uint256 collateralBalance, uint256 debtBalance, ) = pool.getPosition(alice);
        assertEq(collateralBalance, 500 ether);
        assertEq(debtBalance, 0);
    }

    function test_borrowWithinLTV() public {
        vm.startPrank(alice);
        collateralToken.approve(address(pool), 1_000 ether);
        pool.deposit(1_000 ether);
        pool.borrow(750 ether);
        vm.stopPrank();

        (, uint256 debtBalance, ) = pool.getPosition(alice);
        assertGt(debtBalance, 0);
        assertEq(borrowToken.balanceOf(alice), 750 ether);
    }

    function test_borrowAboveLTVReverts() public {
        vm.startPrank(alice);
        collateralToken.approve(address(pool), 1_000 ether);
        pool.deposit(1_000 ether);
        vm.expectRevert(LendingPool.InsufficientCollateral.selector);
        pool.borrow(751 ether);
        vm.stopPrank();
    }

    function test_partialAndFullRepayment() public {
        vm.startPrank(alice);
        collateralToken.approve(address(pool), 1_000 ether);
        pool.deposit(1_000 ether);
        pool.borrow(500 ether);
        borrowToken.approve(address(pool), 200 ether);
        pool.repay(200 ether);
        (, uint256 debtBalance1, ) = pool.getPosition(alice);
        assertLt(debtBalance1, 500 ether);
        borrowToken.approve(address(pool), 400 ether);
        pool.repay(400 ether);
        (, uint256 debtBalance2, ) = pool.getPosition(alice);
        assertEq(debtBalance2, 0);
        vm.stopPrank();
    }

    function test_interestAccruesOverTime() public {
        vm.startPrank(alice);
        collateralToken.approve(address(pool), 1_000 ether);
        pool.deposit(1_000 ether);
        pool.borrow(500 ether);
        vm.stopPrank();

        uint256 debtBefore = pool.getAccruedDebt(alice);
        vm.warp(block.timestamp + 365 days);
        uint256 debtAfter = pool.getAccruedDebt(alice);

        assertGt(debtAfter, debtBefore);
    }

    function test_liquidationAfterPriceDrop() public {
        vm.startPrank(alice);
        collateralToken.approve(address(pool), 1_000 ether);
        pool.deposit(1_000 ether);
        pool.borrow(750 ether);
        vm.stopPrank();

        oracle.setPrice(5e17);

        vm.startPrank(liquidator);
        borrowToken.approve(address(pool), 500 ether);
        pool.liquidate(alice, 500 ether);
        vm.stopPrank();

        (uint256 collateralBalance, uint256 debtBalance, ) = pool.getPosition(alice);
        assertLt(collateralBalance, 1_000 ether);
        assertLt(debtBalance, 750 ether);
    }

    function test_borrowRevertsWithoutCollateral() public {
        vm.startPrank(alice);
        vm.expectRevert(LendingPool.InsufficientCollateral.selector);
        pool.borrow(1 ether);
        vm.stopPrank();
    }

    function test_withdrawRevertsWhenUndercollateralized() public {
        vm.startPrank(alice);
        collateralToken.approve(address(pool), 1_000 ether);
        pool.deposit(1_000 ether);
        pool.borrow(700 ether);
        vm.expectRevert(LendingPool.HealthFactorTooLow.selector);
        pool.withdraw(400 ether);
        vm.stopPrank();
    }
}
