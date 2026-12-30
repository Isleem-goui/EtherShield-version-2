// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test} from "forge-std/Test.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {SecureVault} from "../src/SecureVault.sol";
import {VulnerableVault} from "../src/VulnerableVault.sol";
import {ReentrancyAttacker} from "../src/ReentrancyAttacker.sol";
import {SecureReentrancyAttacker} from "../src/SecureReentrancyAttacker.sol";

contract RefusingDepositor {
    receive() external payable {
        revert("Payment refused");
    }
}

/// Rappelle le coffre pendant son propre retrait et note ce qu'il observe.
contract ReentrantProbe {
    SecureVault private immutable vault;

    uint256 public balanceSeenDuringTransfer = type(uint256).max;
    bytes4 public reentryError;

    constructor(SecureVault _vault) {
        vault = _vault;
    }

    function run() external payable {
        vault.deposit{value: msg.value}();
        vault.withdraw();
    }

    receive() external payable {
        balanceSeenDuringTransfer = vault.balances(address(this));

        try vault.withdraw() {}
        catch (bytes memory err) {
            reentryError = bytes4(err);
        }
    }
}

/// APRÈS correction : la même attaque échoue et les retraits normaux fonctionnent.
contract SecureReentrancyTest is Test {
    SecureVault public vault;
    SecureReentrancyAttacker public attacker;
    address public victim = makeAddr("victim");

    function setUp() public {
        vault = new SecureVault();
        attacker = new SecureReentrancyAttacker(vault);

        vm.deal(victim, 5 ether);
        vm.prank(victim);
        vault.deposit{value: 5 ether}();

        vm.deal(address(this), 1 ether);
    }

    function testReentrancyBlocked() public {
        attacker.attack{value: 1 ether}();

        assertEq(address(vault).balance, 5 ether);
        assertEq(vault.balances(victim), 5 ether);
        assertEq(vault.balances(address(attacker)), 0);
        assertEq(address(attacker).balance, 1 ether);
    }

    /// Même contrat d'attaque que dans Reentrancy.t.sol, mais pointé vers le coffre corrigé.
    function testSameAttackContractNowFails() public {
        ReentrancyAttacker sameAttacker = new ReentrancyAttacker(VulnerableVault(address(vault)));

        vm.expectRevert(bytes("Transfer failed"));
        sameAttacker.attack{value: 1 ether}();

        assertEq(address(vault).balance, 5 ether);
    }

    /// Barrière 1 (Checks-Effects-Interactions) : le solde vaut déjà 0 pendant l'envoi.
    function testBalanceIsClearedBeforeTransfer() public {
        ReentrantProbe probe = new ReentrantProbe(vault);
        probe.run{value: 1 ether}();

        assertEq(probe.balanceSeenDuringTransfer(), 0);
    }

    /// Barrière 2 (ReentrancyGuard) : le rappel est rejeté par le verrou OpenZeppelin.
    function testReentrantCallIsRejectedByGuard() public {
        ReentrantProbe probe = new ReentrantProbe(vault);
        probe.run{value: 1 ether}();

        assertEq(probe.reentryError(), ReentrancyGuard.ReentrancyGuardReentrantCall.selector);
    }

    function testWithdrawalAfterBlockedReentryPreservesOtherDeposits() public {
        ReentrantProbe probe = new ReentrantProbe(vault);
        probe.run{value: 1 ether}();

        assertEq(probe.reentryError(), ReentrancyGuard.ReentrancyGuardReentrantCall.selector);
        assertEq(address(probe).balance, 1 ether);
        assertEq(vault.balances(victim), 5 ether);

        // Le verrou doit être libéré pour le retrait du second déposant.
        vm.prank(victim);
        vault.withdraw();
        assertEq(victim.balance, 5 ether);
        assertEq(address(vault).balance, 0);
    }

    function testNormalWithdrawal() public {
        vm.prank(victim);
        vault.withdraw();

        assertEq(victim.balance, 5 ether);
        assertEq(vault.balances(victim), 0);
        assertEq(address(vault).balance, 0);
    }

    function testDoubleWithdrawalRejected() public {
        vm.prank(victim);
        vault.withdraw();

        vm.expectRevert(bytes("No balance"));
        vm.prank(victim);
        vault.withdraw();
    }

    /// Si le destinataire refuse l'ETH, tout est annulé : son solde n'est pas perdu.
    function testRefusedPaymentKeepsBalance() public {
        address refuser = address(new RefusingDepositor());
        vm.deal(refuser, 1 ether);

        vm.startPrank(refuser);
        vault.deposit{value: 1 ether}();
        vm.expectRevert(bytes("Transfer failed"));
        vault.withdraw();
        vm.stopPrank();

        assertEq(vault.balances(refuser), 1 ether);
    }

    function testEventsAreEmitted() public {
        vm.deal(victim, 1 ether);
        vm.startPrank(victim);

        vm.expectEmit(address(vault));
        emit SecureVault.Deposited(victim, 1 ether);
        vault.deposit{value: 1 ether}();

        vm.expectEmit(address(vault));
        emit SecureVault.Withdrawn(victim, 6 ether);
        vault.withdraw();
        vm.stopPrank();
    }

    function testFuzz_DepositAndWithdraw(uint96 amount) public {
        vm.assume(amount > 0);

        address user = makeAddr("fuzzUser");
        vm.deal(user, amount);

        vm.prank(user);
        vault.deposit{value: amount}();
        assertEq(vault.balances(user), amount);

        vm.prank(user);
        vault.withdraw();
        assertEq(vault.balances(user), 0);
        assertEq(user.balance, amount);
    }
}
