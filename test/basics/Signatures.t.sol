// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test} from "forge-std/Test.sol";
import {Signatures} from "../../src/basics/Signatures.sol";
import {ECDSA} from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import {MessageHashUtils} from "@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol";

// ============================================================
// Signatures.t.sol — Tests for Signatures.sol
// ============================================================
// KEY CHEATCODE: vm.sign
// -----------------------
// (uint8 v, bytes32 r, bytes32 s) = vm.sign(privateKey, digest)
//
// `digest` must already be the PREFIXED Ethereum hash.
// `vm.addr(privateKey)` returns the matching address.
//
// Pack into 65 bytes:  abi.encodePacked(r, s, v)
// ============================================================

contract SignaturesTest is Test {
    using MessageHashUtils for bytes32;

    Signatures public sig;

    uint256 private immutable SIGNER_KEY = vm.createWallet("lab-signer").privateKey;
    uint256 private immutable ATTACKER_KEY = vm.createWallet("lab-attacker").privateKey;
    address signerAddr;

    function setUp() public {
        signerAddr = vm.addr(SIGNER_KEY);
        sig = new Signatures(signerAddr);
    }

    // --------------------------------------------------------
    // Helper: sign a raw message hash, return 65-byte sig
    // --------------------------------------------------------
    function _sign(uint256 privKey, bytes32 msgHash) internal pure returns (bytes memory) {
        bytes32 ethHash = msgHash.toEthSignedMessageHash();
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(privKey, ethHash);
        return abi.encodePacked(r, s, v);
    }

    // Computed by hand so the test does not rely on the code it checks.
    function _expectedHash(address target, uint256 chainId) internal pure returns (bytes32) {
        return keccak256(abi.encode("approve", uint256(1), target, chainId));
    }

    // --- verifyRaw recovers correct signer ---
    function test_VerifyRaw_RecoversSigner() public view {
        bytes32 msgHash = keccak256("hello ethershield");
        bytes memory packed = _sign(SIGNER_KEY, msgHash);
        assertEq(sig.verifyRaw(msgHash, packed), signerAddr);
    }

    // --- verifyOZ recovers correct signer ---
    function test_VerifyOZ_RecoversSigner() public view {
        bytes32 msgHash = keccak256("hello OZ");
        bytes memory packed = _sign(SIGNER_KEY, msgHash);
        assertEq(sig.verifyOZ(msgHash, packed), signerAddr);
    }

    // --- both methods agree ---
    function test_RawAndOZ_AgreeOnSigner() public view {
        bytes32 msgHash = keccak256("consistency");
        bytes memory packed = _sign(SIGNER_KEY, msgHash);
        assertEq(sig.verifyRaw(msgHash, packed), sig.verifyOZ(msgHash, packed));
    }

    // --- a signature on another message does not revert: it gives another address ---
    // This is why the recovered address must always be compared with the expected one.
    function test_VerifyOZ_WrongMessage_ReturnsAnotherAddress() public view {
        bytes memory packed = _sign(SIGNER_KEY, keccak256("different message"));

        assertTrue(sig.verifyOZ(keccak256("real message"), packed) != signerAddr);
    }

    // --- malleability: (r, n - s) is a second valid signature, only OZ rejects it ---
    function test_Malleability_RawAcceptsHighS_OZRejectsIt() public {
        bytes32 msgHash = keccak256("malleable");
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(SIGNER_KEY, msgHash.toEthSignedMessageHash());
        bytes32 highS = bytes32(SECP256K1_ORDER - uint256(s));
        bytes memory flipped = abi.encodePacked(r, highS, v == 27 ? uint8(28) : uint8(27));

        assertEq(sig.verifyRaw(msgHash, flipped), signerAddr);

        vm.expectRevert(abi.encodeWithSelector(ECDSA.ECDSAInvalidSignatureS.selector, highS));
        sig.verifyOZ(msgHash, flipped);
    }

    // --- constructor revert: ecrecover returns address(0) on failure, never trust it ---
    function test_Constructor_Revert_ZeroSigner() public {
        vm.expectRevert(Signatures.InvalidSigner.selector);
        new Signatures(address(0));
    }

    // --- executeWithSignature: valid ---
    function test_Execute_ValidSig() public {
        bytes32 rawHash = _expectedHash(address(sig), block.chainid);
        sig.executeWithSignature("approve", 1, _sign(SIGNER_KEY, rawHash));

        assertTrue(sig.usedHashes(rawHash));
    }

    // --- executeWithSignature revert: anyone can sign, only the authorized signer counts ---
    function test_Execute_Revert_SelfSignedByAttacker() public {
        bytes memory packed = _sign(ATTACKER_KEY, _expectedHash(address(sig), block.chainid));

        vm.expectRevert(Signatures.InvalidSignature.selector);
        sig.executeWithSignature("approve", 1, packed);
    }

    // --- executeWithSignature revert: replay ---
    function test_Execute_Revert_Replay() public {
        bytes memory packed = _sign(SIGNER_KEY, _expectedHash(address(sig), block.chainid));
        sig.executeWithSignature("approve", 1, packed); // first OK

        vm.expectRevert(Signatures.AlreadyUsed.selector);
        sig.executeWithSignature("approve", 1, packed); // replay blocked
    }

    // --- executeWithSignature revert: signature made for another contract ---
    function test_Execute_Revert_OtherContract() public {
        bytes memory packed = _sign(SIGNER_KEY, _expectedHash(address(0xBEEF), block.chainid));

        vm.expectRevert(Signatures.InvalidSignature.selector);
        sig.executeWithSignature("approve", 1, packed);
    }

    // --- executeWithSignature revert: same contract, same signature, another chain ---
    function test_Execute_Revert_OtherChain() public {
        bytes memory packed = _sign(SIGNER_KEY, _expectedHash(address(sig), block.chainid));

        vm.chainId(999);
        vm.expectRevert(Signatures.InvalidSignature.selector);
        sig.executeWithSignature("approve", 1, packed);
    }

    // --- buildHash gives the hash the contract really checks ---
    function test_BuildHash_MatchesFormula() public view {
        assertEq(sig.buildHash("approve", 1), _expectedHash(address(sig), block.chainid));
    }

    // --- Fuzz: different nonces produce different hashes ---
    function testFuzz_UniqueHashPerNonce(uint256 n1, uint256 n2) public view {
        vm.assume(n1 != n2);
        assertTrue(sig.buildHash("action", n1) != sig.buildHash("action", n2));
    }

    // --- Fuzz: any valid private key produces a recoverable signature ---
    function testFuzz_SignAndRecover(uint256 privKey) public view {
        // secp256k1 valid range: [1, n-1]
        privKey = bound(privKey, 1, SECP256K1_ORDER - 1);
        address expected = vm.addr(privKey);
        bytes32 msgHash = keccak256("fuzz");
        bytes memory packed = _sign(privKey, msgHash);
        assertEq(sig.verifyOZ(msgHash, packed), expected);
    }
}
