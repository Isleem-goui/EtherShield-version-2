// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {ECDSA} from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import {MessageHashUtils} from "@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol";

// ============================================================
// Signatures.sol — EtherShield Basics
// ============================================================
// Concepts: ECDSA with raw ecrecover, OZ ECDSA library,
//           signature malleability, replay protection.
//
// SIGN → VERIFY FLOW
// -------------------
// Off-chain:
//   1. hash    = keccak256(message)
//   2. ethHash = keccak256("\x19Ethereum Signed Message:\n32" ++ hash)
//                (prefix prevents reuse as a raw transaction)
//   3. (v,r,s) = eth_sign(privateKey, hash)
//
// On-chain:
//   4. recovered = ecrecover(ethHash, v, r, s)
//   5. recovered == expectedSigner → valid!
//
// MALLEABILITY
// ------------
// Raw ecrecover accepts both s and (order-s) as valid.
// OZ ECDSA.recover() rejects high-s values automatically.
//
// REPLAY PROTECTION
// -----------------
// Record used hashes; revert if the same hash appears again.
// The signed hash also contains the contract address and the chain id,
// so a signature made for one contract or chain is useless on another.
//
// WHO SIGNED?
// -----------
// A valid signature only proves that SOMEBODY signed. The contract
// itself must know which signer is authorized: never let the caller
// choose the expected signer.
// ============================================================

contract Signatures {
    using ECDSA for bytes32;
    using MessageHashUtils for bytes32;

    // --- State ---
    address public immutable authorizedSigner;
    mapping(bytes32 => bool) public usedHashes;

    // --- Events / Errors ---
    event ActionExecuted(address indexed signer, bytes32 indexed msgHash);

    error InvalidSigner();
    error InvalidSignature();
    error AlreadyUsed();

    constructor(address _authorizedSigner) {
        // ecrecover returns address(0) on failure: it must never be authorized.
        if (_authorizedSigner == address(0)) revert InvalidSigner();
        authorizedSigner = _authorizedSigner;
    }

    // --------------------------------------------------------
    // LESSON 1: Raw ecrecover (manual, educational)
    // --------------------------------------------------------

    /// @notice Verifies a signature using raw ecrecover.
    /// @dev Does NOT reject malleable signatures — use verifyOZ() in production.
    /// @param _messageHash  keccak256 of the raw message (NOT prefixed).
    /// @param _sig          65-byte packed signature (r ++ s ++ v).
    function verifyRaw(bytes32 _messageHash, bytes calldata _sig) external pure returns (address signer) {
        // Apply the Ethereum prefix
        bytes32 ethHash = keccak256(abi.encodePacked("\x19Ethereum Signed Message:\n32", _messageHash));

        // Split 65-byte sig: [0..31]=r  [32..63]=s  [64]=v
        bytes32 r;
        bytes32 s;
        uint8 v;
        assembly {
            r := calldataload(_sig.offset)
            s := calldataload(add(_sig.offset, 32))
            v := byte(0, calldataload(add(_sig.offset, 64)))
        }

        signer = ecrecover(ethHash, v, r, s);
        require(signer != address(0), "ecrecover: zero address");
    }

    // --------------------------------------------------------
    // LESSON 2: OpenZeppelin ECDSA (production-safe)
    // --------------------------------------------------------

    /// @notice Verifies using OZ ECDSA — rejects malleable signatures.
    function verifyOZ(bytes32 _messageHash, bytes calldata _sig) external pure returns (address signer) {
        bytes32 ethHash = _messageHash.toEthSignedMessageHash();
        signer = ethHash.recover(_sig); // reverts on bad sig
    }

    // --------------------------------------------------------
    // LESSON 3: Signature-gated action with replay protection
    // --------------------------------------------------------

    /// @notice Execute an action only when `authorizedSigner` signed it and
    ///         this exact (action, nonce) has never been used before.
    function executeWithSignature(string calldata _action, uint256 _nonce, bytes calldata _sig) external {
        bytes32 rawHash = buildHash(_action, _nonce);

        if (usedHashes[rawHash]) revert AlreadyUsed();

        bytes32 ethHash = rawHash.toEthSignedMessageHash();
        address signer = ethHash.recover(_sig);
        if (signer != authorizedSigner) revert InvalidSignature();

        usedHashes[rawHash] = true; // EFFECT before external work (CEI)

        emit ActionExecuted(signer, rawHash);
    }

    /// @notice Returns the hash a signer must sign for executeWithSignature.
    ///         Use in tests: `vm.sign(key, sig.buildHash(action, nonce))`
    function buildHash(string calldata _action, uint256 _nonce) public view returns (bytes32) {
        return keccak256(abi.encode(_action, _nonce, address(this), block.chainid));
    }
}
