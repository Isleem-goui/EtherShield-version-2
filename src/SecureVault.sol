// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

/// @title Coffre protégé contre la reentrancy
/// @notice Deux protections indépendantes : l'ordre Checks-Effects-Interactions et un verrou.
contract SecureVault is ReentrancyGuard {
    mapping(address => uint256) public balances;

    event Deposited(address indexed user, uint256 amount);
    event Withdrawn(address indexed user, uint256 amount);

    function deposit() external payable {
        balances[msg.sender] += msg.value;
        emit Deposited(msg.sender, msg.value);
    }

    /// @dev nonReentrant refuse tout nouvel appel tant que le premier n'est pas terminé.
    function withdraw() external nonReentrant {
        // 1. Checks : vérifier.
        uint256 amount = balances[msg.sender];
        require(amount > 0, "No balance");

        // 2. Effects : mettre à jour l'état avant de payer.
        balances[msg.sender] = 0;
        emit Withdrawn(msg.sender, amount);

        // 3. Interactions : envoyer l'ETH en dernier.
        (bool success,) = payable(msg.sender).call{value: amount}("");
        require(success, "Transfer failed");
    }
}
