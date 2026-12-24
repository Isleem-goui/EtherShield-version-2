// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";
import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";

/// @title Token ERC-20 corrigé
contract SecureToken is ERC20, AccessControl {
    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");

    constructor(uint256 initialSupply) ERC20("EtherShield Secure", "ESS") {
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        _grantRole(MINTER_ROLE, msg.sender);
        _mint(msg.sender, initialSupply);
    }

    function mint(address to, uint256 amount) external onlyRole(MINTER_ROLE) {
        _mint(to, amount);
    }

    /// @notice Refuse de remplacer directement une autorisation active par une autre.
    function approve(address spender, uint256 amount) public override returns (bool) {
        require(amount == 0 || allowance(msg.sender, spender) == 0, "Use increase or decreaseAllowance");
        return super.approve(spender, amount);
    }

    function increaseAllowance(address spender, uint256 added) external returns (bool) {
        _approve(msg.sender, spender, allowance(msg.sender, spender) + added);
        return true;
    }

    /// @notice Retire une partie de ce qui reste. Échoue si le bénéficiaire a déjà tout dépensé.
    function decreaseAllowance(address spender, uint256 removed) external returns (bool) {
        uint256 current = allowance(msg.sender, spender);
        require(current >= removed, "Allowance below zero");

        _approve(msg.sender, spender, current - removed);
        return true;
    }
}
