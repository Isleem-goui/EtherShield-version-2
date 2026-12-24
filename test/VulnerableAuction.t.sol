// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test} from "forge-std/Test.sol";
import {VulnerableAuction} from "../src/VulnerableAuction.sol";

/// AVANT correction : l'ordre des transactions décide du gagnant.
contract VulnerableAuctionTest is Test {
    VulnerableAuction public auction;

    address public victim = makeAddr("victim");
    address public attacker = makeAddr("attacker");

    function setUp() public {
        auction = new VulnerableAuction();

        vm.deal(victim, 10 ether);
        vm.deal(attacker, 10 ether);
    }

    /// Les deux mêmes transactions (2 ETH chacune), jouées dans les deux ordres : le gagnant change.
    function testFrontRunning() public {
        uint256 beforeBids = vm.snapshotState();

        // Ordre 1 : la victime est traitée en premier, elle gagne.
        vm.prank(victim);
        auction.bid{value: 2 ether}();
        vm.prank(attacker);
        vm.expectRevert(bytes("Bid too low"));
        auction.bid{value: 2 ether}();
        assertEq(auction.highestBidder(), victim);

        vm.revertToState(beforeBids);

        // Ordre 2 : l'attaquant voit l'offre en attente, la recopie et passe devant.
        vm.prank(attacker);
        auction.bid{value: 2 ether}();
        vm.prank(victim);
        vm.expectRevert(bytes("Bid too low"));
        auction.bid{value: 2 ether}();
        assertEq(auction.highestBidder(), attacker);
    }

    /// Deuxième défaut : aucune fonction ne rembourse les perdants ni ne paie un vendeur.
    function testOutbidFundsStayLocked() public {
        vm.prank(victim);
        auction.bid{value: 2 ether}();
        vm.prank(attacker);
        auction.bid{value: 3 ether}();

        assertEq(victim.balance, 8 ether);
        assertEq(address(auction).balance, 5 ether);
    }
}
