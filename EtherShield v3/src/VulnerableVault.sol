// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

/// @title Coffre vulnérable à la reentrancy
/// @notice Contrat de laboratoire : ne jamais le déployer sur un réseau public.
contract VulnerableVault {
    mapping(address => uint256) public balances;

    event Deposited(address indexed user, uint256 amount);
    event Withdrawn(address indexed user, uint256 amount);

    function deposit() external payable {
        balances[msg.sender] += msg.value;
        emit Deposited(msg.sender, msg.value);
    }

    function withdraw() external {
        uint256 amount = balances[msg.sender];
        require(amount > 0, "No balance");

        // FAILLE : l'ETH part avant la mise à jour du solde.
        // Un contrat peut rappeler withdraw() pendant l'envoi et se faire payer plusieurs fois.
        (bool success,) = payable(msg.sender).call{value: amount}("");
        require(success, "Transfer failed");

        balances[msg.sender] = 0;
        emit Withdrawn(msg.sender, amount);
    }
}
