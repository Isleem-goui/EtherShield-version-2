// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test} from "forge-std/Test.sol";
import {SecureRefundAuction} from "../src/SecureRefundAuction.sol";
import {DosAttacker} from "../src/DosAttacker.sol";

/// Enchérisseur qui rappelle withdrawRefund() pendant son propre remboursement.
contract ReentrantWithdrawer {
    SecureRefundAuction public auction;
    bool public reentryBlocked;

    constructor(SecureRefundAuction _auction) {
        auction = _auction;
    }

    function placeBid() external payable {
        auction.bid{value: msg.value}();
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

/// APRÈS correction : chacun retire lui-même son argent (Pull Payment).
contract SecureRefundAuctionTest is Test {
    /// Date réaliste (janvier 2027). Par défaut l'horloge de Forge vaut 1 seconde, ce qui cache des erreurs de calcul.
    uint256 private constant START = 1_800_000_000;

    SecureRefundAuction public auction;
    address public seller = makeAddr("seller");
    address public victim = makeAddr("victim");
    address public rival = makeAddr("rival");

    function setUp() public {
        vm.warp(START);
        vm.prank(seller);
        auction = new SecureRefundAuction(1 days);

        vm.deal(victim, 10 ether);
        vm.deal(rival, 10 ether);
        vm.deal(address(this), 10 ether);
    }

    function _bid(address bidder, uint256 amount) private {
        vm.prank(bidder);
        auction.bid{value: amount}();
    }

    /// Le même contrat d'attaque ne bloque plus rien : la victime reprend la tête.
    function testDenialOfServicePrevented() public {
        DosAttacker attacker = new DosAttacker();

        _bid(victim, 1 ether);
        attacker.placeBid{value: 2 ether}(address(auction));
        _bid(victim, 3 ether);

        assertEq(auction.highestBidder(), victim);
        assertEq(auction.highestBid(), 3 ether);
        assertEq(auction.pendingReturns(address(attacker)), 2 ether);
        assertEq(auction.pendingReturns(victim), 1 ether);
    }

    /// L'attaquant ne bloque que son propre argent, qui reste à sa disposition.
    function testRefusedRefundIsNotLost() public {
        DosAttacker attacker = new DosAttacker();
        attacker.placeBid{value: 1 ether}(address(auction));
        _bid(victim, 2 ether);

        vm.prank(address(attacker));
        vm.expectRevert(bytes("Refund failed"));
        auction.withdrawRefund();

        assertEq(auction.pendingReturns(address(attacker)), 1 ether);
    }

    function testReentrancyPrevented() public {
        ReentrantWithdrawer reentrant = new ReentrantWithdrawer(auction);

        _bid(victim, 1 ether);
        reentrant.placeBid{value: 2 ether}();
        _bid(victim, 3 ether);

        reentrant.withdraw();

        assertTrue(reentrant.reentryBlocked());
        assertEq(auction.pendingReturns(address(reentrant)), 0);
        assertEq(address(reentrant).balance, 2 ether);
    }

    function testLowerOrEqualBidRejected() public {
        _bid(victim, 2 ether);

        vm.prank(rival);
        vm.expectRevert(bytes("Bid too low"));
        auction.bid{value: 1 ether}();

        vm.prank(rival);
        vm.expectRevert(bytes("Bid too low"));
        auction.bid{value: 2 ether}();

        assertEq(auction.highestBidder(), victim);
    }

    /// Un enchérisseur dépassé deux fois récupère la somme de ses deux offres.
    function testRefundsAccumulate() public {
        _bid(victim, 1 ether);
        _bid(rival, 2 ether);
        _bid(victim, 3 ether);
        _bid(rival, 4 ether);

        assertEq(auction.pendingReturns(victim), 4 ether);

        vm.prank(victim);
        auction.withdrawRefund();
        assertEq(victim.balance, 10 ether);
    }

    function testWithdrawWithoutRefundRejected() public {
        vm.prank(rival);
        vm.expectRevert(bytes("No refund available"));
        auction.withdrawRefund();
    }

    /// Défaut de la première version : l'enchère gagnante restait bloquée pour toujours.
    function testSellerReceivesWinningBid() public {
        _bid(victim, 1 ether);
        _bid(rival, 2 ether);

        vm.warp(auction.endTime());
        auction.closeAuction();
        vm.prank(seller);
        auction.withdrawRefund();
        vm.prank(victim);
        auction.withdrawRefund();

        assertEq(seller.balance, 2 ether);
        assertEq(victim.balance, 10 ether);
        assertEq(address(auction).balance, 0);
    }

    /// Un vendeur qui participe et perd récupère son offre en plus du paiement du gagnant.
    function testSellerWhoWasOutbidReceivesBoth() public {
        vm.deal(seller, 1 ether);
        _bid(seller, 1 ether);
        _bid(victim, 2 ether);

        vm.warp(auction.endTime());
        auction.closeAuction();
        assertEq(auction.pendingReturns(seller), 3 ether);
    }

    function testEventsFollowTheAuction() public {
        vm.expectEmit(address(auction));
        emit SecureRefundAuction.HighestBidIncreased(victim, 1 ether);
        _bid(victim, 1 ether);

        vm.warp(auction.endTime());
        vm.expectEmit(address(auction));
        emit SecureRefundAuction.AuctionClosed(victim, 1 ether);
        auction.closeAuction();

        vm.expectEmit(address(auction));
        emit SecureRefundAuction.RefundWithdrawn(seller, 1 ether);
        vm.prank(seller);
        auction.withdrawRefund();
    }

    function testEndTimeFollowsTheDuration() public view {
        assertEq(auction.endTime(), START + 1 days);
    }

    /// Personne n'est obligé de clôturer à la seconde près : l'argent du vendeur n'est jamais perdu.
    function testAuctionCanBeClosedLater() public {
        vm.warp(auction.endTime() + 30 days);
        auction.closeAuction();
        assertTrue(auction.closed());
    }

    function testCloseBeforeEndRejected() public {
        vm.warp(auction.endTime() - 1);
        vm.expectRevert(bytes("Auction still active"));
        auction.closeAuction();
    }

    /// Sans ce contrôle, le vendeur serait crédité deux fois avec l'argent des autres.
    function testSecondCloseRejected() public {
        _bid(victim, 1 ether);
        vm.warp(auction.endTime());
        auction.closeAuction();

        vm.expectRevert(bytes("Already closed"));
        auction.closeAuction();
        assertEq(auction.pendingReturns(seller), 1 ether);
    }

    /// Refusé à la seconde près, et toujours refusé un mois plus tard.
    function testBidAfterEndRejected() public {
        vm.warp(auction.endTime());
        vm.prank(rival);
        vm.expectRevert(bytes("Auction ended"));
        auction.bid{value: 5 ether}();

        vm.warp(auction.endTime() + 30 days);
        vm.prank(rival);
        vm.expectRevert(bytes("Auction ended"));
        auction.bid{value: 5 ether}();
    }
}
