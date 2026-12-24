// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

/// @title Portefeuille multisignature au quorum contournable
/// @notice Contrat de laboratoire : ne jamais le déployer sur un réseau public.
contract VulnerableMultisig {
    struct Proposal {
        address payable to;
        uint256 amount;
        uint256 approvals;
        bool executed;
    }

    uint256 public immutable threshold;
    mapping(address => bool) public isOwner;
    Proposal[] public proposals;

    event Proposed(uint256 indexed id, address indexed to, uint256 amount);
    event Approved(uint256 indexed id, address indexed owner);
    event Executed(uint256 indexed id);

    modifier onlyOwner() {
        require(isOwner[msg.sender], "Not owner");
        _;
    }

    constructor(address[] memory owners, uint256 _threshold) {
        for (uint256 i = 0; i < owners.length; i++) {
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
        // FAILLE : on compte les appels, pas les propriétaires différents.
        // Un seul propriétaire peut approuver plusieurs fois et atteindre le quorum.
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
