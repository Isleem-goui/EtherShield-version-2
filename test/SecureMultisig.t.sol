// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test} from "forge-std/Test.sol";
import {SecureMultisig} from "../src/SecureMultisig.sol";
import {DosAttacker} from "../src/DosAttacker.sol";

/// Propriétaire-contrat qui tente d'exécuter deux fois la même proposition.
contract ReentrantOwner {
    SecureMultisig private wallet;
    bool public reentryBlocked;

    function join(SecureMultisig _wallet) external {
        wallet = _wallet;
    }

    function execute(uint256 id) external {
        wallet.execute(id);
    }

    receive() external payable {
        try wallet.execute(0) {}
        catch {
            reentryBlocked = true;
        }
    }
}

/// APRÈS correction : une approbation par propriétaire, deux propriétaires différents exigés.
contract SecureMultisigTest is Test {
    SecureMultisig public wallet;
    ReentrantOwner public reentrant;
    address public alice = makeAddr("alice");
    address public bob = makeAddr("bob");
    address payable public mallory = payable(makeAddr("mallory"));
    address payable public supplier = payable(makeAddr("supplier"));
    address public outsider = makeAddr("outsider");

    function setUp() public {
        reentrant = new ReentrantOwner();

        address[] memory owners = new address[](4);
        owners[0] = alice;
        owners[1] = bob;
        owners[2] = mallory;
        owners[3] = address(reentrant);
        wallet = new SecureMultisig(owners, 2);
        reentrant.join(wallet);

        vm.deal(address(wallet), 5 ether);
    }

    function _propose(address proposer, address payable to, uint256 amount) private returns (uint256 id) {
        vm.prank(proposer);
        id = wallet.propose(to, amount);
    }

    function _approve(address owner, uint256 id) private {
        vm.prank(owner);
        wallet.approve(id);
    }

    function testSameOwnerCannotApproveTwice() public {
        uint256 id = _propose(mallory, mallory, 5 ether);
        _approve(mallory, id);

        vm.prank(mallory);
        vm.expectRevert(bytes("Already approved"));
        wallet.approve(id);
    }

    function testExecuteWithoutQuorumRejected() public {
        uint256 id = _propose(mallory, mallory, 5 ether);
        _approve(mallory, id);

        vm.prank(mallory);
        vm.expectRevert(bytes("Not enough approvals"));
        wallet.execute(id);

        assertEq(address(wallet).balance, 5 ether);
    }

    function testTwoOwnersCanPay() public {
        uint256 id = _propose(alice, supplier, 2 ether);
        _approve(alice, id);
        _approve(bob, id);

        vm.prank(alice);
        wallet.execute(id);

        assertEq(supplier.balance, 2 ether);
        assertEq(address(wallet).balance, 3 ether);
    }

    function testSecondExecutionRejected() public {
        uint256 id = _propose(alice, supplier, 2 ether);
        _approve(alice, id);
        _approve(bob, id);
        vm.prank(alice);
        wallet.execute(id);

        vm.prank(alice);
        vm.expectRevert(bytes("Already executed"));
        wallet.execute(id);
        assertEq(supplier.balance, 2 ether);
    }

    function testReentrantExecutionBlocked() public {
        uint256 id = _propose(alice, payable(address(reentrant)), 2 ether);
        _approve(alice, id);
        _approve(bob, id);

        reentrant.execute(id);

        assertTrue(reentrant.reentryBlocked());
        assertEq(address(reentrant).balance, 2 ether);
        assertEq(address(wallet).balance, 3 ether);
    }

    /// Un paiement refusé laisse la proposition ouverte au lieu de la marquer comme exécutée.
    function testRefusedPaymentKeepsProposalOpen() public {
        uint256 id = _propose(alice, payable(address(new DosAttacker())), 2 ether);
        _approve(alice, id);
        _approve(bob, id);

        vm.prank(alice);
        vm.expectRevert(bytes("Transfer failed"));
        wallet.execute(id);

        (,,, bool executed) = wallet.proposals(id);
        assertFalse(executed);
        assertEq(address(wallet).balance, 5 ether);
    }

    function testEventsRecordEveryStep() public {
        vm.expectEmit(address(wallet));
        emit SecureMultisig.Proposed(0, supplier, 1 ether);
        uint256 id = _propose(alice, supplier, 1 ether);

        vm.expectEmit(address(wallet));
        emit SecureMultisig.Approved(id, alice);
        _approve(alice, id);
        _approve(bob, id);

        vm.expectEmit(address(wallet));
        emit SecureMultisig.Executed(id);
        vm.prank(alice);
        wallet.execute(id);
    }

    function testOutsiderIsRejectedEverywhere() public {
        uint256 id = _propose(alice, supplier, 1 ether);
        _approve(alice, id);
        _approve(bob, id);

        vm.startPrank(outsider);
        vm.expectRevert(bytes("Not owner"));
        wallet.propose(supplier, 1 ether);
        vm.expectRevert(bytes("Not owner"));
        wallet.approve(id);
        vm.expectRevert(bytes("Not owner"));
        wallet.execute(id);
        vm.stopPrank();
    }

    function _twoOwners(address second) private view returns (address[] memory owners) {
        owners = new address[](2);
        owners[0] = alice;
        owners[1] = second;
    }

    function testZeroOwnerRejected() public {
        address[] memory owners = _twoOwners(address(0));

        vm.expectRevert(bytes("Invalid owner"));
        new SecureMultisig(owners, 2);
    }

    function testDuplicateOwnerRejected() public {
        address[] memory owners = _twoOwners(alice);

        vm.expectRevert(bytes("Duplicate owner"));
        new SecureMultisig(owners, 2);
    }

    function testZeroThresholdRejected() public {
        address[] memory owners = _twoOwners(bob);

        vm.expectRevert(bytes("Invalid threshold"));
        new SecureMultisig(owners, 0);
    }

    function testThresholdAboveOwnerCountRejected() public {
        address[] memory owners = _twoOwners(bob);

        vm.expectRevert(bytes("Invalid threshold"));
        new SecureMultisig(owners, 3);
    }

    /// Peu importe qui approuve et combien de fois : il faut toujours deux propriétaires différents.
    function testFuzz_QuorumNeedsDistinctOwners(uint8[6] memory approvers) public {
        address[3] memory owners = [alice, bob, address(mallory)];
        bool[3] memory approved;
        uint256 distinct;

        uint256 id = _propose(mallory, mallory, 5 ether);
        for (uint256 i = 0; i < approvers.length; i++) {
            uint256 index = approvers[i] % 3;
            if (!approved[index]) {
                approved[index] = true;
                distinct++;
            }
            vm.prank(owners[index]);
            try wallet.approve(id) {} catch {}
        }

        vm.prank(mallory);
        try wallet.execute(id) {} catch {}
        assertEq(mallory.balance, distinct >= 2 ? 5 ether : 0);
    }
}
