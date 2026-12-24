// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test} from "forge-std/Test.sol";
import {DeployBasics} from "../../script/DeployBasics.s.sol";

contract DeployBasicsTest is Test {
    DeployBasics public script;

    function setUp() public {
        script = new DeployBasics();
    }

    function test_Refuses_PublicNetworks() public {
        vm.chainId(1);
        vm.expectRevert(bytes("Reseau local uniquement"));
        script.run();
    }

    // The deployer owns the contracts, the minted tokens and the right to sign.
    function test_Deploys_AndHandsEverythingToTheDeployer() public {
        address deployer = script.deployer();
        vm.deal(deployer, 1 ether);
        script.run();

        assertEq(script.storageContract().owner(), deployer);
        assertEq(script.storageContract().storedNumber(), 42);
        assertEq(script.eventsContract().balanceOf(deployer), 1000 ether);
        assertEq(address(script.payableContract()).balance, 0.1 ether);
        assertEq(script.signatures().authorizedSigner(), deployer);
    }
}
