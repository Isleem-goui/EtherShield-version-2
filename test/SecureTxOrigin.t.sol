// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test} from "forge-std/Test.sol";
import {SecureTxOrigin} from "../src/SecureTxOrigin.sol";
import {SecureTxOriginAttacker} from "../src/SecureTxOriginAttacker.sol";
import {DosAttacker} from "../src/DosAttacker.sol";

/// APRÈS correction : seul l'appelant direct (msg.sender) est vérifié.
contract SecureTxOriginTest is Test {
    SecureTxOrigin public target;
    SecureTxOriginAttacker public attacker;
    address public owner = makeAddr("owner");

    function setUp() public {
        vm.prank(owner, owner);
        target = new SecureTxOrigin();

        attacker = new SecureTxOriginAttacker(target);

        vm.deal(address(target), 5 ether);
    }

    function testAttackBlocked() public {
        vm.expectRevert(bytes("Not owner"));
        vm.prank(owner, owner);
        attacker.trickOwner();

        assertEq(address(target).balance, 5 ether);
        assertEq(address(attacker).balance, 0);
    }

    function testOwnerCanWithdraw() public {
        vm.prank(owner, owner);
        target.withdrawTo(payable(owner));

        assertEq(address(target).balance, 0);
        assertEq(owner.balance, 5 ether);
    }

    function testZeroRecipientRejected() public {
        vm.expectRevert(bytes("Invalid recipient"));
        vm.prank(owner, owner);
        target.withdrawTo(payable(address(0)));

        assertEq(address(target).balance, 5 ether);
    }

    function testRefusedPaymentKeepsFunds() public {
        address payable refuser = payable(address(new DosAttacker()));

        vm.prank(owner, owner);
        vm.expectRevert(bytes("Transfer failed"));
        target.withdrawTo(refuser);

        assertEq(address(target).balance, 5 ether);
    }

    function testWithdrawalEmitsEvent() public {
        vm.expectEmit(address(target));
        emit SecureTxOrigin.FundsWithdrawn(owner, 5 ether);
        vm.prank(owner, owner);
        target.withdrawTo(payable(owner));
    }

    /// Quel que soit tx.origin, seul le propriétaire peut appeler directement.
    function testFuzz_OnlyOwnerCanWithdraw(address caller, address origin) public {
        vm.assume(caller != owner);

        vm.expectRevert(bytes("Not owner"));
        vm.prank(caller, origin);
        target.withdrawTo(payable(caller));
    }
}
