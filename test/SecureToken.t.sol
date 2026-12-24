// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test} from "forge-std/Test.sol";
import {IAccessControl} from "@openzeppelin/contracts/access/IAccessControl.sol";
import {SecureToken} from "../src/SecureToken.sol";

/// APRÈS correction : création réservée au rôle MINTER et autorisations modifiées par différence.
contract SecureTokenTest is Test {
    bytes32 private constant MINTER_ROLE = keccak256("MINTER_ROLE");

    SecureToken public token;
    address public alice = makeAddr("alice");
    address public bob = makeAddr("bob");

    function setUp() public {
        vm.prank(alice);
        token = new SecureToken(1000 ether);
    }

    function testUnauthorizedCannotMint() public {
        vm.expectRevert(
            abi.encodeWithSelector(IAccessControl.AccessControlUnauthorizedAccount.selector, bob, MINTER_ROLE)
        );
        vm.prank(bob);
        token.mint(bob, 999_000 ether);

        assertEq(token.totalSupply(), 1000 ether);
    }

    function testMinterCanMint() public {
        vm.prank(alice);
        token.mint(bob, 5 ether);

        assertEq(token.balanceOf(bob), 5 ether);
        assertEq(token.totalSupply(), 1005 ether);
    }

    /// Remplacer directement 100 par 50 est refusé : c'est ce remplacement qui ouvrait la course.
    function testActiveAllowanceCannotBeReplaced() public {
        vm.startPrank(alice);
        token.approve(bob, 100 ether);
        vm.expectRevert(bytes("Use increase or decreaseAllowance"));
        token.approve(bob, 50 ether);
        vm.stopPrank();

        assertEq(token.allowance(alice, bob), 100 ether);
    }

    /// Même attaque qu'avant : Bob passe devant, mais la réduction d'Alice échoue au lieu de lui rouvrir un crédit.
    function testApproveFrontRunningPrevented() public {
        vm.prank(alice);
        token.approve(bob, 100 ether);

        vm.prank(bob);
        token.transferFrom(alice, bob, 100 ether);
        vm.prank(alice);
        vm.expectRevert(bytes("Allowance below zero"));
        token.decreaseAllowance(bob, 50 ether);

        assertEq(token.balanceOf(bob), 100 ether);
        assertEq(token.allowance(alice, bob), 0);
    }

    function testAllowanceCanBeAdjusted() public {
        vm.startPrank(alice);
        token.approve(bob, 100 ether);
        token.decreaseAllowance(bob, 50 ether);
        assertEq(token.allowance(alice, bob), 50 ether);

        token.increaseAllowance(bob, 20 ether);
        assertEq(token.allowance(alice, bob), 70 ether);

        // Révoquer puis accorder une nouvelle autorisation reste possible.
        token.approve(bob, 0);
        token.approve(bob, 10 ether);
        assertEq(token.allowance(alice, bob), 10 ether);

        // Cas limite : retirer exactement tout ce qui reste.
        token.decreaseAllowance(bob, 10 ether);
        assertEq(token.allowance(alice, bob), 0);
        vm.stopPrank();
    }

    /// Quels que soient les montants, Bob ne dépasse jamais l'autorisation accordée au départ.
    function testFuzz_FrontRunnerNeverExceedsAllowance(uint256 initial, uint256 stolen, uint256 removed) public {
        initial = bound(initial, 1, 1000 ether);
        stolen = bound(stolen, 0, initial);
        removed = bound(removed, 0, initial);

        vm.prank(alice);
        token.approve(bob, initial);
        vm.prank(bob);
        token.transferFrom(alice, bob, stolen);
        vm.prank(alice);
        try token.decreaseAllowance(bob, removed) {} catch {}

        uint256 remaining = token.allowance(alice, bob);
        vm.prank(bob);
        token.transferFrom(alice, bob, remaining);

        assertLe(token.balanceOf(bob), initial);
    }
}
