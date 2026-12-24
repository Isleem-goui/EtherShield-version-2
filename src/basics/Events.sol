// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

// ============================================================
// Events.sol — EtherShield Basics
// ============================================================
// Concepts: events, indexed parameters, emitting them.
//
// WHAT ARE EVENTS?
// ----------------
// Events write data to the transaction RECEIPT (logs), NOT to
// contract storage.  Off-chain apps filter logs via eth_getLogs.
//
//   ✓ Cheap  (375 gas + 375 per topic + 8 per data byte: 1 756 gas for
//             a Transfer, vs 22 100 for a first write to storage)
//   ✗ Contracts cannot read their own past events on-chain
//
// INDEXED PARAMETERS
// ------------------
// Up to 3 params can be `indexed` → stored as "topics" (fast to filter).
// Non-indexed params → ABI-encoded in the log's "data" field.
//
// Topic 0 is always keccak256("EventName(paramTypes)") — the signature hash.
// ============================================================

contract Events {
    // Transfer: two indexed addresses, one non-indexed amount
    event Transfer(
        address indexed from, // topic 1
        address indexed to, // topic 2
        uint256 amount // data
    );

    // ValueChanged: one indexed id, two non-indexed values
    event ValueChanged(uint256 indexed id, uint256 oldValue, uint256 newValue);

    // Anonymous: no topic 0 (no signature hash) — slightly cheaper
    event Ping(uint256 timestamp) anonymous;

    // --- State ---
    mapping(address => uint256) public balanceOf;
    mapping(uint256 => uint256) public values;
    uint256 public nextId;

    // --- Functions ---

    /// @notice Mint tokens to `_to`. Emits Transfer(address(0), to, amount).
    function mint(address _to, uint256 _amount) external {
        balanceOf[_to] += _amount;
        emit Transfer(address(0), _to, _amount);
    }

    /// @notice Transfer tokens between accounts.
    function transfer(address _to, uint256 _amount) external {
        require(balanceOf[msg.sender] >= _amount, "Insufficient balance");
        balanceOf[msg.sender] -= _amount;
        balanceOf[_to] += _amount;
        emit Transfer(msg.sender, _to, _amount);
    }

    /// @notice Update a value slot by id.
    function setValue(uint256 _id, uint256 _newValue) external {
        uint256 old = values[_id];
        values[_id] = _newValue;
        emit ValueChanged(_id, old, _newValue);
    }

    /// @notice Create a new value slot; returns its auto-incremented id.
    function createValue(uint256 _initial) external returns (uint256 id) {
        id = nextId++;
        values[id] = _initial;
        emit ValueChanged(id, 0, _initial);
    }

    /// @notice Emit an anonymous Ping — demonstrates anonymous events.
    function ping() external {
        emit Ping(block.timestamp);
    }
}
