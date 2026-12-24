// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test} from "forge-std/Test.sol";
import {VulnerableMultisig} from "../src/VulnerableMultisig.sol";

/// AVANT correction : un seul propriétaire atteint le quorum de deux.
contract VulnerableMultisigTest is Test {
    VulnerableMultisig public wallet;
    address public alice = makeAddr("alice");
    address public bob = makeAddr("bob");
    address payable public mallory = payable(makeAddr("mallory"));

    function setUp() public {
        address[] memory owners = new address[](3);
        owners[0] = alice;
        owners[1] = bob;
        owners[2] = mallory;
        wallet = new VulnerableMultisig(owners, 2);

        vm.deal(address(wallet), 5 ether);
    }

    /// Mallory approuve deux fois sa propre proposition et vide le portefeuille.
    function testSingleOwnerReachesQuorum() public {
        vm.startPrank(mallory);
        uint256 id = wallet.propose(mallory, 5 ether);
        wallet.approve(id);
        wallet.approve(id);
        wallet.execute(id);
        vm.stopPrank();

        assertEq(mallory.balance, 5 ether);
        assertEq(address(wallet).balance, 0);
    }
}
