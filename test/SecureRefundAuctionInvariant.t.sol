// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test} from "forge-std/Test.sol";
import {SecureRefundAuction} from "../src/SecureRefundAuction.sol";
import {DosAttacker} from "../src/DosAttacker.sol";

/// Joue des enchères, des retraits et une clôture dans un ordre aléatoire.
contract AuctionHandler is Test {
    SecureRefundAuction public immutable auction;
    DosAttacker public immutable dosAttacker;

    /// Trois enchérisseurs et le vendeur, qui peut participer lui aussi.
    address[4] public accounts;
    uint256 public bestBidSeen;

    constructor(SecureRefundAuction _auction, address seller) {
        auction = _auction;
        dosAttacker = new DosAttacker();
        accounts = [makeAddr("alice"), makeAddr("bob"), makeAddr("carol"), seller];
    }

    function bid(uint256 bidderSeed, uint256 increment) external {
        if (auction.closed()) return;
        uint256 amount = auction.highestBid() + bound(increment, 1, 5 ether);

        hoax(accounts[bidderSeed % accounts.length], amount);
        auction.bid{value: amount}();
        bestBidSeen = amount;
    }

    /// L'attaquant DoS participe aussi : il refuse tout remboursement.
    function bidFromDosAttacker(uint256 increment) external {
        if (auction.closed()) return;
        uint256 amount = auction.highestBid() + bound(increment, 1, 5 ether);

        vm.deal(address(this), amount);
        dosAttacker.placeBid{value: amount}(address(auction));
        bestBidSeen = amount;
    }

    function withdraw(uint256 accountSeed) external {
        address account = accounts[accountSeed % accounts.length];
        if (auction.pendingReturns(account) == 0) return;

        vm.prank(account);
        auction.withdrawRefund();
    }

    /// Clôture rare (1 appel sur 20) pour laisser vivre l'enchère assez longtemps.
    function close(uint256 seed) external {
        if (seed % 20 != 0 || auction.closed()) return;

        vm.warp(auction.endTime());
        auction.closeAuction();
    }

    /// Total que le contrat doit : remboursements en attente et, avant clôture, meilleure offre.
    function totalOwed() external view returns (uint256 total) {
        total = auction.pendingReturns(address(dosAttacker));
        for (uint256 i = 0; i < accounts.length; i++) {
            total += auction.pendingReturns(accounts[i]);
        }
        if (!auction.closed()) total += auction.highestBid();
    }
}

contract SecureRefundAuctionInvariantTest is Test {
    SecureRefundAuction public auction;
    AuctionHandler public handler;

    function setUp() public {
        address seller = makeAddr("seller");
        vm.prank(seller);
        auction = new SecureRefundAuction(1 days);
        handler = new AuctionHandler(auction, seller);

        targetContract(address(handler));
    }

    /// Chaque ETH reçu est dû à quelqu'un : rien n'est perdu, rien n'est créé.
    function invariant_AuctionIsSolvent() public view {
        assertEq(address(auction).balance, handler.totalOwed());
    }

    function invariant_HighestBidIsTheBestBid() public view {
        assertEq(auction.highestBid(), handler.bestBidSeen());
    }
}
