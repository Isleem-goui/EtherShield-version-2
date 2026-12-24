# EtherShield

**Laboratoire de sécurité des smart contracts Ethereum** : on écrit des contrats vulnérables, on les attaque, on les corrige, et on prouve que la correction fonctionne.

Projet Blockchain & Cybersécurité, année universitaire 2026-2027.
Équipe : Dekhil Iheb, Goui Islem, Hafedh Salem, Setti Mahdi.

> ⚠️ Les contrats `Vulnerable*` contiennent des failles volontaires. Tout se passe sur une blockchain locale (Anvil), avec des comptes de test et de l'ETH fictif. Aucun réseau public, aucune vraie clé privée.

## Démarrage rapide

Il faut [Foundry](https://getfoundry.sh) et Python 3. Le [guide de reproduction](docs/reproduction.md) détaille l'installation.

```powershell
git clone https://github.com/Isleem-goui/EtherShield-version-2.git
```

```powershell
cd EtherShield-version-2
```

Lancer tous les tests :

```powershell
forge test
```

Lancer la démonstration (elle démarre et arrête Anvil toute seule) :

```powershell
python script/demo.py
```

```text
=== 1. Reentrancy ===

  AVANT correction : attaque du contrat vulnérable
  VulnerableVault contient 0 ETH
  ReentrancyAttacker contient 6 ETH
  ATTAQUE RÉUSSIE

  APRÈS correction : même attaque sur le contrat corrigé
  SecureVault contient 5 ETH
  SecureReentrancyAttacker contient 1 ETH
  ATTAQUE BLOQUÉE
```

*(extrait : les commandes envoyées sont aussi affichées)*

## Vulnérabilités étudiées

| Vulnérabilité | Vulnérable | Corrigé | Protection | Tests avant / après | Démo |
|---|---|---|---|---|---|
| Reentrancy | [VulnerableVault](src/VulnerableVault.sol) | [SecureVault](src/SecureVault.sol) | Checks-Effects-Interactions et verrou | [avant](test/Reentrancy.t.sol) / [après](test/SecureReentrancy.t.sol) | `reentrancy` |
| Contrôle d'accès | [VulnerableAccessControl](src/VulnerableAccessControl.sol) | [SecureAccessControl](src/SecureAccessControl.sol) | Rôles OpenZeppelin | [avant](test/VulnerableAccessControl.t.sol) / [après](test/SecureAccessControl.t.sol) | `acces` |
| `tx.origin` | [VulnerableTxOrigin](src/VulnerableTxOrigin.sol) | [SecureTxOrigin](src/SecureTxOrigin.sol) | `msg.sender` | [avant](test/TxOrigin.t.sol) / [après](test/SecureTxOrigin.t.sol) | `txorigin` |
| Rejeu de signature | [VulnerableSignatureReplay](src/VulnerableSignatureReplay.sol) | [SecureSignatureReplay](src/SecureSignatureReplay.sol) | EIP-712, nonce, date limite | [avant](test/VulnerableSignatureReplay.t.sol) / [après](test/SecureSignatureReplay.t.sol) | `signature` |
| Front-running (MEV) | [VulnerableAuction](src/VulnerableAuction.sol) | [SecureAuction](src/SecureAuction.sol) | Commit-Reveal | [avant](test/VulnerableAuction.t.sol) / [après](test/SecureAuction.t.sol) | `frontrunning` |
| Déni de service | [VulnerableRefundAuction](src/VulnerableRefundAuction.sol) | [SecureRefundAuction](src/SecureRefundAuction.sol) | Pull Payment | [avant](test/VulnerableRefundAuction.t.sol) / [après](test/SecureRefundAuction.t.sol) | `dos` |
| Token : création libre, course sur `approve` | [VulnerableToken](src/VulnerableToken.sol) | [SecureToken](src/SecureToken.sol) | Rôle `MINTER`, autorisation par différence | [avant](test/VulnerableToken.t.sol) / [après](test/SecureToken.t.sol) | |
| Multisig : quorum contournable | [VulnerableMultisig](src/VulnerableMultisig.sol) | [SecureMultisig](src/SecureMultisig.sol) | Une approbation par propriétaire | [avant](test/VulnerableMultisig.t.sol) / [après](test/SecureMultisig.t.sol) | `multisig` |

Un test « avant » réussit quand l'attaque fonctionne. Un test « après » réussit quand elle est bloquée.

## Résultats

| Mesure | Résultat |
|---|---:|
| Tests réussis | 198 sur 198 |
| Vulnérabilités démontrées et corrigées | 13 |
| Tests de fuzzing (256 essais chacun) | 15 |
| Invariants (12 800 appels aléatoires par contrat) | 3 |
| Couverture des lignes de `src/` | 97,8 % |
| Constats Slither, tous examinés | 42 |

Détail et explications : [rapport d'audit](docs/rapport-audit.md).

## Modules du projet

| Module | Où le trouver |
|---|---|
| M1 Bases d'Ethereum et de l'EVM | [src/basics/](src/basics/), [notes EVM](docs/00-evm-notes.md) (en anglais) |
| M2 Contrats vulnérables | `src/Vulnerable*.sol` |
| M3 Exploitation | `src/*Attacker.sol`, tests « avant », [script/demo.py](script/demo.py) |
| M4 Audit | [Rapport Slither](docs/slither/slither-report.md), [triage](docs/rapport-audit.md#6-analyse-slither) |
| M5 Corrections | `src/Secure*.sol`, tests « après », fuzzing et invariants |
| M6 Rapport et soutenance | [Rapport d'audit](docs/rapport-audit.md), [plan de soutenance](docs/demo-soutenance.md) |

## Organisation

```text
src/          contrats vulnérables, corrigés et contrats d'attaque
src/basics/   contrats pédagogiques du module M1
test/         tests d'attaque, de non-régression, fuzzing et invariants
script/       déploiement local et démonstration
docs/         rapport d'audit, guides et rapport Slither
lib/          OpenZeppelin 5.7.0 et forge-std 1.17.0 (identifiant Infura retiré de StdChains.sol)
```

## Documentation

- [Rapport d'audit](docs/rapport-audit.md) : les 13 vulnérabilités, leur correction et le triage Slither
- [Guide de reproduction](docs/reproduction.md) : installation, tests, déploiement et Slither, pas à pas
- [Préparer la soutenance](docs/demo-soutenance.md) : déroulé, phrases clés et questions du jury
- [Notes EVM](docs/00-evm-notes.md) : résumé du module M1, en anglais
