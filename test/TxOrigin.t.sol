// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test} from "forge-std/Test.sol";
import {VulnerableTxOrigin} from "../src/VulnerableTxOrigin.sol";
import {TxOriginAttacker} from "../src/TxOriginAttacker.sol";

/// AVANT correction : le propriétaire est piégé par un contrat intermédiaire.
contract TxOriginTest is Test {
    VulnerableTxOrigin public target;
    TxOriginAttacker public attacker;

    address public owner = makeAddr("owner");
    address public hacker = makeAddr("hacker");

    function setUp() public {
        vm.prank(owner, owner);
        target = new VulnerableTxOrigin();

        vm.prank(hacker);
        attacker = new TxOriginAttacker(target);

        vm.deal(address(target), 5 ether);
    }

    /// Le propriétaire croit appeler un contrat inoffensif : tx.origin reste son adresse.
    function testTxOriginAttack() public {
        vm.prank(owner, owner);
        attacker.trickOwner();

        assertEq(address(target).balance, 0);
        assertEq(address(attacker).balance, 5 ether);
    }

    function testAttackerCollectsStolenFunds() public {
        vm.prank(owner, owner);
        attacker.trickOwner();

        vm.prank(hacker);
        attacker.collect();

        assertEq(hacker.balance, 5 ether);
    }

    /// Autre défaut : une erreur de saisie du propriétaire détruit tous les fonds.
    function testZeroRecipientBurnsFunds() public {
        vm.prank(owner, owner);
        target.withdrawTo(payable(address(0)));

        assertEq(address(target).balance, 0);
        assertEq(address(0).balance, 5 ether);
    }
}
