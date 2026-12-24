// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

/// @title Enchère avec remboursements retirés par chacun (Pull Payment)
contract SecureRefundAuction {
    address public immutable seller;
    uint256 public immutable endTime;

    address public highestBidder;
    uint256 public highestBid;
    bool public closed;

    mapping(address => uint256) public pendingReturns;

    event HighestBidIncreased(address indexed bidder, uint256 amount);
    event AuctionClosed(address indexed winner, uint256 amount);
    event RefundWithdrawn(address indexed account, uint256 amount);

    constructor(uint256 duration) {
        seller = msg.sender;
        endTime = block.timestamp + duration;
    }

    function bid() external payable {
        require(block.timestamp < endTime, "Auction ended");
        require(msg.value > highestBid, "Bid too low");

        // CORRECTION : on note la dette au lieu d'envoyer l'ETH.
        // Un destinataire qui refuse son argent ne bloque plus que lui-même.
        if (highestBidder != address(0)) {
            pendingReturns[highestBidder] += highestBid;
        }

        highestBidder = msg.sender;
        highestBid = msg.value;
        emit HighestBidIncreased(msg.sender, msg.value);
    }

    /// @notice Termine l'enchère et met la meilleure offre à la disposition du vendeur.
    function closeAuction() external {
        require(block.timestamp >= endTime, "Auction still active");
        require(!closed, "Already closed");

        closed = true;
        pendingReturns[seller] += highestBid;
        emit AuctionClosed(highestBidder, highestBid);
    }

    /// @notice Retrait des offres dépassées et, après la clôture, du paiement du vendeur.
    function withdrawRefund() external {
        uint256 amount = pendingReturns[msg.sender];
        require(amount > 0, "No refund available");

        pendingReturns[msg.sender] = 0;
        emit RefundWithdrawn(msg.sender, amount);

        (bool success,) = payable(msg.sender).call{value: amount}("");
        require(success, "Refund failed");
    }
}
