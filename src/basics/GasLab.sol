// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

// ============================================================
// GasLab.sol — EtherShield Basics
// ============================================================
// Concepts: gas cost comparisons — storage vs memory, loop
//           caching, calldata vs memory, struct packing,
//           unchecked arithmetic.
//
// OPCODE COSTS (approximate)
// --------------------------
//   SLOAD  (storage read)   100 gas warm / 2100 cold
//   SSTORE (storage write)  5 000 (cold update) / 22 100 (cold, 0 → non-zero)
//   MLOAD  (memory read)    3 gas
//   MSTORE (memory write)   3 gas
//   ADD / MUL               3–5 gas
//
// Run `forge test --gas-report` to see exact numbers.
// ============================================================

contract GasLab {
    uint256 public counter;

    // --------------------------------------------------------
    // LESSON 1: Storage reads in a loop
    // --------------------------------------------------------

    /// @notice EXPENSIVE: reads `counter` from storage every iteration
    ///         → N SLOADs for N iterations.
    function incrementLoop_EXPENSIVE(uint256 n) external {
        for (uint256 i = 0; i < n; i++) {
            counter++; // SLOAD + ADD + SSTORE each time
        }
    }

    /// @notice CHEAP: caches `counter` in a local variable, loops on it,
    ///         writes back once → 1 SLOAD + N additions + 1 SSTORE.
    function incrementLoop_CHEAP(uint256 n) external {
        uint256 _c = counter; // ONE SLOAD
        for (uint256 i = 0; i < n; i++) {
            _c++; // stack arithmetic only, no storage
        }
        counter = _c; // ONE SSTORE
    }

    // --------------------------------------------------------
    // LESSON 2: calldata vs memory parameters
    // --------------------------------------------------------

    /// @notice EXPENSIVE: `memory` copies the input array before use.
    function sumArray_MEMORY(uint256[] memory arr) external pure returns (uint256 total) {
        for (uint256 i = 0; i < arr.length; i++) {
            total += arr[i];
        }
    }

    /// @notice CHEAP: `calldata` reads directly from raw calldata — no copy.
    function sumArray_CALLDATA(uint256[] calldata arr) external pure returns (uint256 total) {
        for (uint256 i = 0; i < arr.length; i++) {
            total += arr[i];
        }
    }

    // --------------------------------------------------------
    // LESSON 3: Struct packing
    // --------------------------------------------------------

    /// @dev THREE slots (3 × SSTORE to write, 3 × SLOAD to read all fields)
    struct Unpacked {
        uint256 a; // slot 0
        uint256 b; // slot 1
        uint256 c; // slot 2
    }

    /// @dev ONE slot (a+b+c = 8+8+8 = 24 bytes < 32; share one slot)
    struct Packed {
        uint64 a;
        uint64 b;
        uint64 c;
    }

    Unpacked public unpacked;
    Packed public packed;

    function writeUnpacked(uint256 a, uint256 b, uint256 c) external {
        unpacked = Unpacked(a, b, c); // 3 SSTOREs
    }

    function writePacked(uint64 a, uint64 b, uint64 c) external {
        packed = Packed(a, b, c); // 1 SSTORE
    }

    // --------------------------------------------------------
    // LESSON 4: unchecked arithmetic
    //
    // Since Solidity 0.8.22 the compiler already removes the overflow
    // check on a simple loop counter (`i++`). What still costs gas is
    // the check on the other operations, here `sum += i`.
    // --------------------------------------------------------

    /// @notice Default Solidity ≥0.8: every `sum += i` checks for overflow.
    function checkedLoop(uint256 n) external pure returns (uint256 sum) {
        for (uint256 i = 0; i < n; i++) {
            sum += i;
        }
    }

    /// @notice `unchecked` skips the check.
    /// @dev Safe here: the sum stays below n², and gas limits keep n tiny. Never use it on user amounts.
    function uncheckedLoop(uint256 n) external pure returns (uint256 sum) {
        for (uint256 i = 0; i < n; i++) {
            unchecked {
                sum += i;
            }
        }
    }
}
