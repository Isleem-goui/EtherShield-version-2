// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test} from "forge-std/Test.sol";
import {GasLab} from "../../src/basics/GasLab.sol";

// ============================================================
// GasLab.t.sol — Gas comparison tests
// ============================================================
// Run:  forge test --match-contract GasLabTest --gas-report -vvv
//
// Look at the gas report table: compare
//   incrementLoop_EXPENSIVE  vs  incrementLoop_CHEAP
//   sumArray_MEMORY          vs  sumArray_CALLDATA
//   writeUnpacked            vs  writePacked
//   checkedLoop              vs  uncheckedLoop
// ============================================================

contract GasLabTest is Test {
    GasLab public g;

    function setUp() public {
        g = new GasLab();
    }

    // --- Correctness: both loops produce the same counter ---
    function test_ExpensiveLoop_CorrectResult() public {
        g.incrementLoop_EXPENSIVE(10);
        assertEq(g.counter(), 10);
    }

    function test_CheapLoop_CorrectResult() public {
        g.incrementLoop_CHEAP(10);
        assertEq(g.counter(), 10);
    }

    // --- Gas: each lesson's cheap version must really cost less ---
    function _gasOf(bytes memory data) private returns (uint256 used) {
        uint256 start = vm.snapshotState();
        vm.cool(address(g)); // same cold storage for every measurement

        uint256 before = gasleft();
        (bool ok,) = address(g).call(data);
        used = before - gasleft();

        assertTrue(ok);
        vm.revertToState(start);
    }

    function test_Gas_CachingStorageIsCheaper() public {
        uint256 expensive = _gasOf(abi.encodeCall(g.incrementLoop_EXPENSIVE, (50)));
        uint256 cheap = _gasOf(abi.encodeCall(g.incrementLoop_CHEAP, (50)));
        assertLt(cheap, expensive);
    }

    function test_Gas_CalldataIsCheaperThanMemory() public {
        uint256[] memory arr = new uint256[](50);
        uint256 expensive = _gasOf(abi.encodeCall(g.sumArray_MEMORY, (arr)));
        uint256 cheap = _gasOf(abi.encodeCall(g.sumArray_CALLDATA, (arr)));
        assertLt(cheap, expensive);
    }

    // Three new slots (3 x 22 100 gas) against one: packing saves two of them.
    function test_Gas_PackingSavesTwoStorageWrites() public {
        uint256 expensive = _gasOf(abi.encodeCall(g.writeUnpacked, (1, 2, 3)));
        uint256 cheap = _gasOf(abi.encodeCall(g.writePacked, (1, 2, 3)));
        assertGt(expensive - cheap, 40_000);
    }

    // At least 50 gas saved per iteration, so the lesson is about the sum, not about noise.
    function test_Gas_UncheckedSumIsCheaper() public {
        uint256 expensive = _gasOf(abi.encodeCall(g.checkedLoop, (100)));
        uint256 cheap = _gasOf(abi.encodeCall(g.uncheckedLoop, (100)));
        assertGt(expensive - cheap, 100 * 50);
    }

    // --- Fuzz: both loops give identical result ---
    function testFuzz_BothLoops_SameResult(uint256 n) public {
        n = bound(n, 0, 100);
        GasLab g2 = new GasLab();
        g.incrementLoop_EXPENSIVE(n);
        g2.incrementLoop_CHEAP(n);
        assertEq(g.counter(), g2.counter());
    }

    // --- Array sum: both variants correct ---
    function test_SumArray_Memory() public view {
        uint256[] memory arr = new uint256[](5);
        arr[0] = 10;
        arr[1] = 20;
        arr[2] = 30;
        arr[3] = 40;
        arr[4] = 50;
        assertEq(g.sumArray_MEMORY(arr), 150);
    }

    function test_SumArray_Calldata() public view {
        uint256[] memory arr = new uint256[](5);
        arr[0] = 10;
        arr[1] = 20;
        arr[2] = 30;
        arr[3] = 40;
        arr[4] = 50;
        assertEq(g.sumArray_CALLDATA(arr), 150);
    }

    // --- Struct packing: correctness ---
    function test_WriteUnpacked() public {
        g.writeUnpacked(1, 2, 3);
        (uint256 a, uint256 b, uint256 c) = g.unpacked();
        assertEq(a, 1);
        assertEq(b, 2);
        assertEq(c, 3);
    }

    function test_WritePacked() public {
        g.writePacked(1, 2, 3);
        (uint64 a, uint64 b, uint64 c) = g.packed();
        assertEq(a, 1);
        assertEq(b, 2);
        assertEq(c, 3);
    }

    // --- Unchecked: both give same sum ---
    function test_CheckedLoop_Sum() public view {
        // sum 0..9 = 45
        assertEq(g.checkedLoop(10), 45);
    }

    function test_UncheckedLoop_Sum() public view {
        assertEq(g.uncheckedLoop(10), 45);
    }

    function testFuzz_CheckedVsUnchecked(uint256 n) public view {
        n = bound(n, 0, 500);
        assertEq(g.checkedLoop(n), g.uncheckedLoop(n));
    }
}
