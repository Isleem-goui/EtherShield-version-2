// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test} from "forge-std/Test.sol";
import {VulnerableAccessControl} from "../src/VulnerableAccessControl.sol";

/// AVANT correction : n'importe qui modifie les paramètres critiques.
contract VulnerableAccessControlTest is Test {
    VulnerableAccessControl public target;
    address public attacker = makeAddr("attacker");

    function setUp() public {
        target = new VulnerableAccessControl();
    }

    function testUnauthorizedCanChangeFee() public {
        vm.prank(attacker);
        target.setFee(999);

        assertEq(target.fee(), 999);
    }

    /// L'attaquant se désigne lui-même comme trésorerie.
    function testUnauthorizedCanChangeTreasury() public {
        vm.prank(attacker);
        target.setTreasury(attacker);

        assertEq(target.treasury(), attacker);
    }

    /// L'adresse nulle est acceptée : ce qui serait envoyé à la trésorerie serait détruit.
    function testZeroTreasuryAccepted() public {
        target.setTreasury(attacker);
        target.setTreasury(address(0));

        assertEq(target.treasury(), address(0));
    }

    function testFuzz_AnyoneCanChangeParameters(address caller, uint256 newFee, address newTreasury) public {
        vm.startPrank(caller);
        target.setFee(newFee);
        target.setTreasury(newTreasury);
        vm.stopPrank();

        assertEq(target.fee(), newFee);
        assertEq(target.treasury(), newTreasury);
    }
}
