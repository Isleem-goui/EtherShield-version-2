// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test} from "forge-std/Test.sol";
import {ECDSA} from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import {SecureSignatureReplay} from "../src/SecureSignatureReplay.sol";
import {DosAttacker} from "../src/DosAttacker.sol";

/// APRÈS correction : nonce, expiration et séparation de domaine (EIP-712).
contract SecureSignatureReplayTest is Test {
    uint256 private immutable SIGNER_KEY = vm.createWallet("lab-signer").privateKey;

    SecureSignatureReplay public target;
    address public signer = vm.addr(SIGNER_KEY);
    address payable public recipient = payable(makeAddr("recipient"));
    uint256 public deadline;

    function setUp() public {
        target = new SecureSignatureReplay(signer);
        vm.deal(address(this), 10 ether);
        (bool funded,) = address(target).call{value: 10 ether}("");
        assertTrue(funded);
        deadline = block.timestamp + 1 hours;
    }

    /// Le condensat EIP-712 est recalculé ici à la main : le test ne dépend pas du code testé.
    function _sign(uint256 privateKey, address to, uint256 amount, uint256 nonce)
        private
        view
        returns (uint8 v, bytes32 r, bytes32 s)
    {
        bytes32 domain = keccak256(
            abi.encode(
                keccak256("EIP712Domain(uint256 chainId,address verifyingContract)"), block.chainid, address(target)
            )
        );
        bytes32 structHash = keccak256(
            abi.encode(
                keccak256("Withdraw(address recipient,uint256 amount,uint256 nonce,uint256 deadline)"),
                to,
                amount,
                nonce,
                deadline
            )
        );
        return vm.sign(privateKey, keccak256(abi.encodePacked("\x19\x01", domain, structHash)));
    }

    function _assertNothingMoved() private view {
        assertEq(recipient.balance, 0);
        assertEq(address(target).balance, 10 ether);
        assertEq(target.nonces(signer), 0);
    }

    function testSignatureReplayBlocked() public {
        (uint8 v, bytes32 r, bytes32 s) = _sign(SIGNER_KEY, recipient, 1 ether, 0);

        target.withdrawWithSignature(recipient, 1 ether, deadline, v, r, s);
        assertEq(recipient.balance, 1 ether);
        assertEq(target.nonces(signer), 1);

        vm.expectRevert(bytes("Invalid signature"));
        target.withdrawWithSignature(recipient, 1 ether, deadline, v, r, s);
        assertEq(recipient.balance, 1 ether);
    }

    /// Une nouvelle signature, avec le nonce suivant, fonctionne une fois et une seule.
    function testNextNonceIsAccepted() public {
        (uint8 v, bytes32 r, bytes32 s) = _sign(SIGNER_KEY, recipient, 1 ether, 0);
        target.withdrawWithSignature(recipient, 1 ether, deadline, v, r, s);

        (v, r, s) = _sign(SIGNER_KEY, recipient, 1 ether, 1);
        target.withdrawWithSignature(recipient, 1 ether, deadline, v, r, s);
        assertEq(recipient.balance, 2 ether);
        assertEq(target.nonces(signer), 2);

        vm.expectRevert(bytes("Invalid signature"));
        target.withdrawWithSignature(recipient, 1 ether, deadline, v, r, s);
    }

    function testExpiredSignatureRejected() public {
        (uint8 v, bytes32 r, bytes32 s) = _sign(SIGNER_KEY, recipient, 1 ether, 0);

        vm.warp(deadline + 1);
        vm.expectRevert(bytes("Signature expired"));
        target.withdrawWithSignature(recipient, 1 ether, deadline, v, r, s);
        _assertNothingMoved();
    }

    /// Cas limite : à la seconde exacte de l'échéance, la signature est encore valable.
    function testSignatureValidAtExactDeadline() public {
        (uint8 v, bytes32 r, bytes32 s) = _sign(SIGNER_KEY, recipient, 1 ether, 0);

        vm.warp(deadline);
        target.withdrawWithSignature(recipient, 1 ether, deadline, v, r, s);

        assertEq(recipient.balance, 1 ether);
    }

    function testZeroSignerRejected() public {
        vm.expectRevert(bytes("Invalid signer"));
        new SecureSignatureReplay(address(0));
    }

    function testZeroRecipientRejected() public {
        (uint8 v, bytes32 r, bytes32 s) = _sign(SIGNER_KEY, address(0), 1 ether, 0);

        vm.expectRevert(bytes("Invalid recipient"));
        target.withdrawWithSignature(payable(address(0)), 1 ether, deadline, v, r, s);
        _assertNothingMoved();
    }

    function testModifiedAmountRejected() public {
        (uint8 v, bytes32 r, bytes32 s) = _sign(SIGNER_KEY, recipient, 1 ether, 0);

        vm.expectRevert(bytes("Invalid signature"));
        target.withdrawWithSignature(recipient, 2 ether, deadline, v, r, s);
        _assertNothingMoved();
    }

    function testModifiedRecipientRejected() public {
        address payable thief = payable(makeAddr("thief"));
        (uint8 v, bytes32 r, bytes32 s) = _sign(SIGNER_KEY, recipient, 1 ether, 0);

        vm.expectRevert(bytes("Invalid signature"));
        target.withdrawWithSignature(thief, 1 ether, deadline, v, r, s);
        assertEq(thief.balance, 0);
        _assertNothingMoved();
    }

    function testModifiedDeadlineRejected() public {
        (uint8 v, bytes32 r, bytes32 s) = _sign(SIGNER_KEY, recipient, 1 ether, 0);

        vm.expectRevert(bytes("Invalid signature"));
        target.withdrawWithSignature(recipient, 1 ether, deadline + 30 days, v, r, s);
        _assertNothingMoved();
    }

    function testUnauthorizedSignerRejected() public {
        uint256 unauthorizedKey = vm.createWallet("lab-unauthorized").privateKey;
        (uint8 v, bytes32 r, bytes32 s) = _sign(unauthorizedKey, recipient, 1 ether, 0);

        vm.expectRevert(bytes("Invalid signature"));
        target.withdrawWithSignature(recipient, 1 ether, deadline, v, r, s);
        _assertNothingMoved();
    }

    function testCrossContractReplayRejected() public {
        SecureSignatureReplay otherTarget = new SecureSignatureReplay(signer);
        vm.deal(address(otherTarget), 10 ether);
        (uint8 v, bytes32 r, bytes32 s) = _sign(SIGNER_KEY, recipient, 1 ether, 0);

        vm.expectRevert(bytes("Invalid signature"));
        otherTarget.withdrawWithSignature(recipient, 1 ether, deadline, v, r, s);
        assertEq(address(otherTarget).balance, 10 ether);
    }

    function testCrossChainReplayRejected() public {
        (uint8 v, bytes32 r, bytes32 s) = _sign(SIGNER_KEY, recipient, 1 ether, 0);

        vm.chainId(999);
        vm.expectRevert(bytes("Invalid signature"));
        target.withdrawWithSignature(recipient, 1 ether, deadline, v, r, s);
        _assertNothingMoved();
    }

    /// Malléabilité : (r, n - s) est une 2e signature du même message, qu'OpenZeppelin rejette.
    function testMalleableSignatureRejected() public {
        (uint8 v, bytes32 r, bytes32 s) = _sign(SIGNER_KEY, recipient, 1 ether, 0);
        bytes32 flippedS = bytes32(SECP256K1_ORDER - uint256(s));
        uint8 flippedV = v == 27 ? 28 : 27;

        vm.expectRevert(abi.encodeWithSelector(ECDSA.ECDSAInvalidSignatureS.selector, flippedS));
        target.withdrawWithSignature(recipient, 1 ether, deadline, flippedV, r, flippedS);
        _assertNothingMoved();
    }

    /// Cas limite : le contrat peut payer exactement tout ce qu'il possède.
    function testEntireBalanceCanBeWithdrawn() public {
        (uint8 v, bytes32 r, bytes32 s) = _sign(SIGNER_KEY, recipient, 10 ether, 0);

        target.withdrawWithSignature(recipient, 10 ether, deadline, v, r, s);
        assertEq(recipient.balance, 10 ether);
    }

    function testInsufficientBalanceRejected() public {
        (uint8 v, bytes32 r, bytes32 s) = _sign(SIGNER_KEY, recipient, 11 ether, 0);

        vm.expectRevert(bytes("Insufficient balance"));
        target.withdrawWithSignature(recipient, 11 ether, deadline, v, r, s);
        _assertNothingMoved();
    }

    /// Un paiement refusé ne consomme pas la signature : le nonce ne bouge pas.
    function testRefusedPaymentKeepsNonce() public {
        address payable refuser = payable(address(new DosAttacker()));
        (uint8 v, bytes32 r, bytes32 s) = _sign(SIGNER_KEY, refuser, 1 ether, 0);

        vm.expectRevert(bytes("Transfer failed"));
        target.withdrawWithSignature(refuser, 1 ether, deadline, v, r, s);
        _assertNothingMoved();
    }

    function testWithdrawalEmitsNonce() public {
        (uint8 v, bytes32 r, bytes32 s) = _sign(SIGNER_KEY, recipient, 1 ether, 0);

        vm.expectEmit(address(target));
        emit SecureSignatureReplay.WithdrawalExecuted(recipient, 1 ether, 0);
        target.withdrawWithSignature(recipient, 1 ether, deadline, v, r, s);
    }

    /// Une signature n'autorise que le montant exact qui a été signé.
    function testFuzz_OnlySignedAmountIsAccepted(uint256 signedAmount, uint256 requestedAmount) public {
        signedAmount = bound(signedAmount, 0, 10 ether);
        requestedAmount = bound(requestedAmount, 0, 10 ether);
        vm.assume(signedAmount != requestedAmount);
        (uint8 v, bytes32 r, bytes32 s) = _sign(SIGNER_KEY, recipient, signedAmount, 0);

        vm.expectRevert(bytes("Invalid signature"));
        target.withdrawWithSignature(recipient, requestedAmount, deadline, v, r, s);

        target.withdrawWithSignature(recipient, signedAmount, deadline, v, r, s);
        assertEq(recipient.balance, signedAmount);
    }
}
