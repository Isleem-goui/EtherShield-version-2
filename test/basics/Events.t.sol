// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test, Vm} from "forge-std/Test.sol";
import {Events} from "../../src/basics/Events.sol";

// ============================================================
// Events.t.sol — Tests for Events.sol
// ============================================================
// vm.expectEmit(checkTopic1, checkTopic2, checkTopic3, checkData)
//   Call BEFORE the action that should emit.
//   Then emit the EXPECTED event with exact expected values.
//   Then call the function.  Forge compares real vs expected.
// ============================================================

contract EventsTest is Test {
    Events public e;
    address alice;
    address bob;

    function setUp() public {
        e = new Events();
        alice = makeAddr("alice");
        bob = makeAddr("bob");
    }

    // --- mint updates balance ---
    function test_Mint_UpdatesBalance() public {
        e.mint(alice, 100 ether);
        assertEq(e.balanceOf(alice), 100 ether);
    }

    // --- mint emits Transfer(address(0), alice, amount) ---
    function test_Mint_EmitsTransfer() public {
        vm.expectEmit(true, true, false, true);
        emit Events.Transfer(address(0), alice, 100 ether);
        e.mint(alice, 100 ether);
    }

    // --- transfer moves balance ---
    function test_Transfer_MovesBalance() public {
        e.mint(alice, 1000 ether);
        vm.prank(alice);
        e.transfer(bob, 300 ether);
        assertEq(e.balanceOf(alice), 700 ether);
        assertEq(e.balanceOf(bob), 300 ether);
    }

    // --- transfer emits Transfer(alice, bob, amount) ---
    function test_Transfer_EmitsTransfer() public {
        e.mint(alice, 1000 ether);
        vm.expectEmit(true, true, false, true);
        emit Events.Transfer(alice, bob, 500 ether);
        vm.prank(alice);
        e.transfer(bob, 500 ether);
    }

    // --- transfer revert: insufficient balance ---
    function test_Transfer_Revert_InsufficientBalance() public {
        e.mint(alice, 10 ether);
        vm.prank(alice);
        vm.expectRevert("Insufficient balance");
        e.transfer(bob, 100 ether);
    }

    // --- setValue emits ValueChanged with indexed id ---
    function test_SetValue_EmitsValueChanged() public {
        e.setValue(0, 100);
        vm.expectEmit(true, false, false, true);
        emit Events.ValueChanged(0, 100, 200);
        e.setValue(0, 200);
    }

    // --- createValue returns incrementing IDs ---
    function test_CreateValue_IncrementingIds() public {
        assertEq(e.createValue(10), 0);
        assertEq(e.createValue(20), 1);
        assertEq(e.values(0), 10);
        assertEq(e.values(1), 20);
    }

    // --- raw log: topic 0 is the signature hash, indexed params come next ---
    function test_Transfer_RawLogLayout() public {
        vm.recordLogs();
        e.mint(alice, 100 ether);
        Vm.Log[] memory logs = vm.getRecordedLogs();

        assertEq(logs[0].topics.length, 3);
        assertEq(logs[0].topics[0], keccak256("Transfer(address,address,uint256)"));
        assertEq(logs[0].topics[2], bytes32(uint256(uint160(alice))));
        assertEq(abi.decode(logs[0].data, (uint256)), 100 ether);
    }

    // --- anonymous event: no topic 0 ---
    function test_Ping_HasNoTopic() public {
        vm.recordLogs();
        e.ping();
        Vm.Log[] memory logs = vm.getRecordedLogs();

        assertEq(logs[0].topics.length, 0);
        assertEq(abi.decode(logs[0].data, (uint256)), block.timestamp);
    }

    // --- Fuzz: mint then transfer any valid amount ---
    function testFuzz_MintAndTransfer(uint256 amount) public {
        amount = bound(amount, 1, type(uint128).max);
        e.mint(alice, amount);
        uint256 half = amount / 2;
        vm.prank(alice);
        e.transfer(bob, half);
        assertEq(e.balanceOf(alice), amount - half);
        assertEq(e.balanceOf(bob), half);
    }
}
