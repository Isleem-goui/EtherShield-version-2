// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

/// @title Enchère publique sensible à l'ordre des transactions
/// @notice Contrat de laboratoire : ne jamais le déployer sur un réseau public.
contract VulnerableAuction {
    address public highestBidder;
    uint256 public highestBid;

    event HighestBidIncreased(address indexed bidder, uint256 amount);

    /// @dev FAILLE 1 : le montant est visible dans le mempool avant d'être inclus dans un bloc.
    ///      Un attaquant peut le recopier et payer plus de frais pour passer avant.
    ///      FAILLE 2 : l'offre dépassée n'est jamais remboursée et aucun vendeur n'est payé.
    function bid() external payable {
        require(msg.value > highestBid, "Bid too low");

        highestBidder = msg.sender;
        highestBid = msg.value;
        emit HighestBidIncreased(msg.sender, msg.value);
    }
}
