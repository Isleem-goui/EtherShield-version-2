// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

/// @title Enchère bloquée par un remboursement refusé
/// @notice Contrat de laboratoire : ne jamais le déployer sur un réseau public.
contract VulnerableRefundAuction {
    address public highestBidder;
    uint256 public highestBid;

    event HighestBidIncreased(address indexed bidder, uint256 amount);

    function bid() external payable {
        require(msg.value > highestBid, "Bid too low");

        // FAILLE : l'enchère dépend d'un appel externe. Si l'ancien gagnant refuse l'ETH,
        // tout échoue et plus personne ne peut surenchérir (déni de service).
        // L'état change aussi après cet appel, ce qui permet une reentrancy.
        if (highestBidder != address(0)) {
            (bool success,) = payable(highestBidder).call{value: highestBid}("");
            require(success, "Refund failed");
        }

        highestBidder = msg.sender;
        highestBid = msg.value;
        emit HighestBidIncreased(msg.sender, msg.value);
    }
}
