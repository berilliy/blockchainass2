// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "forge-std/Test.sol";
import "../src/MyToken.sol";

contract MyTokenTest is Test {
    MyToken public token;

    address public owner;
    address public alice;
    address public bob;
    address public charlie;

    uint256 constant INITIAL_SUPPLY = 1_000_000 ether;
    uint256 constant TRANSFER_AMOUNT = 1_000 ether;

    event Transfer(address indexed from, address indexed to, uint256 value);
    event Approval(address indexed owner, address indexed spender, uint256 value);

    function setUp() public {
        owner = address(this);
        alice = makeAddr("alice");
        bob = makeAddr("bob");
        charlie = makeAddr("charlie");

        token = new MyToken("MyToken", "MTK", 18);
        token.mint(owner, INITIAL_SUPPLY);
    }

    function test_name() public view {
        assertEq(token.name(), "MyToken");
    }

    function test_symbol() public view {
        assertEq(token.symbol(), "MTK");
    }

    function test_decimals() public view {
        assertEq(token.decimals(), 18);
    }

    function test_totalSupplyAfterMint() public view {
        assertEq(token.totalSupply(), INITIAL_SUPPLY);
    }

    function test_balanceOfOwnerAfterMint() public view {
        assertEq(token.balanceOf(owner), INITIAL_SUPPLY);
    }

    function test_mint_revertsOnZeroAddress() public {
        vm.expectRevert(MyToken.ZeroAddress.selector);
        token.mint(address(0), 100 ether);
    }

    function test_mint_revertsOnZeroAmount() public {
        vm.expectRevert(MyToken.ZeroAmount.selector);
        token.mint(alice, 0);
    }

    function test_mint_revertsIfNotOwner() public {
        vm.prank(alice);
        vm.expectRevert(MyToken.NotOwner.selector);
        token.mint(alice, 100 ether);
    }

    function test_mint_increasesTotalSupply() public {
        uint256 supplyBefore = token.totalSupply();
        token.mint(alice, 500 ether);
        assertEq(token.totalSupply(), supplyBefore + 500 ether);
    }

    function test_mint_emitsTransferFromZero() public {
        vm.expectEmit(true, true, false, true);
        emit Transfer(address(0), alice, 100 ether);
        token.mint(alice, 100 ether);
    }

    function test_transfer_basic() public {
        token.transfer(alice, TRANSFER_AMOUNT);
        assertEq(token.balanceOf(alice), TRANSFER_AMOUNT);
        assertEq(token.balanceOf(owner), INITIAL_SUPPLY - TRANSFER_AMOUNT);
    }

    function test_transfer_emitsEvent() public {
        vm.expectEmit(true, true, false, true);
        emit Transfer(owner, alice, TRANSFER_AMOUNT);
        token.transfer(alice, TRANSFER_AMOUNT);
    }

    function test_transfer_revertsOnInsufficientBalance() public {
        vm.prank(alice);
        vm.expectRevert(
            abi.encodeWithSelector(MyToken.InsufficientBalance.selector, 0, TRANSFER_AMOUNT)
        );
        token.transfer(bob, TRANSFER_AMOUNT);
    }

    function test_transfer_revertsToZeroAddress() public {
        vm.expectRevert(MyToken.ZeroAddress.selector);
        token.transfer(address(0), TRANSFER_AMOUNT);
    }

    function test_transfer_selfTransfer() public {
        uint256 balBefore = token.balanceOf(owner);
        token.transfer(owner, TRANSFER_AMOUNT);
        assertEq(token.balanceOf(owner), balBefore);
    }

    function test_transfer_fullBalance() public {
        token.transfer(alice, INITIAL_SUPPLY);
        assertEq(token.balanceOf(alice), INITIAL_SUPPLY);
        assertEq(token.balanceOf(owner), 0);
    }

    function test_approve_setsAllowance() public {
        token.approve(alice, TRANSFER_AMOUNT);
        assertEq(token.allowance(owner, alice), TRANSFER_AMOUNT);
    }

    function test_approve_emitsEvent() public {
        vm.expectEmit(true, true, false, true);
        emit Approval(owner, alice, TRANSFER_AMOUNT);
        token.approve(alice, TRANSFER_AMOUNT);
    }

    function test_approve_revertsSpenderZeroAddress() public {
        vm.expectRevert(MyToken.ZeroAddress.selector);
        token.approve(address(0), TRANSFER_AMOUNT);
    }

    function test_approve_overwritesExistingAllowance() public {
        token.approve(alice, TRANSFER_AMOUNT);
        token.approve(alice, TRANSFER_AMOUNT * 2);
        assertEq(token.allowance(owner, alice), TRANSFER_AMOUNT * 2);
    }

    function test_approve_maxUint() public {
        token.approve(alice, type(uint256).max);
        assertEq(token.allowance(owner, alice), type(uint256).max);
    }

    function test_transferFrom_basic() public {
        token.approve(alice, TRANSFER_AMOUNT);
        vm.prank(alice);
        token.transferFrom(owner, bob, TRANSFER_AMOUNT);
        assertEq(token.balanceOf(bob), TRANSFER_AMOUNT);
        assertEq(token.balanceOf(owner), INITIAL_SUPPLY - TRANSFER_AMOUNT);
    }

    function test_transferFrom_decreasesAllowance() public {
        token.approve(alice, TRANSFER_AMOUNT * 2);
        vm.prank(alice);
        token.transferFrom(owner, bob, TRANSFER_AMOUNT);
        assertEq(token.allowance(owner, alice), TRANSFER_AMOUNT);
    }

    function test_transferFrom_doesNotDecreaseMaxAllowance() public {
        token.approve(alice, type(uint256).max);
        vm.prank(alice);
        token.transferFrom(owner, bob, TRANSFER_AMOUNT);
        assertEq(token.allowance(owner, alice), type(uint256).max);
    }

    function test_transferFrom_revertsOnInsufficientAllowance() public {
        token.approve(alice, TRANSFER_AMOUNT - 1);
        vm.prank(alice);
        vm.expectRevert(
            abi.encodeWithSelector(
                MyToken.InsufficientAllowance.selector,
                TRANSFER_AMOUNT - 1,
                TRANSFER_AMOUNT
            )
        );
        token.transferFrom(owner, bob, TRANSFER_AMOUNT);
    }

    function test_transferFrom_revertsWithoutApproval() public {
        vm.prank(alice);
        vm.expectRevert(
            abi.encodeWithSelector(MyToken.InsufficientAllowance.selector, 0, TRANSFER_AMOUNT)
        );
        token.transferFrom(owner, bob, TRANSFER_AMOUNT);
    }

    function test_burn_basic() public {
        uint256 burnAmount = 100 ether;
        uint256 supplyBefore = token.totalSupply();
        token.burn(burnAmount);
        assertEq(token.totalSupply(), supplyBefore - burnAmount);
        assertEq(token.balanceOf(owner), INITIAL_SUPPLY - burnAmount);
    }

    function test_burn_revertsOnZeroAmount() public {
        vm.expectRevert(MyToken.ZeroAmount.selector);
        token.burn(0);
    }

    function test_burn_revertsOnInsufficientBalance() public {
        vm.prank(alice);
        vm.expectRevert(
            abi.encodeWithSelector(MyToken.InsufficientBalance.selector, 0, 100 ether)
        );
        token.burn(100 ether);
    }

    function test_transferOwnership() public {
        token.transferOwnership(alice);
        assertEq(token.owner(), alice);
    }

    function test_transferOwnership_revertsToZeroAddress() public {
        vm.expectRevert(MyToken.ZeroAddress.selector);
        token.transferOwnership(address(0));
    }

    function test_transferOwnership_revertsIfNotOwner() public {
        vm.prank(alice);
        vm.expectRevert(MyToken.NotOwner.selector);
        token.transferOwnership(bob);
    }

    function testFuzz_transfer(address to, uint256 amount) public {
        vm.assume(to != address(0));
        vm.assume(to != owner);
        amount = bound(amount, 1, INITIAL_SUPPLY);

        uint256 ownerBalBefore = token.balanceOf(owner);
        uint256 toBalBefore = token.balanceOf(to);

        token.transfer(to, amount);

        assertEq(token.balanceOf(owner), ownerBalBefore - amount);
        assertEq(token.balanceOf(to), toBalBefore + amount);
        assertEq(token.totalSupply(), INITIAL_SUPPLY);
    }

    function testFuzz_mint(address to, uint256 amount) public {
        vm.assume(to != address(0));
        amount = bound(amount, 1, type(uint128).max);

        uint256 supplyBefore = token.totalSupply();
        uint256 balBefore = token.balanceOf(to);

        token.mint(to, amount);

        assertEq(token.totalSupply(), supplyBefore + amount);
        assertEq(token.balanceOf(to), balBefore + amount);
    }

    function testFuzz_approve(address spender, uint256 amount) public {
        vm.assume(spender != address(0));

        token.approve(spender, amount);
        assertEq(token.allowance(owner, spender), amount);
    }

    function testFuzz_transferFrom(address spender, address to, uint256 allowanceAmt, uint256 transferAmt) public {
        vm.assume(spender != address(0));
        vm.assume(to != address(0));
        vm.assume(to != owner);
        vm.assume(spender != owner);
        allowanceAmt = bound(allowanceAmt, 1, INITIAL_SUPPLY);
        transferAmt = bound(transferAmt, 1, allowanceAmt);

        token.approve(spender, allowanceAmt);

        vm.prank(spender);
        token.transferFrom(owner, to, transferAmt);

        assertEq(token.balanceOf(to), transferAmt);
        assertEq(token.balanceOf(owner), INITIAL_SUPPLY - transferAmt);
    }

    function testFuzz_burn(uint256 amount) public {
        amount = bound(amount, 1, INITIAL_SUPPLY);
        uint256 supplyBefore = token.totalSupply();

        token.burn(amount);

        assertEq(token.totalSupply(), supplyBefore - amount);
        assertEq(token.balanceOf(owner), INITIAL_SUPPLY - amount);
    }

    function testFuzz_transferDoesNotAffectThirdParty(
        address third,
        uint256 amount
    ) public {
        vm.assume(third != address(0));
        vm.assume(third != owner);
        vm.assume(third != alice);

        token.mint(third, 500 ether);
        uint256 thirdBalBefore = token.balanceOf(third);

        amount = bound(amount, 1, INITIAL_SUPPLY);
        token.transfer(alice, amount);

        assertEq(token.balanceOf(third), thirdBalBefore);
    }
}
