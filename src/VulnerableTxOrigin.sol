// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

/// @title Portefeuille qui authentifie avec tx.origin
/// @notice Contrat de laboratoire : ne jamais le déployer sur un réseau public.
contract VulnerableTxOrigin {
    address public immutable owner;

    event FundsWithdrawn(address indexed recipient, uint256 amount);

    constructor() {
        owner = msg.sender;
    }

    receive() external payable {}

    function withdrawTo(address payable recipient) external {
        // FAILLE : tx.origin est le compte qui a signé la transaction, pas l'appelant direct.
        // Si le propriétaire appelle un contrat piégé, ce contrat passe la vérification.
        require(tx.origin == owner, "Not owner");

        uint256 amount = address(this).balance;
        emit FundsWithdrawn(recipient, amount);

        (bool success,) = recipient.call{value: amount}("");
        require(success, "Transfer failed");
    }
}
