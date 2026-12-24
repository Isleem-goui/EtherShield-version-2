// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

// ============================================================
// Storage.sol — EtherShield Basics
// ============================================================
// Concepts: state variables, mappings, structs, visibility,
//           storage slot layout.
//
// STORAGE SLOT LAYOUT
// -------------------
// Every state variable gets one or more 256-bit (32-byte) slots,
// numbered 0, 1, 2, … in declaration order.
//
// Packing rule: consecutive variables whose combined byte-size
// fits in 32 bytes share one slot (saves gas on reads/writes).
//
// Mappings and dynamic arrays do NOT occupy contiguous slots;
// their values live at:  keccak256(abi.encode(key, baseSlot))
//
// Inspect live slots:
//   cast storage <address> <slotNumber> --rpc-url http://127.0.0.1:8545
// ============================================================

contract Storage {
    // --- State variables (slot assignments noted) ---

    uint256 public storedNumber; // slot 0
    address public owner; // slot 1  (20 bytes)
    bool public locked; // slot 1  (1 byte — packed with owner)
    string public name; // slot 2

    // Mapping base at slot 3; actual values at keccak256(addr ++ 3)
    mapping(address => uint256) public balances;

    // Mapping base at slot 4
    mapping(address => User) public users;

    // --- Struct ---
    struct User {
        uint256 balance; // one full slot inside the struct
        bool isActive; // \  packed together (2 bytes)
        uint8 role; // /
    }

    // --- Events ---
    event NumberUpdated(address indexed by, uint256 oldVal, uint256 newVal);
    event UserRegistered(address indexed user, uint8 role);

    // --- Custom errors (cheaper than string reverts) ---
    error Locked();
    error AlreadyRegistered();
    error NotRegistered();
    error Unauthorized();

    // --- Constructor ---
    constructor(string memory _name) {
        owner = msg.sender;
        name = _name;
        locked = false;
    }

    // --- Modifiers ---
    modifier onlyOwner() {
        if (msg.sender != owner) revert Unauthorized();
        _;
    }

    modifier notLocked() {
        if (locked) revert Locked();
        _;
    }

    // --- Functions ---

    /// @notice Owner sets storedNumber (only when not locked).
    function setNumber(uint256 _new) external onlyOwner notLocked {
        uint256 old = storedNumber;
        storedNumber = _new;
        emit NumberUpdated(msg.sender, old, _new);
    }

    /// @notice Read storedNumber. `view` = no state change, free off-chain.
    function getStoredNumber() external view returns (uint256) {
        return storedNumber;
    }

    /// @notice Register caller as a new user.
    function register(uint8 _role) external {
        if (users[msg.sender].isActive) revert AlreadyRegistered();
        users[msg.sender] = User({balance: 0, isActive: true, role: _role});
        emit UserRegistered(msg.sender, _role);
    }

    /// @notice Owner grants an internal balance credit (no ETH moves).
    /// @dev Only for registered users: register() resets the struct, so an earlier credit would be lost.
    function addBalance(address _user, uint256 _amount) external onlyOwner {
        if (!users[_user].isActive) revert NotRegistered();
        users[_user].balance += _amount;
        balances[_user] += _amount;
    }

    /// @notice Owner toggles the locked flag.
    function setLocked(bool _locked) external onlyOwner {
        locked = _locked;
    }

    /// @dev Internal functions are invisible to external callers (not in ABI).
    function _resetNumber() internal {
        storedNumber = 0;
    }

    /// @notice Returns the raw storage slot for balances[_addr].
    ///         Useful for `cast storage` demos in class.
    function balanceSlotOf(address _addr) external pure returns (bytes32) {
        return keccak256(abi.encode(_addr, uint256(3)));
    }
}
