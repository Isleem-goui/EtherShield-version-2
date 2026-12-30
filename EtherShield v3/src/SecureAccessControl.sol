// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";

/// @title Paramètres critiques protégés par des rôles
/// @notice Un rôle par paramètre : un compte compromis ne donne pas accès à tout.
contract SecureAccessControl is AccessControl {
    bytes32 public constant FEE_MANAGER_ROLE = keccak256("FEE_MANAGER_ROLE");
    bytes32 public constant TREASURY_MANAGER_ROLE = keccak256("TREASURY_MANAGER_ROLE");

    /// @notice Même un gestionnaire légitime ne peut pas dépasser 100 %.
    uint256 public constant MAX_FEE = 100;

    /// @notice Frais en pourcentage.
    uint256 public fee = 1;
    address public treasury;

    event FeeUpdated(uint256 oldFee, uint256 newFee);
    event TreasuryUpdated(address indexed oldTreasury, address indexed newTreasury);

    /// @dev Le déployeur reçoit tous les rôles. Il doit ensuite les confier à des comptes différents.
    constructor() {
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        _grantRole(FEE_MANAGER_ROLE, msg.sender);
        _grantRole(TREASURY_MANAGER_ROLE, msg.sender);
    }

    function setFee(uint256 newFee) external onlyRole(FEE_MANAGER_ROLE) {
        require(newFee <= MAX_FEE, "Fee too high");

        emit FeeUpdated(fee, newFee);
        fee = newFee;
    }

    function setTreasury(address newTreasury) external onlyRole(TREASURY_MANAGER_ROLE) {
        require(newTreasury != address(0), "Invalid treasury");

        emit TreasuryUpdated(treasury, newTreasury);
        treasury = newTreasury;
    }
}
