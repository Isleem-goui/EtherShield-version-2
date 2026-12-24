// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test} from "forge-std/Test.sol";
import {VulnerableVault} from "../src/VulnerableVault.sol";
import {ReentrancyAttacker} from "../src/ReentrancyAttacker.sol";

/// AVANT correction : la reentrancy vide le coffre.
contract ReentrancyTest is Test {
    VulnerableVault public vault;
    ReentrancyAttacker public attacker;

    address public victim = makeAddr("victim");
    address public hacker = makeAddr("hacker");

    function setUp() public {
        vault = new VulnerableVault();

        vm.prank(hacker);
        attacker = new ReentrancyAttacker(vault);

        vm.deal(victim, 5 ether);
        vm.prank(victim);
        vault.deposit{value: 5 ether}();

        vm.deal(hacker, 1 ether);
    }

    function testReentrancyAttack() public {
        vm.prank(hacker);
        attacker.attack{value: 1 ether}();

        assertEq(address(vault).balance, 0);
        assertEq(address(attacker).balance, 6 ether);
    }

    /// Le coffre croit toujours devoir 5 ETH à la victime, mais il est vide.
    function testVictimCannotWithdrawAfterAttack() public {
        vm.prank(hacker);
        attacker.attack{value: 1 ether}();

        assertEq(vault.balances(victim), 5 ether);

        vm.prank(victim);
        vm.expectRevert(bytes("Transfer failed"));
        vault.withdraw();
    }

    /// L'attaquant mise 1 ETH et repart avec 6 ETH sur son propre compte.
    function testAttackerCollectsProfit() public {
        vm.startPrank(hacker);
        attacker.attack{value: 1 ether}();
        attacker.collect();
        vm.stopPrank();

        assertEq(hacker.balance, 6 ether);
    }
}
