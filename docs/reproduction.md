# EtherShield : guide de reproduction

Ce guide permet de tout refaire sur un autre ordinateur : compilation, tests, démonstration et analyse Slither. Les commandes sont écrites pour **PowerShell** sous Windows. Sous Linux et macOS, les commandes `forge`, `cast`, `anvil` et `python` sont les mêmes.

> **Règle de sécurité.** Tout se passe sur une blockchain locale, avec des comptes de test publics et de l'ETH fictif. N'utilisez jamais une vraie clé privée.

## 1. Installer les outils

| Outil | Version utilisée | Vérifier |
|---|---|---|
| Git | 2.45 | `git --version` |
| Foundry | 1.8.6 | `forge --version` |
| Python | 3.11 | `python --version` |
| Slither (seulement pour l'audit) | 0.11.6 | voir section 7 |

Le compilateur Solidity 0.8.28 est téléchargé automatiquement par Forge à la première compilation. Les bibliothèques (OpenZeppelin 5.7.0 et forge-std 1.17.0) sont déjà dans `lib/` : il n'y a rien à installer.

**Foundry sous Windows.** L'installateur `foundryup` ne fonctionne pas dans PowerShell. Ouvrez **Git Bash** (installé avec Git) et tapez :

```bash
curl -L https://foundry.paradigm.xyz | bash
```

Fermez puis rouvrez Git Bash, et tapez `foundryup`. Ensuite, `forge`, `anvil` et `cast` marchent aussi dans PowerShell. S'ils sont introuvables, ajoutez le dossier `.foundry\bin` de votre dossier utilisateur à la variable `Path` de Windows. On peut aussi télécharger l'archive Windows sur la [page des versions de Foundry](https://github.com/foundry-rs/foundry/releases).

## 2. Récupérer le projet

```powershell
git clone https://github.com/Isleem-goui/EtherShield-version-2.git
```

```powershell
cd EtherShield-version-2
```

Toutes les commandes suivantes se tapent dans ce dossier, là où se trouve `foundry.toml`.

## 3. Compiler

```powershell
forge build
```

Résultat attendu : `Compiler run successful!`, sans avertissement.

## 4. Lancer les tests

```powershell
forge test
```

Résultat attendu, en moins d'une minute :

```text
Ran 25 test suites in ...: 198 tests passed, 0 failed, 0 skipped (198 total tests)
```

Les tests `Vulnerable*`, `Reentrancy` et `TxOrigin` **réussissent quand l'attaque fonctionne** : c'est la preuve « avant ». Les tests `Secure*` réussissent quand elle est bloquée : c'est la preuve « après ».

Voir une attaque appel par appel :

```powershell
forge test --match-test testReentrancyAttack -vvvv
```

Lancer la campagne longue (5 000 essais par test de fuzzing, environ une minute) :

```powershell
$env:FOUNDRY_PROFILE = "intense"; forge test; Remove-Item Env:FOUNDRY_PROFILE
```

Mesurer la couverture :

```powershell
forge coverage
```

Injecter des bugs dans un contrat pour vérifier que les tests les détectent (quelques minutes) :

```powershell
forge test --mutate src/SecureVault.sol --match-contract "SecureReentrancyTest|SecureVaultInvariantTest"
```

Comparer la consommation de gas avec le relevé `.gas-snapshot` (même version de Foundry nécessaire) :

```powershell
forge snapshot --check --no-match-test "testFuzz|invariant"
```

## 5. Lancer la démonstration

```powershell
python script/demo.py
```

Le script démarre Anvil, déploie les contrats, attaque chaque contrat vulnérable, rejoue la même attaque sur le contrat corrigé, puis arrête Anvil. Il vérifie chaque résultat : si quelque chose n'est pas conforme, il s'arrête avec `ÉCHEC` et l'explication.

Derniers mots attendus : `7 attaque(s) réussie(s) avant correction, toutes bloquées après.`

| Option | Effet |
|---|---|
| `--pause` | Attend la touche Entrée avant chaque étape |
| `reentrancy`, `acces`, `txorigin`, `signature`, `frontrunning`, `dos`, `multisig` | Joue seulement ces scénarios |
| `--port 8600` | Utilise un autre port |

Exemple, un seul scénario et étape par étape :

```powershell
python script/demo.py reentrancy --pause
```

La préparation de la soutenance est décrite dans [demo-soutenance.md](demo-soutenance.md).

La démo crée un signataire temporaire pour les deux contrats de signature. Seule son adresse publique est transmise au script de déploiement.

## 6. Déployer à la main

Terminal 1, à laisser ouvert :

```powershell
anvil
```

Terminal 2 :

```powershell
forge script script/DeployEtherShield.s.sol --rpc-url http://127.0.0.1:8545 --unlocked --sender 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266 --broadcast
```

Résultat attendu : `ONCHAIN EXECUTION COMPLETE & SUCCESSFUL.` et l'adresse de chacun des 21 contrats. Aucune clé n'est à fournir : le script utilise les comptes de test publics d'Anvil. Il refuse toute autre blockchain avec le message `Reseau local uniquement`.

Vérifier qu'un contrat est bien déployé (la réponse doit être différente de `0x`) :

```powershell
cast code ADRESSE --rpc-url http://127.0.0.1:8545
```

Le module M1 (bases de l'EVM) a son propre script :

```powershell
forge script script/DeployBasics.s.sol --rpc-url http://127.0.0.1:8545 --unlocked --sender 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266 --broadcast
```

Arrêtez Anvil avec `Ctrl+C`. La blockchain locale est alors effacée. Forge garde une trace du déploiement dans `broadcast/` ; ce dossier est recréé à chaque fois et n'est pas publié sur GitHub.

## 7. Lancer Slither

Slither est un programme Python. On l'installe dans un environnement séparé, pour ne pas gêner les autres programmes :

```powershell
python -m venv $HOME\.venvs\slither
```

```powershell
& $HOME\.venvs\slither\Scripts\pip.exe install slither-analyzer==0.11.6
```

Lancer l'analyse :

```powershell
& $HOME\.venvs\slither\Scripts\slither.exe .
```

Dernière ligne attendue : `48 contracts with 101 detectors), 42 result(s) found`.

Régénérer le rapport `docs/slither/slither-report.md` (les trois premières lignes, retirées, contiennent le chemin de votre ordinateur) :

```powershell
& $HOME\.venvs\slither\Scripts\slither.exe . --checklist --show-ignored-findings --markdown-root ../../ | Select-Object -Skip 3 | Out-File docs/slither/slither-report.md -Encoding utf8
```

Sous Linux ou macOS, le programme se trouve dans `~/.venvs/slither/bin/slither`.

L'explication des 42 constats est dans le [rapport d'audit](rapport-audit.md#6-analyse-slither).

## 8. Problèmes fréquents

| Message | Solution |
|---|---|
| `forge` n'est pas reconnu | Rouvrez le terminal après l'installation, puis vérifiez la variable `Path` (section 1) |
| `failed to retrieve chain ID from fork endpoint` | Anvil n'est pas lancé : tapez `anvil` dans un autre terminal |
| `os error 10048` au lancement d'Anvil | Une autre fenêtre Anvil est déjà ouverte : utilisez-la ou fermez-la |
| `Reseau local uniquement` | Le script vise une autre blockchain qu'Anvil. Ce refus est voulu |
| Le téléchargement de solc échoue | La première compilation a besoin d'une connexion internet |
