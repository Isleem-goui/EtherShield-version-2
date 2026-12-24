// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

/// @title Enchère scellée en deux phases (Commit-Reveal)
/// @notice Phase 1 : chacun dépose l'empreinte (hash) de son offre. Le montant reste secret.
///         Phase 2 : chacun révèle son offre et la paie. Il est trop tard pour copier.
contract SecureAuction {
    struct Commitment {
        bytes32 hash;
        uint64 order; // rang d'arrivée, à partir de 1
        bool revealed;
    }

    address public immutable seller;
    uint256 public immutable commitDeadline;
    uint256 public immutable revealDeadline;

    uint64 public commitCount;
    mapping(address => Commitment) public commitments;
    mapping(address => uint256) public pendingReturns;

    address public highestBidder;
    uint256 public highestBid;
    bool public closed;

    event BidCommitted(address indexed bidder);
    event BidRevealed(address indexed bidder, uint256 amount);
    event AuctionClosed(address indexed winner, uint256 amount);
    event RefundWithdrawn(address indexed account, uint256 amount);

    constructor(uint256 commitDuration, uint256 revealDuration) {
        seller = msg.sender;
        commitDeadline = block.timestamp + commitDuration;
        revealDeadline = commitDeadline + revealDuration;
    }

    /// @notice Calcule l'empreinte d'une offre. À appeler en lecture seule sur son propre nœud :
    ///         envoyer le montant et le secret à quelqu'un d'autre les rendrait publics.
    /// @dev L'adresse de l'enchérisseur fait partie du calcul : une empreinte copiée est inutilisable.
    ///      Le contrat et la blockchain en font partie aussi : elle ne sert pas dans une autre enchère.
    function computeCommitment(address bidder, uint256 amount, bytes32 secret) public view returns (bytes32) {
        return keccak256(abi.encode(block.chainid, address(this), bidder, amount, secret));
    }

    function commitBid(bytes32 commitment) external {
        require(block.timestamp < commitDeadline, "Commit phase ended");
        require(commitments[msg.sender].hash == bytes32(0), "Already committed");

        commitCount++;
        commitments[msg.sender] = Commitment(commitment, commitCount, false);
        emit BidCommitted(msg.sender);
    }

    function revealBid(uint256 amount, bytes32 secret) external payable {
        require(block.timestamp >= commitDeadline, "Commit phase active");
        require(block.timestamp < revealDeadline, "Reveal phase ended");
        require(msg.value == amount, "Wrong payment");

        Commitment storage commitment = commitments[msg.sender];
        require(!commitment.revealed, "Already revealed");
        require(commitment.hash == computeCommitment(msg.sender, amount, secret), "Invalid commitment");

        // À montant égal, le premier engagement gagne : passer devant au moment de révéler ne sert à rien.
        bool winsTie = amount == highestBid && commitment.order < commitments[highestBidder].order;
        require(amount > highestBid || winsTie, "Bid too low");

        // L'ancien meilleur enchérisseur retirera lui-même son argent (Pull Payment).
        if (highestBidder != address(0)) {
            pendingReturns[highestBidder] += highestBid;
        }

        commitment.revealed = true;
        highestBidder = msg.sender;
        highestBid = amount;
        emit BidRevealed(msg.sender, amount);
    }

    /// @notice Termine l'enchère et met la meilleure offre à la disposition du vendeur.
    function closeAuction() external {
        require(block.timestamp >= revealDeadline, "Auction still active");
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
