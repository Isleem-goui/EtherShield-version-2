// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test} from "forge-std/Test.sol";
import {SecureAuction} from "../src/SecureAuction.sol";
import {DosAttacker} from "../src/DosAttacker.sol";

/// Perdant malveillant : il tente de retirer deux fois son remboursement.
contract ReentrantBidder {
    SecureAuction private immutable auction;
    bool public reentryBlocked;

    constructor(SecureAuction _auction) {
        auction = _auction;
    }

    function commit(bytes32 commitment) external {
        auction.commitBid(commitment);
    }

    function reveal(uint256 amount, bytes32 secret) external payable {
        auction.revealBid{value: msg.value}(amount, secret);
    }

    function withdraw() external {
        auction.withdrawRefund();
    }

    receive() external payable {
        try auction.withdrawRefund() {}
        catch {
            reentryBlocked = true;
        }
    }
}

/// APRÈS correction : offres scellées (Commit-Reveal), payées et liées à leur auteur.
contract SecureAuctionTest is Test {
    bytes32 private constant VICTIM_SECRET = keccak256("victim secret");
    bytes32 private constant ATTACKER_SECRET = keccak256("attacker secret");

    /// Date réaliste (janvier 2027). Par défaut l'horloge de Forge vaut 1 seconde, ce qui cache des erreurs de calcul.
    uint256 private constant START = 1_800_000_000;

    SecureAuction public auction;
    address public seller = makeAddr("seller");
    address public victim = makeAddr("victim");
    address public attacker = makeAddr("attacker");

    function setUp() public {
        vm.warp(START);
        vm.prank(seller);
        auction = new SecureAuction(1 days, 2 days);

        vm.deal(victim, 10 ether);
        vm.deal(attacker, 10 ether);
    }

    /// L'engagement est recalculé ici à la main : le test ne dépend pas du code testé.
    function _commitment(address bidder, uint256 amount, bytes32 secret) private view returns (bytes32) {
        return keccak256(abi.encode(block.chainid, address(auction), bidder, amount, secret));
    }

    function _commit(address bidder, uint256 amount, bytes32 secret) private {
        bytes32 commitment = _commitment(bidder, amount, secret);
        vm.prank(bidder);
        auction.commitBid(commitment);
    }

    function _reveal(address bidder, uint256 amount, bytes32 secret) private {
        vm.prank(bidder);
        auction.revealBid{value: amount}(amount, secret);
    }

    // ---------------------------------------------------------------
    // Front-running
    // ---------------------------------------------------------------

    /// Pendant l'engagement, aucun montant n'est visible : l'attaquant ne peut pas s'aligner.
    function testCommitRevealProtection() public {
        _commit(victim, 2 ether, VICTIM_SECRET);
        assertEq(auction.highestBid(), 0);
        assertEq(address(auction).balance, 0);

        vm.warp(auction.commitDeadline());
        _reveal(victim, 2 ether, VICTIM_SECRET);

        assertEq(auction.highestBidder(), victim);
        assertEq(auction.highestBid(), 2 ether);
    }

    /// Attaque qui réussissait sur la première version du correctif :
    /// recopier l'engagement public de la victime, puis révéler avant elle.
    function testCopiedCommitmentRejected() public {
        _commit(victim, 2 ether, VICTIM_SECRET);
        (bytes32 copied,,) = auction.commitments(victim);
        vm.prank(attacker);
        auction.commitBid(copied);

        vm.warp(auction.commitDeadline());
        vm.prank(attacker);
        vm.expectRevert(bytes("Invalid commitment"));
        auction.revealBid{value: 2 ether}(2 ether, VICTIM_SECRET);

        _reveal(victim, 2 ether, VICTIM_SECRET);
        assertEq(auction.highestBidder(), victim);
    }

    /// Deuxième attaque sur la première version : gagner sans avoir un seul ETH.
    function testRevealWithoutPaymentRejected() public {
        _commit(attacker, 1000 ether, ATTACKER_SECRET);

        vm.warp(auction.commitDeadline());
        vm.prank(attacker);
        vm.expectRevert(bytes("Wrong payment"));
        auction.revealBid(1000 ether, ATTACKER_SECRET);

        assertEq(auction.highestBidder(), address(0));
    }

    /// Un paiement trop élevé est refusé aussi : le surplus resterait bloqué dans le contrat.
    function testOverpaymentRejected() public {
        _commit(victim, 2 ether, VICTIM_SECRET);

        vm.warp(auction.commitDeadline());
        vm.prank(victim);
        vm.expectRevert(bytes("Wrong payment"));
        auction.revealBid{value: 3 ether}(2 ether, VICTIM_SECRET);
    }

    /// Un engagement calculé pour une autre enchère ou une autre blockchain ne vaut rien ici.
    function testCommitmentIsBoundToAuctionAndChain() public {
        bytes32 otherAuction = keccak256(abi.encode(block.chainid, address(0xBEEF), victim, 2 ether, VICTIM_SECRET));
        bytes32 otherChain = keccak256(abi.encode(uint256(1), address(auction), attacker, 2 ether, ATTACKER_SECRET));
        vm.prank(victim);
        auction.commitBid(otherAuction);
        vm.prank(attacker);
        auction.commitBid(otherChain);

        vm.warp(auction.commitDeadline());
        vm.prank(victim);
        vm.expectRevert(bytes("Invalid commitment"));
        auction.revealBid{value: 2 ether}(2 ether, VICTIM_SECRET);
        vm.prank(attacker);
        vm.expectRevert(bytes("Invalid commitment"));
        auction.revealBid{value: 2 ether}(2 ether, ATTACKER_SECRET);
    }

    function testComputeCommitmentMatchesFormula() public view {
        assertEq(auction.computeCommitment(victim, 2 ether, VICTIM_SECRET), _commitment(victim, 2 ether, VICTIM_SECRET));
    }

    // ---------------------------------------------------------------
    // Respect des phases et des règles
    // ---------------------------------------------------------------

    /// Les deux durées sont différentes : une inversion serait visible.
    function testDeadlinesFollowTheDurations() public view {
        assertEq(auction.commitDeadline(), START + 1 days);
        assertEq(auction.revealDeadline(), START + 3 days);
    }

    /// Refusé à la seconde près, et toujours refusé un mois plus tard.
    function testLateCommitRejected() public {
        vm.warp(auction.commitDeadline());
        vm.prank(attacker);
        vm.expectRevert(bytes("Commit phase ended"));
        auction.commitBid(bytes32(uint256(1)));

        vm.warp(auction.commitDeadline() + 30 days);
        vm.prank(attacker);
        vm.expectRevert(bytes("Commit phase ended"));
        auction.commitBid(bytes32(uint256(1)));
    }

    function testSecondCommitRejected() public {
        _commit(attacker, 1 ether, ATTACKER_SECRET);

        vm.prank(attacker);
        vm.expectRevert(bytes("Already committed"));
        auction.commitBid(bytes32(uint256(1)));
    }

    function testEarlyRevealRejected() public {
        _commit(victim, 2 ether, VICTIM_SECRET);

        vm.warp(auction.commitDeadline() - 1);
        vm.prank(victim);
        vm.expectRevert(bytes("Commit phase active"));
        auction.revealBid{value: 2 ether}(2 ether, VICTIM_SECRET);
    }

    function testRevealAcceptedUntilLastSecond() public {
        _commit(victim, 2 ether, VICTIM_SECRET);

        vm.warp(auction.revealDeadline() - 1);
        _reveal(victim, 2 ether, VICTIM_SECRET);
        assertEq(auction.highestBidder(), victim);
    }

    function testLateRevealRejected() public {
        _commit(victim, 2 ether, VICTIM_SECRET);

        vm.warp(auction.revealDeadline());
        vm.prank(victim);
        vm.expectRevert(bytes("Reveal phase ended"));
        auction.revealBid{value: 2 ether}(2 ether, VICTIM_SECRET);

        vm.warp(auction.revealDeadline() + 30 days);
        vm.prank(victim);
        vm.expectRevert(bytes("Reveal phase ended"));
        auction.revealBid{value: 2 ether}(2 ether, VICTIM_SECRET);
    }

    function testWrongSecretRejected() public {
        _commit(victim, 2 ether, VICTIM_SECRET);

        vm.warp(auction.commitDeadline());
        vm.prank(victim);
        vm.expectRevert(bytes("Invalid commitment"));
        auction.revealBid{value: 2 ether}(2 ether, ATTACKER_SECRET);
    }

    function testLowerBidCannotWin() public {
        _commit(victim, 2 ether, VICTIM_SECRET);
        _commit(attacker, 1 ether, ATTACKER_SECRET);

        vm.warp(auction.commitDeadline());
        _reveal(victim, 2 ether, VICTIM_SECRET);
        vm.prank(attacker);
        vm.expectRevert(bytes("Bid too low"));
        auction.revealBid{value: 1 ether}(1 ether, ATTACKER_SECRET);

        assertEq(auction.highestBidder(), victim);
    }

    /// À montant égal, le premier engagement gagne : passer devant au moment de révéler ne sert à rien.
    function testTieGoesToFirstCommit() public {
        _commit(victim, 2 ether, VICTIM_SECRET);
        _commit(attacker, 2 ether, ATTACKER_SECRET);

        vm.warp(auction.commitDeadline());
        _reveal(attacker, 2 ether, ATTACKER_SECRET);
        _reveal(victim, 2 ether, VICTIM_SECRET);

        assertEq(auction.highestBidder(), victim);
        assertEq(auction.pendingReturns(attacker), 2 ether);
    }

    function testLaterCommitCannotWinTie() public {
        _commit(victim, 2 ether, VICTIM_SECRET);
        _commit(attacker, 2 ether, ATTACKER_SECRET);

        vm.warp(auction.commitDeadline());
        _reveal(victim, 2 ether, VICTIM_SECRET);
        vm.prank(attacker);
        vm.expectRevert(bytes("Bid too low"));
        auction.revealBid{value: 2 ether}(2 ether, ATTACKER_SECRET);

        assertEq(auction.highestBidder(), victim);
    }

    function testZeroBidRejected() public {
        _commit(attacker, 0, ATTACKER_SECRET);

        vm.warp(auction.commitDeadline());
        vm.prank(attacker);
        vm.expectRevert(bytes("Bid too low"));
        auction.revealBid(0, ATTACKER_SECRET);
    }

    function testSecondRevealRejected() public {
        _commit(victim, 2 ether, VICTIM_SECRET);
        vm.warp(auction.commitDeadline());
        _reveal(victim, 2 ether, VICTIM_SECRET);

        vm.prank(victim);
        vm.expectRevert(bytes("Already revealed"));
        auction.revealBid{value: 2 ether}(2 ether, VICTIM_SECRET);
    }

    // ---------------------------------------------------------------
    // Circulation de l'argent
    // ---------------------------------------------------------------

    /// Tout l'argent ressort : le perdant est remboursé et le vendeur est payé.
    function testLoserIsRefundedAndSellerIsPaid() public {
        _commit(victim, 2 ether, VICTIM_SECRET);
        _commit(attacker, 3 ether, ATTACKER_SECRET);
        vm.warp(auction.commitDeadline());
        _reveal(victim, 2 ether, VICTIM_SECRET);
        _reveal(attacker, 3 ether, ATTACKER_SECRET);

        vm.prank(victim);
        auction.withdrawRefund();
        assertEq(victim.balance, 10 ether);

        vm.warp(auction.revealDeadline());
        auction.closeAuction();
        vm.prank(seller);
        auction.withdrawRefund();
        assertEq(seller.balance, 3 ether);
        assertEq(address(auction).balance, 0);
    }

    /// Un vendeur qui participe et perd récupère son offre en plus du paiement du gagnant.
    function testSellerWhoWasOutbidReceivesBoth() public {
        vm.deal(seller, 1 ether);
        _commit(seller, 1 ether, ATTACKER_SECRET);
        _commit(victim, 2 ether, VICTIM_SECRET);
        vm.warp(auction.commitDeadline());
        _reveal(seller, 1 ether, ATTACKER_SECRET);
        _reveal(victim, 2 ether, VICTIM_SECRET);

        vm.warp(auction.revealDeadline());
        auction.closeAuction();
        assertEq(auction.pendingReturns(seller), 3 ether);
    }

    function testRefusedRefundIsNotLost() public {
        address refuser = address(new DosAttacker());
        vm.deal(refuser, 1 ether);
        _commit(refuser, 1 ether, ATTACKER_SECRET);
        _commit(victim, 2 ether, VICTIM_SECRET);
        vm.warp(auction.commitDeadline());
        _reveal(refuser, 1 ether, ATTACKER_SECRET);
        _reveal(victim, 2 ether, VICTIM_SECRET);

        vm.prank(refuser);
        vm.expectRevert(bytes("Refund failed"));
        auction.withdrawRefund();

        assertEq(auction.pendingReturns(refuser), 1 ether);
    }

    /// L'évènement d'engagement ne révèle que l'adresse, jamais le montant.
    function testEventsFollowTheAuction() public {
        vm.expectEmit(address(auction));
        emit SecureAuction.BidCommitted(victim);
        _commit(victim, 2 ether, VICTIM_SECRET);

        vm.warp(auction.commitDeadline());
        vm.expectEmit(address(auction));
        emit SecureAuction.BidRevealed(victim, 2 ether);
        _reveal(victim, 2 ether, VICTIM_SECRET);

        vm.warp(auction.revealDeadline());
        vm.expectEmit(address(auction));
        emit SecureAuction.AuctionClosed(victim, 2 ether);
        auction.closeAuction();

        vm.expectEmit(address(auction));
        emit SecureAuction.RefundWithdrawn(seller, 2 ether);
        vm.prank(seller);
        auction.withdrawRefund();
    }

    function testCloseBeforeEndRejected() public {
        vm.warp(auction.revealDeadline() - 1);
        vm.expectRevert(bytes("Auction still active"));
        auction.closeAuction();
    }

    /// Personne n'est obligé de clôturer à la seconde près : l'argent du vendeur n'est jamais perdu.
    function testAuctionCanBeClosedLater() public {
        vm.warp(auction.revealDeadline() + 30 days);
        auction.closeAuction();
        assertTrue(auction.closed());
    }

    function testSecondCloseRejected() public {
        vm.warp(auction.revealDeadline());
        auction.closeAuction();

        vm.expectRevert(bytes("Already closed"));
        auction.closeAuction();
    }

    function testWithdrawWithoutRefundRejected() public {
        vm.prank(attacker);
        vm.expectRevert(bytes("No refund available"));
        auction.withdrawRefund();
    }

    function testReentrantRefundBlocked() public {
        ReentrantBidder reentrant = new ReentrantBidder(auction);
        reentrant.commit(_commitment(address(reentrant), 1 ether, ATTACKER_SECRET));
        _commit(victim, 2 ether, VICTIM_SECRET);
        vm.warp(auction.commitDeadline());
        vm.deal(address(this), 1 ether);
        reentrant.reveal{value: 1 ether}(1 ether, ATTACKER_SECRET);
        _reveal(victim, 2 ether, VICTIM_SECRET);

        reentrant.withdraw();

        assertTrue(reentrant.reentryBlocked());
        assertEq(address(reentrant).balance, 1 ether);
        assertEq(address(auction).balance, 2 ether);
    }

    /// Le gagnant ne dépend jamais de l'ordre des révélations, même à égalité (la victime s'est engagée en premier).
    function testFuzz_RevealOrderNeverChangesTheWinner(uint256 victimBid, uint256 attackerBid, bool victimFirst)
        public
    {
        // Petites valeurs entières : une égalité arrive environ une fois sur dix.
        victimBid = bound(victimBid, 1, 10) * 1 ether;
        attackerBid = bound(attackerBid, 1, 10) * 1 ether;

        _commit(victim, victimBid, VICTIM_SECRET);
        _commit(attacker, attackerBid, ATTACKER_SECRET);
        vm.warp(auction.commitDeadline());

        // La plus petite offre révélée en second est refusée, ce qui est normal.
        if (victimFirst) {
            _tryReveal(victim, victimBid, VICTIM_SECRET);
            _tryReveal(attacker, attackerBid, ATTACKER_SECRET);
        } else {
            _tryReveal(attacker, attackerBid, ATTACKER_SECRET);
            _tryReveal(victim, victimBid, VICTIM_SECRET);
        }

        assertEq(auction.highestBidder(), victimBid >= attackerBid ? victim : attacker);
    }

    function _tryReveal(address bidder, uint256 amount, bytes32 secret) private {
        vm.prank(bidder);
        try auction.revealBid{value: amount}(amount, secret) {} catch {}
    }
}
