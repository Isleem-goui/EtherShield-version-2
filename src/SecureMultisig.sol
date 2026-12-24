// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

/// @title Portefeuille multisignature corrigé
/// @notice Une dépense demande l'accord de plusieurs propriétaires différents.
contract SecureMultisig {
    struct Proposal {
        address payable to;
        uint256 amount;
        uint256 approvals;
        bool executed;
    }

    uint256 public immutable threshold;
    mapping(address => bool) public isOwner;
    Proposal[] public proposals;

    /// @notice Retient qui a déjà approuvé chaque proposition.
    mapping(uint256 => mapping(address => bool)) public approvedBy;

    event Proposed(uint256 indexed id, address indexed to, uint256 amount);
    event Approved(uint256 indexed id, address indexed owner);
    event Executed(uint256 indexed id);

    modifier onlyOwner() {
        require(isOwner[msg.sender], "Not owner");
        _;
    }

    /// @dev Un doublon dans la liste rendrait le quorum impossible à atteindre.
    constructor(address[] memory owners, uint256 _threshold) {
        require(_threshold > 0 && _threshold <= owners.length, "Invalid threshold");

        for (uint256 i = 0; i < owners.length; i++) {
            require(owners[i] != address(0), "Invalid owner");
            require(!isOwner[owners[i]], "Duplicate owner");
            isOwner[owners[i]] = true;
        }
        threshold = _threshold;
    }

    receive() external payable {}

    function propose(address payable to, uint256 amount) external onlyOwner returns (uint256 id) {
        id = proposals.length;
        proposals.push(Proposal(to, amount, 0, false));
        emit Proposed(id, to, amount);
    }

    function approve(uint256 id) external onlyOwner {
        // CORRECTION : une seule approbation par propriétaire et par proposition.
        require(!approvedBy[id][msg.sender], "Already approved");

        approvedBy[id][msg.sender] = true;
        proposals[id].approvals++;
        emit Approved(id, msg.sender);
    }

    function execute(uint256 id) external onlyOwner {
        Proposal storage proposal = proposals[id];
        require(!proposal.executed, "Already executed");
        require(proposal.approvals >= threshold, "Not enough approvals");

        proposal.executed = true;
        emit Executed(id);

        (bool success,) = proposal.to.call{value: proposal.amount}("");
        require(success, "Transfer failed");
    }
}
