// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {SecureTxOrigin} from "./SecureTxOrigin.sol";

/// @title Même piège contre SecureTxOrigin
contract SecureTxOriginAttacker {
    SecureTxOrigin public immutable target;

    constructor(SecureTxOrigin _target) {
        target = _target;
    }

    /// @dev Échoue avec "Not owner" : la cible voit ce contrat, pas le propriétaire.
    function trickOwner() external {
        target.withdrawTo(payable(address(this)));
    }

    receive() external payable {}
}
