# EtherShield : rapport d'audit de sécurité

Équipe : Dekhil Iheb, Goui Islem, Hafedh Salem, Setti Mahdi. Année universitaire 2026-2027.

## 1. Résumé

Nous avons audité 8 paires de contrats « vulnérable / corrigé », qui couvrent les six catégories du cahier des charges, plus un token et un portefeuille multisignature. L'audit a trouvé **13 vulnérabilités**. Chacune est démontrée par un test sur la version vulnérable, puis bloquée dans la version corrigée.

| N° | Vulnérabilité | Contrat vulnérable | Sévérité | État |
|---|---|---|---|---|
| [V-01](#v-01--reentrancy) | Reentrancy | `VulnerableVault` | Critique | Corrigée |
| [V-02](#v-02--contrôle-daccès-absent) | Contrôle d'accès absent | `VulnerableAccessControl` | Élevée | Corrigée |
| [V-03](#v-03--authentification-par-txorigin) | Authentification par `tx.origin` | `VulnerableTxOrigin` | Élevée | Corrigée |
| [V-04](#v-04--rejeu-de-signature) | Rejeu de signature | `VulnerableSignatureReplay` | Élevée | Corrigée |
| [V-05](#v-05--signataire-nul-accepté) | Signataire nul accepté | `VulnerableSignatureReplay` | Moyenne | Corrigée |
| [V-06](#v-06--front-running) | Front-running | `VulnerableAuction` | Moyenne | Corrigée |
| [V-07](#v-07--eth-bloqué-dans-les-enchères) | ETH bloqué dans le contrat | `VulnerableAuction`, `VulnerableRefundAuction` | Critique | Corrigée |
| [V-08](#v-08--déni-de-service) | Déni de service | `VulnerableRefundAuction` | Élevée | Corrigée |
| [V-09](#v-09--reentrancy-dans-lenchère) | Reentrancy pendant le remboursement | `VulnerableRefundAuction` | Moyenne | Corrigée |
| [V-10](#v-10--création-libre-de-tokens) | Création libre de tokens | `VulnerableToken` | Critique | Corrigée |
| [V-11](#v-11--course-sur-approve) | Course sur `approve()` | `VulnerableToken` | Moyenne | Corrigée |
| [V-12](#v-12--quorum-contournable) | Quorum contournable | `VulnerableMultisig` | Élevée | Corrigée |
| [V-13](#v-13--adresse-nulle-acceptée) | Adresse nulle acceptée | Trois contrats | Faible | Corrigée |

Validation : 198 tests réussis sur 198, dont 15 tests de fuzzing et 3 invariants. Slither signale 42 constats, tous examinés un par un ([section 6](#6-analyse-slither)).

## 2. Périmètre et méthode

**Périmètre.** Les contrats du dossier `src/`. Les bibliothèques de `lib/` (OpenZeppelin, forge-std) sont utilisées telles quelles et ne sont pas auditées.

**Règle de sécurité du projet.** Tout se passe sur une blockchain locale Anvil (127.0.0.1, chaîne 31337), avec des comptes de test et de l'ETH fictif. Aucun contrat tiers, aucun réseau public, aucune clé privée réelle. Les scripts de déploiement refusent toute autre blockchain.

**Outils.**

| Outil | Version | Rôle |
|---|---|---|
| Solidity (solc) | 0.8.28 | Compilateur, version fixée dans `foundry.toml` |
| Foundry (forge, anvil, cast) | 1.8.6 | Tests, blockchain locale, transactions |
| OpenZeppelin Contracts | 5.7.0 | `ReentrancyGuard`, `AccessControl`, `ECDSA`, `ERC20` |
| Slither | 0.11.6 | Analyse statique |

**Méthode, pour chaque vulnérabilité :**

1. lire le code et trouver la cause racine ;
2. écrire un test d'attaque qui réussit sur le contrat vulnérable ;
3. corriger, puis rejouer la même attaque : elle doit échouer ;
4. ajouter des tests de non-régression, du fuzzing et des invariants ;
5. comparer avec les résultats de Slither ;
6. vérifier que les tests sont utiles, en injectant des bugs dans les contrats corrigés ([section 7](#7-qualité-des-tests)).

## 3. Échelle de sévérité

La sévérité combine l'impact et la probabilité.

| | Probabilité élevée | Probabilité moyenne | Probabilité faible |
|---|---|---|---|
| **Impact élevé** | Critique | Élevée | Moyenne |
| **Impact moyen** | Élevée | Moyenne | Faible |
| **Impact faible** | Moyenne | Faible | Information |

- **Impact élevé** : vol ou blocage de tous les fonds. **Moyen** : perte limitée, ou fonctionnement faussé. **Faible** : gêne sans conséquence durable.
- **Probabilité élevée** : n'importe qui peut attaquer, sans condition. **Moyenne** : il faut une condition réaliste, par exemple piéger quelqu'un ou posséder une signature. **Faible** : il faut une erreur rare.

L'impact donné par Slither est différent : il est attribué automatiquement, sans connaître le contexte.

## 4. Vulnérabilités

Chaque preuve se rejoue avec `forge test --match-test NOM_DU_TEST -vvv`, ou en direct sur Anvil avec `python script/demo.py`.

### V-01 : Reentrancy

**Sévérité : Critique** (impact élevé, probabilité élevée). Contrat : [`VulnerableVault.withdraw()`](../src/VulnerableVault.sol#L17-L28).

**Description.** Pendant qu'il reçoit son paiement, un contrat peut rappeler `withdraw()` et se faire payer plusieurs fois.

**Cause racine.** L'ETH est envoyé (ligne 23) avant la remise à zéro du solde (ligne 26). Pendant l'envoi, le coffre croit encore devoir l'argent.

**Impact.** L'attaquant dépose 1 ETH et repart avec 6 ETH. Les 5 ETH de la victime sont perdus, alors que le coffre affiche toujours un solde de 5 ETH pour elle.

**Preuve.** Tests `testReentrancyAttack`, `testVictimCannotWithdrawAfterAttack` et `testAttackerCollectsProfit`. Sur Anvil :

```text
> cast send VulnerableVault "deposit()" --value 5ether --from victime
> cast send ReentrancyAttacker "attack()" --value 1ether --from attaquant
VulnerableVault contient 0 ETH
ReentrancyAttacker contient 6 ETH
```

**Correctif.** [`SecureVault`](../src/SecureVault.sol#L20-L32) a deux protections indépendantes : l'ordre Checks-Effects-Interactions (le solde passe à zéro avant l'envoi) et le verrou `nonReentrant` d'OpenZeppelin.

```solidity
balances[msg.sender] = 0;                                      // Effects
(bool success,) = payable(msg.sender).call{value: amount}(""); // Interactions
```

**Validation.** La même attaque ne rend que le dépôt de l'attaquant : `SecureVault contient 5 ETH`. Tests `testReentrancyBlocked`, `testSameAttackContractNowFails`, `testBalanceIsClearedBeforeTransfer` (l'ordre CEI seul) et `testReentrantCallIsRejectedByGuard` (le verrou seul). L'invariant `invariant_VaultIsSolvent` vérifie, sur des suites d'appels aléatoires avec un attaquant, que le coffre détient exactement ce qu'il doit. La même propriété casse sur `VulnerableVault` (`testSolvencyBreaksOnVulnerableVault`) : l'invariant détecte donc bien la faille.

**Limite.** Le verrou protège ce contrat seulement. Un protocole composé de plusieurs contrats doit aussi étudier la reentrancy entre contrats.

### V-02 : Contrôle d'accès absent

**Sévérité : Élevée** (impact moyen, probabilité élevée). Contrat : [`VulnerableAccessControl`](../src/VulnerableAccessControl.sol#L15-L23).

**Description.** N'importe qui peut changer les frais et l'adresse de la trésorerie.

**Cause racine.** `setFee()` et `setTreasury()` ne vérifient jamais `msg.sender`.

**Impact.** L'attaquant met les frais à 999 % et se désigne comme trésorerie. Ce contrat de laboratoire ne détient pas d'ETH. Dans un vrai protocole, tous les frais futurs iraient à l'attaquant.

**Preuve.** Tests `testUnauthorizedCanChangeFee`, `testUnauthorizedCanChangeTreasury` et `testFuzz_AnyoneCanChangeParameters` (256 appelants aléatoires, tous acceptés). Sur Anvil :

```text
> cast send VulnerableAccessControl "setTreasury(address)" attaquant --from attaquant
VulnerableAccessControl.treasury = attaquant
```

**Correctif.** [`SecureAccessControl`](../src/SecureAccessControl.sol#L29-L41) utilise les rôles d'OpenZeppelin, avec un rôle par paramètre (`FEE_MANAGER_ROLE`, `TREASURY_MANAGER_ROLE`). Les frais sont limités à 100 % et la trésorerie nulle est refusée.

**Validation.** `Transaction refusée : "AccessControlUnauthorizedAccount"`. Les tests vérifient aussi qu'un gestionnaire ne peut ni toucher à l'autre paramètre (`testFeeManagerCannotChangeTreasury`), ni donner des rôles (`testManagerCannotGrantRoles`), et qu'un rôle retiré ne sert plus (`testRevokedManagerLosesAccess`).

**Limite.** Le déployeur reçoit tous les rôles au départ. En production, il faut les confier à des comptes différents, de préférence à un multisig.

### V-03 : Authentification par tx.origin

**Sévérité : Élevée** (impact élevé, probabilité moyenne : il faut piéger le propriétaire). Contrat : [`VulnerableTxOrigin.withdrawTo()`](../src/VulnerableTxOrigin.sol#L17-L27).

**Description.** Si le propriétaire appelle un contrat piégé, ce contrat peut vider le portefeuille à sa place.

**Cause racine.** `tx.origin` est le compte qui a signé la transaction. Il reste le même à travers tous les appels intermédiaires. Il ne prouve donc pas que le propriétaire voulait cette action.

**Impact.** Une seule transaction du propriétaire vers le contrat piégé suffit pour perdre les 5 ETH.

**Preuve.** Tests `testTxOriginAttack` et `testAttackerCollectsStolenFunds`. Sur Anvil :

```text
VulnerableTxOrigin contient 5 ETH
> cast send TxOriginAttacker "trickOwner()" --from propriétaire
VulnerableTxOrigin contient 0 ETH
TxOriginAttacker contient 5 ETH
```

**Correctif.** [`SecureTxOrigin`](../src/SecureTxOrigin.sol#L16-L26) vérifie `msg.sender`, l'appelant direct. Le destinataire nul est aussi refusé.

**Validation.** Le même piège échoue avec `"Not owner"` et les 5 ETH restent en place (`testAttackBlocked`). `testFuzz_OnlyOwnerCanWithdraw` essaie des couples aléatoires `msg.sender` / `tx.origin`.

**Limite.** `msg.sender` ne protège pas un propriétaire qui signe lui-même une transaction directe vers le portefeuille, sans la lire.

### V-04 : Rejeu de signature

**Sévérité : Élevée** (impact élevé, probabilité moyenne : il faut avoir reçu une signature). Contrat : [`VulnerableSignatureReplay.withdrawWithSignature()`](../src/VulnerableSignatureReplay.sol#L18-L31).

**Description.** Une signature qui autorise un retrait de 1 ETH peut être présentée plusieurs fois.

**Cause racine.** Le message signé contient seulement le destinataire et le montant. Quatre informations manquent : un nonce, une date limite, l'adresse du contrat et l'identifiant de la blockchain.

**Impact.** Avec une seule signature de 1 ETH, l'attaquant vide les 5 ETH du contrat. La signature reste valable dix ans plus tard, et elle marche aussi sur un autre contrat qui a le même signataire.

**Preuve.** Un test par protection absente : `testSignatureReplay`, `testSignatureNeverExpires` et `testCrossContractReplay`. Sur Anvil, l'attaquant envoie cinq fois la même transaction :

```text
VulnerableSignatureReplay contient 5 ETH
> cast send VulnerableSignatureReplay "withdrawWithSignature(...)" attaquant 1ether 28 0xb6d0bc14... 0x78f73391... --from attaquant   (cinq fois)
VulnerableSignatureReplay contient 0 ETH
```

**Correctif.** [`SecureSignatureReplay`](../src/SecureSignatureReplay.sol#L29-L55) signe un message EIP-712 qui contient le nonce, la date limite, le contrat et la blockchain. Le nonce augmente avant l'envoi. La bibliothèque `ECDSA` d'OpenZeppelin refuse les signatures malformées.

**Validation.** Le deuxième envoi échoue avec `"Invalid signature"`. Un test par cas : rejeu, expiration, montant, destinataire ou date modifiés, mauvais signataire, autre contrat, autre blockchain, signature malléable.

**Limites.** Le nonce est unique pour le signataire : les autorisations doivent être utilisées dans l'ordre. Le contrat n'a pas de fonction pour annuler une signature déjà émise, il faut donc choisir une date limite courte.

### V-05 : Signataire nul accepté

**Sévérité : Moyenne** (impact élevé, probabilité faible : il faut une erreur au déploiement). Contrat : [constructeur de `VulnerableSignatureReplay`](../src/VulnerableSignatureReplay.sol#L12-L14).

**Description.** Si le contrat est déployé avec le signataire `address(0)`, n'importe quelle fausse signature est acceptée.

**Cause racine.** `ecrecover` n'échoue pas quand une signature est invalide : il renvoie `address(0)`. La comparaison `recovered == signer` devient alors vraie.

**Impact.** N'importe qui retire tout le contenu du contrat, sans aucune signature.

**Preuve.** `testZeroSignerAcceptsForgedSignature` : une signature composée de zéros retire 10 ETH sur 10.

**Correctif et validation.** Le constructeur de `SecureSignatureReplay` refuse `address(0)` (`testZeroSignerRejected`), et `ECDSA.recover` échoue au lieu de renvoyer `address(0)`.

### V-06 : Front-running

**Sévérité : Moyenne** (impact moyen, probabilité moyenne). Contrat : [`VulnerableAuction.bid()`](../src/VulnerableAuction.sol#L15-L21).

**Description.** Le mempool est public. Un attaquant voit l'offre de la victime en attente, envoie la même offre avec un pourboire plus élevé et passe devant elle.

**Cause racine.** Le montant est visible avant d'être inclus dans un bloc, et c'est l'ordre des transactions qui décide du gagnant.

**Impact.** La victime perd l'enchère contre une offre égale à la sienne. Elle paie quand même les frais de sa transaction refusée.

**Preuve.** `testFrontRunning` joue les deux mêmes transactions dans les deux ordres : le gagnant change. Sur Anvil, les deux transactions attendent dans le même mempool :

```text
victime : pourboire de 1 gwei au validateur, transaction en attente dans le mempool
attaquant : pourboire de 10 gwei au validateur, transaction en attente dans le mempool
Bloc miné, position 1 : attaquant, transaction acceptée
Bloc miné, position 2 : victime, transaction refusée
VulnerableAuction.highestBidder = attaquant
```

**Correctif.** [`SecureAuction`](../src/SecureAuction.sol) fonctionne en deux phases (Commit-Reveal). Chacun dépose d'abord l'empreinte de son offre. Quand les dépôts sont fermés, chacun révèle son montant et le paie. L'empreinte contient l'adresse de l'enchérisseur, le contrat et la blockchain : la copier ne sert à rien. À montant égal, c'est le premier engagement qui gagne, pas la première révélation : passer devant au dernier moment n'apporte donc aucun avantage.

```solidity
keccak256(abi.encode(block.chainid, address(this), bidder, amount, secret))
```

**Validation.** L'attaquant recopie l'empreinte, puis passe devant au moment de la révélation. Sa transaction est refusée et la victime gagne (`testCopiedCommitmentRejected`). `testFuzz_RevealOrderNeverChangesTheWinner` vérifie que l'ordre des révélations ne change jamais le gagnant, même à égalité (`testTieGoesToFirstCommit`).

**Limites.**

- Rien ne pénalise un participant qui ne révèle pas son offre. Une vraie enchère demanderait une caution.
- On sait qui participe, même si le montant est caché.
- `computeCommitment` doit être appelée en lecture seule, sur son propre nœud : l'envoyer à un service externe révélerait l'offre et le secret.
- Anvil simplifie le mempool. Sur un vrai réseau, l'ordre dépend aussi des constructeurs de blocs et des canaux privés.

### V-07 : ETH bloqué dans les enchères

**Sévérité : Critique** (impact élevé, probabilité élevée). Contrat : [`VulnerableAuction`](../src/VulnerableAuction.sol).

**Description.** Le contrat reçoit de l'ETH, mais aucune fonction ne permet de le ressortir.

**Cause racine.** Le remboursement des perdants et le paiement du vendeur n'ont pas été prévus. `VulnerableRefundAuction` a le même défaut pour l'offre gagnante : aucun vendeur ne peut la recevoir.

**Impact.** Toutes les offres sont perdues pour toujours, même sans attaquant.

**Preuve.** `testOutbidFundsStayLocked` : après des offres de 2 et 3 ETH, les 5 ETH restent dans le contrat. Slither le signale aussi (`locked-ether`, ID-5).

**Correctif et validation.** `SecureAuction` et `SecureRefundAuction` ont une date de fin, `closeAuction()` et `withdrawRefund()`. Le perdant est remboursé, le vendeur est payé, et le contrat finit à 0 ETH (`testLoserIsRefundedAndSellerIsPaid`, `testSellerReceivesWinningBid`). `invariant_AuctionIsSolvent` vérifie que chaque wei reçu est dû à quelqu'un.

### V-08 : Déni de service

**Sévérité : Élevée** (impact moyen, probabilité élevée). Contrat : [`VulnerableRefundAuction.bid()`](../src/VulnerableRefundAuction.sol#L12-L26).

**Description.** Un enchérisseur qui refuse son remboursement bloque l'enchère pour tout le monde.

**Cause racine.** `bid()` rembourse l'ancien gagnant avec un appel externe (ligne 19) et exige qu'il réussisse (ligne 20). Le bon fonctionnement dépend donc du bon vouloir de l'attaquant.

**Impact.** L'attaquant gagne avec 2 ETH. Même une offre de 200 ETH est refusée, et le blocage est définitif.

**Preuve.** `testDenialOfService`. Sur Anvil :

```text
> cast send VulnerableRefundAuction "bid()" --value 1ether --from victime
> cast send DosAttacker "placeBid(address)" VulnerableRefundAuction --value 2ether --from attaquant
> cast send VulnerableRefundAuction "bid()" --value 3ether --from victime
Transaction refusée : "Refund failed"
VulnerableRefundAuction.highestBidder = DosAttacker
```

**Correctif.** [`SecureRefundAuction`](../src/SecureRefundAuction.sol) utilise le Pull Payment : `bid()` note la dette dans `pendingReturns`, et chacun retire son argent avec `withdrawRefund()`.

**Validation.** Le même contrat `DosAttacker` ne bloque plus rien : la victime reprend la tête avec 3 ETH (`testDenialOfServicePrevented`). Un remboursement refusé reste à la disposition de son propriétaire (`testRefusedRefundIsNotLost`).

**Limite.** Si un contrat ne peut vraiment pas recevoir d'ETH, son remboursement reste dans l'enchère. Il ne bloque plus que lui-même.

### V-09 : Reentrancy dans l'enchère

**Sévérité : Moyenne** (impact moyen, probabilité moyenne). Contrat : [`VulnerableRefundAuction.bid()`](../src/VulnerableRefundAuction.sol#L12-L26).

**Description.** Pendant son remboursement, un contrat peut placer une nouvelle offre. Elle est ensuite écrasée par une offre plus basse.

**Cause racine.** Comme dans V-01, l'état (lignes 23 et 24) est mis à jour après l'appel externe (ligne 19).

**Impact.** L'état de l'enchère devient faux : une offre de 3 ETH est acceptée, puis le meilleur montant affiché revient à 2,5 ETH. Ce n'est pas un vol : c'est l'attaquant qui perd 1 ETH, bloqué dans le contrat.

**Preuve.** `testReentrancyAttack` (contrat `VulnerableRefundAuctionTest`).

**Correctif et validation.** `bid()` ne fait plus aucun appel externe, et `withdrawRefund()` efface la dette avant l'envoi (`testReentrancyPrevented`). `invariant_HighestBidIsTheBestBid` vérifie que le meilleur montant ne redescend jamais.

### V-10 : Création libre de tokens

**Sévérité : Critique** (impact élevé, probabilité élevée). Contrat : [`VulnerableToken.mint()`](../src/VulnerableToken.sol#L16-L18).

**Description.** N'importe qui peut créer autant de tokens qu'il veut.

**Cause racine.** `mint()` n'a aucun contrôle d'accès.

**Impact.** Bob crée 999 000 tokens alors qu'il n'en existait que 1 000. Il possède 99,9 % du total, et les tokens des autres ne valent presque plus rien.

**Preuve.** `testAnyoneCanMint`.

**Correctif et validation.** [`SecureToken`](../src/SecureToken.sol#L17-L19) réserve `mint()` au rôle `MINTER_ROLE` (`testUnauthorizedCannotMint`, `testMinterCanMint`).

**Limite.** Il n'y a pas de quantité maximale : il faut faire confiance au titulaire du rôle.

### V-11 : Course sur approve()

**Sévérité : Moyenne** (impact moyen, probabilité moyenne). Contrat : [`VulnerableToken`](../src/VulnerableToken.sol), comportement hérité du standard ERC-20.

**Description.** Alice veut réduire l'autorisation de Bob de 100 à 50 tokens. Bob voit la transaction en attente et dépense les 100 avant elle. Il reçoit ensuite une nouvelle autorisation de 50.

**Cause racine.** `approve()` remplace l'ancienne valeur sans tenir compte de ce qui a déjà été dépensé. C'est un deuxième cas de front-running.

**Impact.** Bob prend 150 tokens au lieu de 100 au maximum.

**Preuve.** `testApproveFrontRunning` joue les deux ordres : Bob obtient 50 ou 150 tokens.

**Correctif.** [`SecureToken`](../src/SecureToken.sol#L21-L39) refuse de remplacer une autorisation active par une autre. On passe par `increaseAllowance` et `decreaseAllowance`, qui modifient la valeur par différence.

**Validation.** Dans le même scénario, la réduction d'Alice échoue avec `"Allowance below zero"` et Bob s'arrête à 100 (`testApproveFrontRunningPrevented`). `testFuzz_FrontRunnerNeverExceedsAllowance` le vérifie avec des montants aléatoires.

**Limites.** Bob peut toujours dépenser ce qui lui avait été accordé au départ. Si Alice remet l'autorisation à 0 puis en donne une nouvelle, elle doit d'abord vérifier ce qui a été dépensé. Ce contrôle s'écarte aussi du standard ERC-20 : une application qui remplace directement une autorisation recevra une erreur.

### V-12 : Quorum contournable

**Sévérité : Élevée** (impact élevé, probabilité moyenne : il faut être l'un des propriétaires). Contrat : [`VulnerableMultisig.approve()`](../src/VulnerableMultisig.sol#L42-L47).

**Description.** Le portefeuille demande l'accord de 2 propriétaires sur 3. Un seul peut pourtant approuver deux fois.

**Cause racine.** Le contrat compte les appels à `approve()`, pas les propriétaires différents.

**Impact.** Un propriétaire malhonnête, ou une seule clé volée, vide les 5 ETH. Le multisig n'apporte plus aucune protection.

**Preuve.** `testSingleOwnerReachesQuorum`. Sur Anvil :

```text
VulnerableMultisig contient 5 ETH
> cast send VulnerableMultisig "propose(address,uint256)" attaquant 5ether --from attaquant
> cast send VulnerableMultisig "approve(uint256)" 0 --from attaquant   (deux fois)
> cast send VulnerableMultisig "execute(uint256)" 0 --from attaquant
VulnerableMultisig contient 0 ETH
```

**Correctif.** [`SecureMultisig`](../src/SecureMultisig.sol#L50-L57) retient qui a déjà approuvé chaque proposition. Le constructeur refuse les doublons, l'adresse nulle et un quorum impossible.

**Validation.** Le deuxième appel échoue avec `"Already approved"`, puis l'exécution avec `"Not enough approvals"`. `testFuzz_QuorumNeedsDistinctOwners` essaie des suites d'approbations aléatoires.

**Limites.** Une approbation ne peut pas être retirée, et la liste des propriétaires est fixe.

### V-13 : Adresse nulle acceptée

**Sévérité : Faible** (impact moyen, probabilité faible : il faut une erreur de l'utilisateur légitime). Contrats : `VulnerableTxOrigin.withdrawTo()`, `VulnerableSignatureReplay.withdrawWithSignature()` et `VulnerableAccessControl.setTreasury()`.

**Description et cause racine.** Ces fonctions ne vérifient pas que l'adresse reçue est différente de `address(0)`.

**Impact.** Personne ne possède la clé de l'adresse nulle : l'ETH qui y est envoyé est détruit.

**Preuve.** `testZeroRecipientBurnsFunds` (deux contrats) et `testZeroTreasuryAccepted`. Slither le signale aussi (`missing-zero-check`, ID-8, 9 et 11).

**Correctif et validation.** Les versions corrigées refusent l'adresse nulle (`testZeroRecipientRejected`, `testZeroTreasuryRejected`).

## 5. Défauts trouvés dans nos premières corrections

Une correction doit être auditée comme le reste. Notre deuxième relecture a trouvé quatre défauts dans les premières versions des enchères corrigées :

| Contrat | Défaut de la première version | Test de non-régression |
|---|---|---|
| `SecureAuction` | L'empreinte n'était pas liée à son auteur : un attaquant pouvait la copier, puis la révéler avant la victime | `testCopiedCommitmentRejected` |
| `SecureAuction` | L'offre n'était pas payée : on pouvait gagner avec 0 ETH | `testRevealWithoutPaymentRejected` |
| `SecureAuction` | À montant égal, la première révélation gagnait : passer devant marchait donc encore | `testTieGoesToFirstCommit` |
| `SecureRefundAuction` | L'offre gagnante restait bloquée pour toujours | `testSellerReceivesWinningBid` |

## 6. Analyse Slither

Commande : `slither .` à la racine du projet. Rapport complet : [slither-report.md](slither/slither-report.md).

Réglages (`slither.config.json`) : les dossiers `lib/`, `test/` et `script/` sont ignorés. Le détecteur `naming-convention` est désactivé, car il ne concerne que la façon d'écrire les noms (28 constats).

Résultat : 48 contrats analysés (dépendances comprises), 101 détecteurs, **42 constats**.

| Impact selon Slither | Constats | Failles confirmées | Faux positifs | Acceptés |
|---|---:|---:|---:|---:|
| High | 4 | 3 | 1 | 0 |
| Medium | 4 | 2 | 1 | 1 |
| Low | 12 | 6 | 0 | 6 |
| Informational | 21 | 0 | 15 | 6 |
| Optimization | 1 | 0 | 0 | 1 |
| **Total** | **42** | **11** | **17** | **14** |

*Confirmé* : le défaut existe, et un test le démontre ou il découle d'une faille démontrée. *Faux positif* : le code est correct dans son contexte. *Accepté* : l'observation est juste, mais voulue ou sans conséquence ici.

### 6.1 Triage de chaque constat

| ID | Détecteur | Emplacement | Verdict | Justification |
|---|---|---|---|---|
| 0 | arbitrary-send-eth | `VulnerableTxOrigin.withdrawTo` | Confirmé | V-03 : le contrôle existe mais il est contournable |
| 1 | arbitrary-send-eth | `SecureSignatureReplay.withdrawWithSignature` | Faux positif | Le destinataire et le montant sont couverts par la signature |
| 2 | reentrancy-eth | `VulnerableVault.withdraw` | Confirmé | V-01 |
| 3 | reentrancy-eth | `VulnerableRefundAuction.bid` | Confirmé | V-09 |
| 4 | erc20-interface | `Events` | Faux positif | Contrat pédagogique sur les évènements : ce n'est pas un token ERC-20 |
| 5 | locked-ether | `VulnerableAuction` | Confirmé | V-07 |
| 6 | locked-ether | `SecureTxOriginAttacker` | Accepté | Contrat d'attaque : comme son attaque échoue, il n'a rien à retirer |
| 7 | tx-origin | `VulnerableTxOrigin.withdrawTo` | Confirmé | V-03, même cause que l'ID 0 |
| 8 | missing-zero-check | `VulnerableSignatureReplay.withdrawWithSignature` | Confirmé | V-13 |
| 9 | missing-zero-check | `VulnerableAccessControl.setTreasury` | Confirmé | V-13 |
| 10 | missing-zero-check | constructeur de `VulnerableSignatureReplay` | Confirmé | V-05 |
| 11 | missing-zero-check | `VulnerableTxOrigin.withdrawTo` | Confirmé | V-13 |
| 12 | reentrancy-events | `VulnerableVault.withdraw` | Confirmé | Conséquence de V-01 : évènements émis dans le désordre |
| 13 | reentrancy-events | `VulnerableRefundAuction.bid` | Confirmé | Conséquence de V-09 |
| 14 à 19 | timestamp | `SecureAuction`, `SecureRefundAuction`, `SecureSignatureReplay` | Accepté | Un validateur n'a presque aucune influence sur l'heure d'un bloc, et nos délais se comptent en heures ou en jours |
| 20 | assembly | `Signatures.verifyRaw` | Accepté | Leçon sur `ecrecover` : découpage de la signature en `r`, `s`, `v` |
| 21 | costly-loop | `GasLab.incrementLoop_EXPENSIVE` | Accepté | Boucle coûteuse voulue, pour la comparer à la version optimisée |
| 22 | dead-code | `Storage._resetNumber` | Accepté | Exemple de fonction `internal` |
| 23 à 37 | low-level-calls | 15 envois d'ETH avec `call` | Faux positif | `call` est la méthode recommandée. Le résultat est vérifié partout. Les vraies failles (ordre des opérations) sont comptées en ID 2 et 3 |
| 38 à 40 | missing-inheritance | `VulnerableRefundAuction`, `VulnerableAuction`, `SecureRefundAuction` | Accepté | `IAuction` sert seulement au contrat d'attaque |
| 41 | immutable-states | `Storage.owner` | Accepté | Laissé en storage pour montrer le partage d'un slot avec `locked` |

### 6.2 Ce que Slither n'a pas vu

| Faille | Slither |
|---|---|
| V-02 contrôle d'accès, V-10 création libre de tokens | Rien : l'outil ne sait pas qui devrait avoir le droit d'appeler |
| V-04 rejeu de signature | Rien |
| V-06 front-running, V-11 course sur `approve` | Rien |
| V-08 déni de service | Signalé comme reentrancy, pas comme blocage |
| V-12 quorum contournable | Rien : c'est une erreur de logique |

Slither trouve directement V-01, V-03, V-05, V-07, V-09 et V-13, soit 6 failles sur 13. L'analyse statique aide, mais elle ne remplace pas la lecture du code et les tests d'attaque.

## 7. Qualité des tests

| Mesure | Résultat |
|---|---|
| Tests | 198 réussis, 0 échec, 25 suites |
| Fuzzing | 15 tests, 256 essais chacun |
| Invariants | 3 propriétés, 128 campagnes de 100 appels, 0 appel refusé. Forge compte les deux propriétés de l'enchère comme un seul test |
| Campagne longue (`FOUNDRY_PROFILE=intense`) | 5 000 essais par test de fuzzing, 128 000 appels par contrat d'invariants, 0 échec |
| Couverture de `src/` | 97,8 % des lignes (396 sur 405), 84,5 % des branches (125 sur 148) |
| Couverture des 8 contrats corrigés | 158 lignes sur 159, 84 branches sur 84. La ligne restante est la déclaration de `domainSeparator()`, pourtant utilisée par tous les tests de signature : c'est une imprécision de l'outil |

La couverture dit seulement qu'une ligne a été exécutée. Pour savoir si les tests détectent vraiment les erreurs, nous avons utilisé les **tests de mutation** de Forge : l'outil injecte de petits bugs dans un contrat (`>` devient `>=`, une ligne disparaît) et vérifie qu'au moins un test échoue.

| Contrat corrigé | Bugs testés | Détectés | Non détectés |
|---|---:|---:|---:|
| `SecureVault` | 20 | 19 | 1 |
| `SecureAccessControl` | 19 | 18 | 1 |
| `SecureTxOrigin` | 19 | 18 | 1 |
| `SecureSignatureReplay` | 51 | 49 | 2 |
| `SecureAuction` | 149 | 139 | 10 |
| `SecureRefundAuction` | 75 | 72 | 3 |
| `SecureToken` | 42 | 40 | 2 |
| `SecureMultisig` | 65 | 59 | 6 |
| **Total** | **440** | **414** | **26** |

Nous avons relu les 26 bugs non détectés un par un : ils ne changent pas le comportement du contrat, donc aucun test ne peut les voir. Exemples : `amount > 0` remplacé par `amount != 0` (un montant n'est jamais négatif), ou `i++` par `++i`.

Forge a aussi sauté 4 bugs, car un autre au même endroit n'était pas détecté. Nous les avons testés à la main : ils sont tous détectés.

Cette méthode a été utile. Au premier essai, elle a montré que nos tests n'essayaient jamais une offre plus basse que la meilleure, seulement une offre égale. Nous avons ajouté les tests manquants.

Commande, par exemple pour `SecureAuction` (5 à 10 minutes) :

```powershell
forge test --mutate src/SecureAuction.sol --match-contract SecureAuctionTest
```

## 8. Limites de l'audit

- Le projet est un laboratoire. Ses contrats, même corrigés, ne sont pas destinés à la production.
- Les limites propres à chaque correction sont indiquées dans la section 4.
- Les tests, le fuzzing et les invariants montrent la présence d'erreurs, jamais leur absence totale. Nous n'avons pas fait de vérification formelle.
- Les contrats d'attaque et ceux de `src/basics/` servent à la pédagogie : ils ont été relus et testés, mais pas durcis. Par exemple, le propriétaire de `Payable` peut retirer tous les dépôts, et c'est écrit dans le code.
- OpenZeppelin et le compilateur Solidity sont considérés comme fiables.

## 9. Conclusion

Les 13 vulnérabilités sont démontrées, expliquées et corrigées. Trois leçons ressortent : l'outil automatique n'a trouvé directement que 6 failles sur 13, nos premières corrections contenaient elles-mêmes des défauts, et une bonne couverture ne prouve pas que les tests sont utiles.
