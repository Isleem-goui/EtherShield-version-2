// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Script} from "forge-std/Script.sol";

/// Base commune des scripts : comptes de test d'Anvil et refus de tout autre réseau.
abstract contract LocalLab is Script {
    /// Les contrats Vulnerable* ne doivent jamais arriver sur un réseau public.
    modifier onlyLocalChain() {
        require(block.chainid == 31337, "Reseau local uniquement");
        _;
    }

    /// Adresses publiques des trois premiers comptes locaux d'Anvil.
    function _account(uint32 index) internal pure returns (address) {
        if (index == 0) return 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266;
        if (index == 1) return 0x70997970C51812dc3A010C7d01b50e0d17dc79C8;
        if (index == 2) return 0x3C44CdDdB6a900fa2b585dd299e03d12FA4293BC;
        revert("Unknown lab account");
    }
}
