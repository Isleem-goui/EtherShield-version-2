// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test} from "forge-std/Test.sol";
import {VulnerableToken} from "../src/VulnerableToken.sol";

/// AVANT correction : création libre de tokens et course sur approve().
contract VulnerableTokenTest is Test {
    VulnerableToken public token;
    address public alice = makeAddr("alice");
    address public bob = makeAddr("bob");

    function setUp() public {
        vm.prank(alice);
        token = new VulnerableToken(1000 ether);
    }

    /// Contrôle d'accès absent : Bob multiplie la quantité totale de tokens par 1000.
    function testAnyoneCanMint() public {
        vm.prank(bob);
        token.mint(bob, 999_000 ether);

        assertEq(token.balanceOf(bob), 999_000 ether);
        assertEq(token.totalSupply(), 1_000_000 ether);
    }

    /// Alice veut réduire l'autorisation de Bob de 100 à 50. L'ordre des transactions décide de sa perte.
    function testApproveFrontRunning() public {
        vm.prank(alice);
        token.approve(bob, 100 ether);
        uint256 beforeReduction = vm.snapshotState();

        // Ordre 1 : la réduction passe d'abord, Bob ne prend que 50.
        vm.prank(alice);
        token.approve(bob, 50 ether);
        vm.prank(bob);
        token.transferFrom(alice, bob, 50 ether);
        assertEq(token.balanceOf(bob), 50 ether);
        assertEq(token.allowance(alice, bob), 0);

        vm.revertToState(beforeReduction);

        // Ordre 2 : Bob devance Alice. Il prend 100, puis les 50 de la nouvelle autorisation.
        vm.prank(bob);
        token.transferFrom(alice, bob, 100 ether);
        vm.prank(alice);
        token.approve(bob, 50 ether);
        vm.prank(bob);
        token.transferFrom(alice, bob, 50 ether);
        assertEq(token.balanceOf(bob), 150 ether);
    }
}
