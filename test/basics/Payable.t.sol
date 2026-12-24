// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test} from "forge-std/Test.sol";
import {Payable} from "../../src/basics/Payable.sol";

// ============================================================
// Payable.t.sol — Tests for Payable.sol
// ============================================================
// vm.deal(addr, amount)  — set addr's ETH balance
// hoax(addr, amount)     — deal + prank in one call
// ============================================================

contract PayableTest is Test {
    Payable public p;
    address public owner;
    address public alice;
    address public bob;

    uint256 constant START_ETH = 10 ether;

    function setUp() public {
        owner = makeAddr("owner");
        alice = makeAddr("alice");
        bob = makeAddr("bob");

        vm.deal(owner, START_ETH);
        vm.prank(owner);
        p = new Payable{value: 0.1 ether}();

        vm.deal(alice, START_ETH);
        vm.deal(bob, START_ETH);
    }

    // --- Constructor seeded with 0.1 ETH ---
    function test_Constructor_HasInitialBalance() public view {
        assertEq(address(p).balance, 0.1 ether);
        assertEq(p.owner(), owner);
    }

    // --- deposit records and holds ETH ---
    function test_Deposit_RecordsAndHoldsETH() public {
        vm.prank(alice);
        p.deposit{value: 1 ether}();
        assertEq(p.deposits(alice), 1 ether);
        assertEq(address(p).balance, 1.1 ether);
    }

    // --- deposit revert: zero value ---
    function test_Deposit_Revert_ZeroValue() public {
        vm.prank(alice);
        vm.expectRevert(Payable.ZeroValue.selector);
        p.deposit{value: 0}();
    }

    // --- deposit emits Deposited event ---
    function test_Deposit_EmitsDeposited() public {
        vm.expectEmit(true, false, false, true);
        emit Payable.Deposited(alice, 2 ether);
        vm.prank(alice);
        p.deposit{value: 2 ether}();
    }

    // --- withdraw returns ETH ---
    function test_Withdraw_SendsETHBack() public {
        vm.prank(alice);
        p.deposit{value: 2 ether}();
        uint256 before = alice.balance;
        vm.prank(alice);
        p.withdraw(1 ether);
        assertEq(alice.balance, before + 1 ether);
        assertEq(p.deposits(alice), 1 ether);
    }

    // --- withdraw revert: over-withdrawal ---
    function test_Withdraw_Revert_InsufficientDeposit() public {
        vm.prank(alice);
        p.deposit{value: 0.5 ether}();
        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(Payable.InsufficientDeposit.selector, 1 ether, 0.5 ether));
        p.withdraw(1 ether);
    }

    // --- receive(): plain ETH send credits deposit ---
    function test_Receive_CreditDeposit() public {
        vm.prank(alice);
        (bool ok,) = address(p).call{value: 1 ether}("");
        assertTrue(ok);
        assertEq(p.deposits(alice), 1 ether);
    }

    // --- receive() emits Received ---
    function test_Receive_EmitsReceived() public {
        vm.expectEmit(true, false, false, true);
        emit Payable.Received(alice, 1 ether);
        vm.prank(alice);
        (bool ok,) = address(p).call{value: 1 ether}("");
        assertTrue(ok);
    }

    // --- fallback(): unknown selector is accepted, but the ETH is not credited ---
    function test_Fallback_KeepsETHWithoutCredit() public {
        vm.expectEmit(true, false, false, true);
        emit Payable.FallbackCalled(alice, 0.5 ether, hex"deadbeef");
        vm.prank(alice);
        (bool ok,) = address(p).call{value: 0.5 ether}(hex"deadbeef");

        assertTrue(ok);
        assertEq(address(p).balance, 0.6 ether);
        assertEq(p.deposits(alice), 0);
    }

    // --- sweepAll: owner drains contract ---
    function test_SweepAll_OwnerDrains() public {
        vm.prank(alice);
        p.deposit{value: 3 ether}();
        uint256 ownerBefore = owner.balance;
        uint256 contractBal = address(p).balance;
        vm.prank(owner);
        p.sweepAll();
        assertEq(address(p).balance, 0);
        assertEq(owner.balance, ownerBefore + contractBal);
    }

    // --- sweepAll revert: not owner ---
    function test_SweepAll_Revert_NotOwner() public {
        vm.prank(alice);
        vm.expectRevert(Payable.Unauthorized.selector);
        p.sweepAll();
    }

    // --- Fuzz: deposit any valid amount ---
    function testFuzz_Deposit(uint256 amount) public {
        amount = bound(amount, 1, START_ETH);
        vm.prank(alice);
        p.deposit{value: amount}();
        assertEq(p.deposits(alice), amount);
    }
}
