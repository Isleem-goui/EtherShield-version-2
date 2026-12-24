// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {Test} from "forge-std/Test.sol";
import {DeployEtherShield} from "../script/DeployEtherShield.s.sol";

/// Le script de déploiement est du code comme les autres : on le teste aussi.
contract DeployEtherShieldTest is Test {
    DeployEtherShield public script;

    function setUp() public {
        script = new DeployEtherShield();
    }

    /// Les contrats vulnérables ne doivent jamais partir sur un réseau public.
    function testRefusesPublicNetworks() public {
        vm.chainId(1);
        vm.expectRevert(bytes("Reseau local uniquement"));
        script.run();

        vm.chainId(11155111);
        vm.expectRevert(bytes("Reseau local uniquement"));
        script.run();
    }

    /// Après déploiement, le laboratoire est prêt : contrats financés, attaques reliées à leur cible.
    function testDeploysReadyToUseLab() public {
        (address deployer, address attacker) = script.accounts();
        vm.deal(deployer, 100 ether);
        script.run();

        assertEq(address(script.vulnerableTxOrigin()).balance, 5 ether);
        assertEq(address(script.secureTxOrigin()).balance, 5 ether);
        assertEq(address(script.vulnerableSignatureReplay()).balance, 5 ether);
        assertEq(address(script.secureSignatureReplay()).balance, 5 ether);
        assertEq(address(script.vulnerableMultisig()).balance, 5 ether);
        assertEq(address(script.secureMultisig()).balance, 5 ether);

        assertEq(address(script.reentrancyAttacker().vault()), address(script.vulnerableVault()));
        assertEq(address(script.txOriginAttacker().target()), address(script.vulnerableTxOrigin()));
        assertEq(script.reentrancyAttacker().owner(), attacker);
        assertEq(script.vulnerableTxOrigin().owner(), deployer);
    }
}
