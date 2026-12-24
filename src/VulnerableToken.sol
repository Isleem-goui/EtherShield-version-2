// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";

/// @title Token ERC-20 vulnérable
/// @notice Contrat de laboratoire : ne jamais le déployer sur un réseau public.
/// @dev FAILLE 1 : mint() est ouvert à tous.
///      FAILLE 2 : approve() remplace l'ancienne autorisation. Un bénéficiaire qui passe devant
///      dépense l'ancienne puis la nouvelle (front-running).
contract VulnerableToken is ERC20 {
    constructor(uint256 initialSupply) ERC20("EtherShield Vulnerable", "ESV") {
        _mint(msg.sender, initialSupply);
    }

    function mint(address to, uint256 amount) external {
        _mint(to, amount);
    }
}
