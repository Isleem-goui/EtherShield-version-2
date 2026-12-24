// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

// ============================================================
// Payable.sol — EtherShield Basics
// ============================================================
// Concepts: payable functions, receive/fallback, msg.sender,
//           msg.value, balance tracking, CEI pattern.
//
// HOW ETH ENTERS A CONTRACT
// --------------------------
// 1. payable function  — ETH sent with a matching call
// 2. receive()         — ETH sent with EMPTY calldata
// 3. fallback()        — calldata doesn't match any selector
//                        (must be payable to also accept ETH)
//
// CHECKS-EFFECTS-INTERACTIONS (CEI)
// -----------------------------------
// Always update state BEFORE making external calls.
// This prevents reentrancy: an attacker's re-entrant call sees
// the already-updated state and cannot exploit it.
// ============================================================

contract Payable {
    address public immutable owner; // set once in the constructor, stored in the bytecode
    mapping(address => uint256) public deposits;

    // --- Events ---
    event Deposited(address indexed depositor, uint256 amount);
    event Withdrawn(address indexed recipient, uint256 amount);
    event Received(address indexed caller, uint256 value);
    event FallbackCalled(address indexed caller, uint256 value, bytes data);

    // --- Errors ---
    error ZeroValue();
    error InsufficientDeposit(uint256 requested, uint256 available);
    error TransferFailed();
    error Unauthorized();

    // payable constructor — allows seeding with ETH on deploy
    constructor() payable {
        owner = msg.sender;
    }

    // --------------------------------------------------------
    // payable function: users deposit ETH
    // --------------------------------------------------------
    function deposit() external payable {
        if (msg.value == 0) revert ZeroValue();
        deposits[msg.sender] += msg.value; // record
        emit Deposited(msg.sender, msg.value);
    }

    // --------------------------------------------------------
    // withdraw: CEI pattern — state updated BEFORE transfer
    // --------------------------------------------------------
    function withdraw(uint256 _amount) external {
        uint256 available = deposits[msg.sender];
        if (_amount > available) {
            revert InsufficientDeposit(_amount, available);
        }

        // EFFECT first (prevents reentrancy)
        deposits[msg.sender] -= _amount;
        emit Withdrawn(msg.sender, _amount);

        // INTERACT last
        (bool ok,) = payable(msg.sender).call{value: _amount}("");
        if (!ok) revert TransferFailed();
    }

    /// @notice Owner drains all ETH (for lab cleanup).
    /// @dev Centralization risk on purpose: users must trust the owner. Never do this in production.
    function sweepAll() external {
        if (msg.sender != owner) revert Unauthorized();
        uint256 bal = address(this).balance;
        emit Withdrawn(owner, bal);

        (bool ok,) = payable(owner).call{value: bal}("");
        if (!ok) revert TransferFailed();
    }

    // --------------------------------------------------------
    // receive() — triggered by plain ETH sends (empty calldata)
    // --------------------------------------------------------
    receive() external payable {
        deposits[msg.sender] += msg.value;
        emit Received(msg.sender, msg.value);
    }

    // --------------------------------------------------------
    // fallback() — unknown selector or ETH + non-matching data
    // The ETH is kept but NOT credited to the sender's deposit.
    // --------------------------------------------------------
    fallback() external payable {
        emit FallbackCalled(msg.sender, msg.value, msg.data);
    }

    // --- View helpers ---
    function contractBalance() external view returns (uint256) {
        return address(this).balance;
    }

    function depositOf(address _user) external view returns (uint256) {
        return deposits[_user];
    }
}
