// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

/// @title Portefeuille qui authentifie avec msg.sender
contract SecureTxOrigin {
    address public immutable owner;

    event FundsWithdrawn(address indexed recipient, uint256 amount);

    constructor() {
        owner = msg.sender;
    }

    receive() external payable {}

    function withdrawTo(address payable recipient) external {
        // CORRECTION : msg.sender est l'appelant direct. Un contrat intermédiaire est donc refusé.
        require(msg.sender == owner, "Not owner");
        require(recipient != address(0), "Invalid recipient");

        uint256 amount = address(this).balance;
        emit FundsWithdrawn(recipient, amount);

        (bool success,) = recipient.call{value: amount}("");
        require(success, "Transfer failed");
    }
}
