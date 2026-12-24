// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test} from "forge-std/Test.sol";
import {Storage} from "../../src/basics/Storage.sol";

// ============================================================
// Storage.t.sol — Tests for Storage.sol
// ============================================================
// Cheatcodes used:
//   makeAddr("label")        — deterministic fake address
//   vm.prank(addr)           — next call's msg.sender = addr
//   vm.expectRevert(err)     — next call must revert with err
//   vm.expectEmit(...)       — next call must emit specified event
//   vm.load / vm.store       — read / write one raw storage slot
//   testFuzz_*(fuzzInput)    — Forge runs 256 random inputs
// ============================================================

contract StorageTest is Test {
    Storage public s;
    address public owner;
    address public alice;
    address public bob;

    function setUp() public {
        owner = makeAddr("owner");
        alice = makeAddr("alice");
        bob = makeAddr("bob");

        vm.prank(owner);
        s = new Storage("TestLab");
    }

    // --- Constructor state ---
    function test_Constructor_SetsOwnerNameAndDefaults() public view {
        assertEq(s.owner(), owner);
        assertEq(s.name(), "TestLab");
        assertFalse(s.locked());
        assertEq(s.storedNumber(), 0);
    }

    // --- setNumber happy path ---
    function test_SetNumber_ByOwner() public {
        vm.prank(owner);
        s.setNumber(99);
        assertEq(s.getStoredNumber(), 99);
    }

    // --- setNumber revert: not owner ---
    function test_SetNumber_Revert_NotOwner() public {
        vm.prank(alice);
        vm.expectRevert(Storage.Unauthorized.selector);
        s.setNumber(99);
    }

    // --- setNumber revert: locked ---
    function test_SetNumber_Revert_WhenLocked() public {
        vm.prank(owner);
        s.setLocked(true);
        vm.prank(owner);
        vm.expectRevert(Storage.Locked.selector);
        s.setNumber(99);
    }

    // --- setNumber emits NumberUpdated ---
    function test_SetNumber_EmitsNumberUpdated() public {
        vm.prank(owner); // prime oldValue = 10
        s.setNumber(10);

        vm.expectEmit(true, false, false, true);
        emit Storage.NumberUpdated(owner, 10, 20);

        vm.prank(owner);
        s.setNumber(20);
    }

    // --- register happy path ---
    function test_Register_CreatesUser() public {
        vm.prank(alice);
        s.register(2);
        (uint256 bal, bool active, uint8 role) = s.users(alice);
        assertEq(bal, 0);
        assertTrue(active);
        assertEq(role, 2);
    }

    // --- register revert: double register ---
    function test_Register_Revert_AlreadyRegistered() public {
        vm.prank(alice);
        s.register(1);
        vm.prank(alice);
        vm.expectRevert(Storage.AlreadyRegistered.selector);
        s.register(1);
    }

    // --- addBalance happy path ---
    function test_AddBalance_UpdatesBothMappings() public {
        vm.prank(alice);
        s.register(1);
        vm.prank(owner);
        s.addBalance(alice, 500);
        (uint256 bal,,) = s.users(alice);
        assertEq(bal, 500);
        assertEq(s.balances(alice), 500);
    }

    // --- addBalance revert: not owner ---
    function test_AddBalance_Revert_NotOwner() public {
        vm.prank(alice);
        s.register(1);
        vm.prank(bob);
        vm.expectRevert(Storage.Unauthorized.selector);
        s.addBalance(alice, 100);
    }

    // --- Fuzz: setNumber accepts any uint256 ---
    function testFuzz_SetNumber(uint256 val) public {
        vm.prank(owner);
        s.setNumber(val);
        assertEq(s.getStoredNumber(), val);
    }

    // --- addBalance revert: a credit before register() would be lost by one mapping ---
    function test_AddBalance_Revert_NotRegistered() public {
        vm.prank(owner);
        vm.expectRevert(Storage.NotRegistered.selector);
        s.addBalance(alice, 500);
    }

    // --- Raw storage: writing to the computed slot really changes alice's balance ---
    function test_BalanceSlotOf_PointsToTheRealBalance() public {
        vm.store(address(s), s.balanceSlotOf(alice), bytes32(uint256(777)));

        assertEq(s.balances(alice), 777);
    }

    // --- Raw storage: `owner` (20 bytes) and `locked` (1 byte) share slot 1 ---
    function test_OwnerAndLocked_ShareSlotOne() public {
        vm.prank(owner);
        s.setLocked(true);

        uint256 slotOne = uint256(vm.load(address(s), bytes32(uint256(1))));
        assertEq(address(uint160(slotOne)), owner);
        assertEq(slotOne >> 160, 1);
    }
}
