# Préparer la soutenance

Ce plan suit la démonstration finale demandée par le sujet (§9) : déployer le contrat vulnérable, l'attaquer, expliquer, corriger, rejouer l'attaque, puis présenter Slither et les limites. Il prend l'exemple de la **reentrancy**, la faille la plus visuelle.

## 1. Avant le jour J

- [ ] Lancer `forge build` et `forge test` sur l'ordinateur de la soutenance. Après cette première compilation, tout marche **sans internet**.
- [ ] Lancer une fois `python script/demo.py` en entier.
- [ ] Vérifier que Slither répond (voir le [guide de reproduction](reproduction.md#7-lancer-slither)).
- [ ] Agrandir la police du terminal et de VS Code.
- [ ] Ouvrir deux terminaux PowerShell dans le dossier du projet.

## 2. Déroulé

### Étape 1 : déployer sur Anvil

Terminal 1, à laisser visible :

```powershell
anvil
```

Terminal 2. Le script utilise l'Anvil ouvert, déploie les 21 contrats, puis attend la touche Entrée avant chaque étape :

```powershell
python script/demo.py reentrancy --pause
```

À dire : « Tout est local. La chaîne 31337 est celle d'Anvil, les comptes et l'ETH sont fictifs. Nos scripts refusent de se lancer sur un autre réseau. »

### Étape 2 : attaquer

Appuyer sur Entrée. Résultat attendu :

```text
  AVANT correction : attaque du contrat vulnérable
  > cast send VulnerableVault "deposit()" --value 5ether --from victime
  > cast send ReentrancyAttacker "attack()" --value 1ether --from attaquant
  VulnerableVault contient 0 ETH
  ReentrancyAttacker contient 6 ETH
  ATTAQUE RÉUSSIE
```

À dire : « L'attaquant a déposé 1 ETH et repart avec 6. Les 5 ETH de la victime ont disparu. »

### Étape 3 : expliquer la cause et montrer la correction

```powershell
code --diff src/VulnerableVault.sol src/SecureVault.sol
```

À dire :

- **Cause** : à gauche, l'ETH part (ligne 23) avant la remise à zéro du solde (ligne 26). Pendant l'envoi, le contrat de l'attaquant rappelle `withdraw()`, et son solde est toujours à 1.
- **Impact** : n'importe qui peut vider le coffre avec 1 ETH.
- **Correction** : à droite, le solde passe à zéro avant l'envoi (Checks-Effects-Interactions), et `nonReentrant` refuse tout deuxième appel.

### Étape 4 : rejouer l'attaque

Revenir au terminal 2 et appuyer sur Entrée :

```text
  APRÈS correction : même attaque sur le contrat corrigé
  > cast send SecureVault "deposit()" --value 5ether --from victime
  > cast send SecureReentrancyAttacker "attack()" --value 1ether --from attaquant
  SecureVault contient 5 ETH
  SecureReentrancyAttacker contient 1 ETH
  ATTAQUE BLOQUÉE
```

À dire : « L'attaquant récupère seulement son dépôt. »

### Étape 5 : montrer Slither et ses limites

```powershell
& $HOME\.venvs\slither\Scripts\slither.exe .
```

À dire :

- « Slither signale 42 constats. Nous les avons examinés un par un : 11 confirmés, 17 faux positifs, 14 acceptés. » Montrer le tableau du [rapport](rapport-audit.md#61-triage-de-chaque-constat).
- « Exemple de faux positif, ID 1 : Slither voit un envoi d'ETH vers une adresse libre dans `SecureSignatureReplay`. En réalité, cette adresse est couverte par la signature. »
- « Il ne trouve directement que 6 de nos 13 failles. Il ne voit ni le rejeu de signature, ni le front-running, ni le quorum contournable. »

### Étape 6 : conclure par les tests

```powershell
forge test
```

À dire : « 198 tests. Avant correction, ils prouvent que l'attaque marche. Après, qu'elle est bloquée. »

### S'il reste du temps

Les autres scénarios se lancent de la même façon. Le plus parlant est le front-running, car on voit l'ordre des transactions dans le bloc :

```powershell
python script/demo.py frontrunning --pause
```

## 3. Variante : corriger en direct

Pour montrer que la correction est vraiment la cause du blocage :

1. Ouvrir `src/VulnerableVault.sol`.
2. Déplacer la ligne `balances[msg.sender] = 0;` juste après le `require(amount > 0, "No balance");`.
3. Lancer :

```powershell
forge test --match-test testReentrancyAttack
```

Le test de `ReentrancyTest` échoue avec `Transfer failed` : **c'est le résultat attendu**, l'attaque ne marche plus. Remettre ensuite la ligne à sa place avec `Ctrl+Z`, enregistrer, et vérifier que le test repasse.

## 4. Si quelque chose ne marche pas

- La démo s'arrête avec `ÉCHEC` : fermer Anvil avec `Ctrl+C` et relancer le script sans l'ouvrir. Il démarre alors le sien.
- Anvil ne démarre pas : les tests n'en ont pas besoin et montrent la même attaque, avant et après correction :

```powershell
forge test --match-contract ReentrancyTest -vv
```

- Plus rien ne marche : les résultats attendus sont sur cette page et dans le [rapport d'audit](rapport-audit.md).

## 5. Questions probables du jury

**Pourquoi deux protections dans `SecureVault` ?**
Chacune suffit ici, et un test différent vérifie chacune. Ensemble, elles protègent encore si une modification future en casse une.

**Pourquoi envoyer l'ETH avec `call` et pas `transfer` ?**
`transfer` ne donne que 2 300 gas au destinataire, ce qui bloque certains portefeuilles-contrats. `call` n'a pas cette limite, mais il faut vérifier son résultat et mettre l'état à jour avant.

**Quelle est la différence entre `msg.sender` et `tx.origin` ?**
`msg.sender` est l'appelant direct. `tx.origin` est le compte qui a signé la transaction, même si d'autres contrats sont passés entre les deux.

**À quoi sert chaque champ de la signature ?**
Le nonce empêche de la réutiliser, la date limite l'empêche de durer, l'adresse du contrat et l'identifiant de la blockchain l'empêchent de servir ailleurs.

**Le Commit-Reveal supprime-t-il tout le MEV ?**
Non. Il cache le montant pendant la première phase. On voit encore qui participe, et un participant peut choisir de ne pas révéler son offre.

**Votre simulation de front-running est-elle réaliste ?**
Le principe l'est : deux transactions attendent dans le même mempool et celle qui paie plus passe devant. Le mempool d'Anvil est simplifié : sur un vrai réseau, l'ordre dépend aussi des constructeurs de blocs et des canaux privés.

**Pourquoi Slither signale-t-il encore des problèmes « High » ?**
Les contrats vulnérables sont conservés volontairement. Sur les quatre constats High, trois sont ces failles voulues et un est un faux positif.

**Quelle est la différence entre fuzzing et invariant ?**
Le fuzzing appelle une fonction avec des valeurs aléatoires. Un invariant enchaîne une centaine d'appels aléatoires et vérifie après chacun qu'une propriété reste vraie, par exemple « le coffre détient exactement ce qu'il doit ».

**Comment savez-vous que vos tests servent à quelque chose ?**
Nous avons injecté des bugs dans les contrats corrigés avec les tests de mutation de Forge, et vérifié que les tests échouent. Voir la [section 7 du rapport](rapport-audit.md#7-qualité-des-tests).

**Vos corrections étaient-elles bonnes du premier coup ?**
Non. Notre relecture a trouvé quatre défauts dans les premières versions de nos enchères corrigées, par exemple une empreinte que l'attaquant pouvait copier. Chacun a maintenant son test ([section 5 du rapport](rapport-audit.md#5-défauts-trouvés-dans-nos-premières-corrections)).

**Peut-on déployer les versions corrigées sur Ethereum ?**
Non. Ce sont des contrats de laboratoire. Il faudrait au moins un audit externe, une vraie gestion des rôles et des clés, et le traitement des limites citées dans le rapport.

## 6. Répartition possible à quatre

| Personne | Partie |
|---|---|
| 1 | Présentation du projet et bases de l'EVM ([notes M1](00-evm-notes.md)) |
| 2 | Démonstration : attaque et explication de la cause |
| 3 | Corrections, deuxième exécution et tests |
| 4 | Slither, limites et conclusion |

Chaque membre doit pouvoir expliquer toutes les failles : le jury peut interroger n'importe qui.
