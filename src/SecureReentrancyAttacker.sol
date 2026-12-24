// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {SecureVault} from "./SecureVault.sol";

/// @title Même attaque contre SecureVault
/// @notice Ce contrat ignore le refus du coffre pour montrer qu'il ne récupère que son propre dépôt.
contract SecureReentrancyAttacker {
    SecureVault public immutable vault;
    address public immutable owner;

    constructor(SecureVault _vault) {
        vault = _vault;
        owner = msg.sender;
    }

    function attack() external payable {
        require(msg.sender == owner, "Not owner");
        require(msg.value == 1 ether, "Send 1 ETH");

        vault.deposit{value: 1 ether}();
        vault.withdraw();
    }

    receive() external payable {
        if (address(vault).balance >= 1 ether) {
            try vault.withdraw() {
                revert("Reentrancy succeeded");
            } catch {}
        }
    }
}
