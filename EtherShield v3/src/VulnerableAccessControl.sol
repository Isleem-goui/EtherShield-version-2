// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

/// @title Paramètres critiques sans contrôle d'accès
/// @notice Contrat de laboratoire : ne jamais le déployer sur un réseau public.
contract VulnerableAccessControl {
    /// @notice Frais en pourcentage.
    uint256 public fee = 1;
    address public treasury;

    event FeeUpdated(uint256 oldFee, uint256 newFee);
    event TreasuryUpdated(address indexed oldTreasury, address indexed newTreasury);

    // FAILLE : aucune vérification de msg.sender, n'importe qui peut appeler ces deux fonctions.
    function setFee(uint256 newFee) external {
        emit FeeUpdated(fee, newFee);
        fee = newFee;
    }

    function setTreasury(address newTreasury) external {
        emit TreasuryUpdated(treasury, newTreasury);
        treasury = newTreasury;
    }
}
