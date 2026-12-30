// SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import {console} from "forge-std/Script.sol";
import {LocalLab} from "./LocalLab.s.sol";
import {VulnerableVault} from "../src/VulnerableVault.sol";
import {SecureVault} from "../src/SecureVault.sol";
import {ReentrancyAttacker} from "../src/ReentrancyAttacker.sol";
import {SecureReentrancyAttacker} from "../src/SecureReentrancyAttacker.sol";
import {VulnerableAccessControl} from "../src/VulnerableAccessControl.sol";
import {SecureAccessControl} from "../src/SecureAccessControl.sol";
import {VulnerableTxOrigin} from "../src/VulnerableTxOrigin.sol";
import {SecureTxOrigin} from "../src/SecureTxOrigin.sol";
import {TxOriginAttacker} from "../src/TxOriginAttacker.sol";
import {SecureTxOriginAttacker} from "../src/SecureTxOriginAttacker.sol";
import {VulnerableSignatureReplay} from "../src/VulnerableSignatureReplay.sol";
import {SecureSignatureReplay} from "../src/SecureSignatureReplay.sol";
import {VulnerableAuction} from "../src/VulnerableAuction.sol";
import {SecureAuction} from "../src/SecureAuction.sol";
import {VulnerableRefundAuction} from "../src/VulnerableRefundAuction.sol";
import {SecureRefundAuction} from "../src/SecureRefundAuction.sol";
import {DosAttacker} from "../src/DosAttacker.sol";
import {VulnerableToken} from "../src/VulnerableToken.sol";
import {SecureToken} from "../src/SecureToken.sol";
import {VulnerableMultisig} from "../src/VulnerableMultisig.sol";
import {SecureMultisig} from "../src/SecureMultisig.sol";

/// Déploie tout le laboratoire sur une blockchain Anvil locale.
///
///   forge script script/DeployEtherShield.s.sol --rpc-url http://127.0.0.1:8545 --unlocked --sender 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266 --broadcast
///
/// Compte 0 d'Anvil : déployeur, propriétaire et signataire par défaut. Compte 1 : attaquant.
contract DeployEtherShield is LocalLab {
    /// ETH fictif placé dans chaque contrat qui sert de cible.
    uint256 private constant FUNDING = 5 ether;

    VulnerableVault public vulnerableVault;
    SecureVault public secureVault;
    ReentrancyAttacker public reentrancyAttacker;
    SecureReentrancyAttacker public secureReentrancyAttacker;
    VulnerableAccessControl public vulnerableAccessControl;
    SecureAccessControl public secureAccessControl;
    VulnerableTxOrigin public vulnerableTxOrigin;
    SecureTxOrigin public secureTxOrigin;
    TxOriginAttacker public txOriginAttacker;
    SecureTxOriginAttacker public secureTxOriginAttacker;
    VulnerableSignatureReplay public vulnerableSignatureReplay;
    SecureSignatureReplay public secureSignatureReplay;
    VulnerableAuction public vulnerableAuction;
    SecureAuction public secureAuction;
    VulnerableRefundAuction public vulnerableRefundAuction;
    SecureRefundAuction public secureRefundAuction;
    DosAttacker public dosAttacker;
    VulnerableToken public vulnerableToken;
    SecureToken public secureToken;
    VulnerableMultisig public vulnerableMultisig;
    SecureMultisig public secureMultisig;

    function run() external onlyLocalChain {
        (address deployer, address attacker) = accounts();

        vm.startBroadcast(deployer);
        _deployTargets(deployer, attacker);
        _fundTargets();
        vm.stopBroadcast();

        vm.startBroadcast(attacker);
        _deployAttackers();
        vm.stopBroadcast();

        _printAddresses();
    }

    function accounts() public pure returns (address deployer, address attacker) {
        deployer = _account(0);
        attacker = _account(1);
    }

    function _deployTargets(address deployer, address attacker) private {
        vulnerableVault = new VulnerableVault();
        secureVault = new SecureVault();
        vulnerableAccessControl = new VulnerableAccessControl();
        secureAccessControl = new SecureAccessControl();
        vulnerableTxOrigin = new VulnerableTxOrigin();
        secureTxOrigin = new SecureTxOrigin();
        // La démo Python fournit uniquement l'adresse publique de son signataire temporaire.
        address signer = vm.envOr("ETHERSHIELD_DEMO_SIGNER", deployer);
        vulnerableSignatureReplay = new VulnerableSignatureReplay(signer);
        secureSignatureReplay = new SecureSignatureReplay(signer);
        vulnerableAuction = new VulnerableAuction();
        secureAuction = new SecureAuction(1 days, 1 days);
        vulnerableRefundAuction = new VulnerableRefundAuction();
        // Plus longue que l'enchère scellée : la démo avance l'horloge d'un jour.
        secureRefundAuction = new SecureRefundAuction(7 days);
        vulnerableToken = new VulnerableToken(1000 ether);
        secureToken = new SecureToken(1000 ether);

        // L'attaquant est l'un des trois propriétaires : c'est lui qui contourne le quorum.
        address[] memory owners = new address[](3);
        owners[0] = deployer;
        owners[1] = attacker;
        owners[2] = _account(2);
        vulnerableMultisig = new VulnerableMultisig(owners, 2);
        secureMultisig = new SecureMultisig(owners, 2);
    }

    function _fundTargets() private {
        _fund(address(vulnerableTxOrigin));
        _fund(address(secureTxOrigin));
        _fund(address(vulnerableSignatureReplay));
        _fund(address(secureSignatureReplay));
        _fund(address(vulnerableMultisig));
        _fund(address(secureMultisig));
    }

    function _fund(address target) private {
        (bool success,) = target.call{value: FUNDING}("");
        require(success, "Funding failed");
    }

    function _deployAttackers() private {
        reentrancyAttacker = new ReentrancyAttacker(vulnerableVault);
        secureReentrancyAttacker = new SecureReentrancyAttacker(secureVault);
        txOriginAttacker = new TxOriginAttacker(vulnerableTxOrigin);
        secureTxOriginAttacker = new SecureTxOriginAttacker(secureTxOrigin);
        dosAttacker = new DosAttacker();
    }

    function _printAddresses() private view {
        console.log("VulnerableVault           ", address(vulnerableVault));
        console.log("SecureVault               ", address(secureVault));
        console.log("ReentrancyAttacker        ", address(reentrancyAttacker));
        console.log("SecureReentrancyAttacker  ", address(secureReentrancyAttacker));
        console.log("VulnerableAccessControl   ", address(vulnerableAccessControl));
        console.log("SecureAccessControl       ", address(secureAccessControl));
        console.log("VulnerableTxOrigin        ", address(vulnerableTxOrigin));
        console.log("SecureTxOrigin            ", address(secureTxOrigin));
        console.log("TxOriginAttacker          ", address(txOriginAttacker));
        console.log("SecureTxOriginAttacker    ", address(secureTxOriginAttacker));
        console.log("VulnerableSignatureReplay ", address(vulnerableSignatureReplay));
        console.log("SecureSignatureReplay     ", address(secureSignatureReplay));
        console.log("VulnerableAuction         ", address(vulnerableAuction));
        console.log("SecureAuction             ", address(secureAuction));
        console.log("VulnerableRefundAuction   ", address(vulnerableRefundAuction));
        console.log("SecureRefundAuction       ", address(secureRefundAuction));
        console.log("DosAttacker               ", address(dosAttacker));
        console.log("VulnerableToken           ", address(vulnerableToken));
        console.log("SecureToken               ", address(secureToken));
        console.log("VulnerableMultisig        ", address(vulnerableMultisig));
        console.log("SecureMultisig            ", address(secureMultisig));
    }
}
