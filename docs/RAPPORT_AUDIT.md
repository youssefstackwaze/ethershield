# EtherShield : rapport d’audit

Les six vulnérabilités du cahier des charges ont été reproduites sur un réseau Ethereum local, puis corrigées. Après correction, aucune des attaques testées ne fonctionne.

**Équipe :** Fehmi Youssef Rayen · **Encadrant :** Barhoumi Khalil

## Synthèse

Trois failles sont critiques : elles permettent à n’importe qui de vider un contrat ou d’en prendre le contrôle, sans aide de la victime.

| ID | Vulnérabilité | Sévérité | Impact démontré | Correction | Validation |
| --- | --- | --- | --- | --- | --- |
| ES-01 | Reentrancy | Critique | 1 ETH déposé, 11 ETH retirés | CEI + ReentrancyGuard | Attaque annulée |
| ES-02 | Access Control | Critique | Frais à 100 % détournés, mint illimité | Rôles et bornes | Appels rejetés |
| ES-04 | Signature Replay | Critique | 1 approbation, 5 paiements | EIP-712, nonce, expiration | Rejeu rejeté |
| ES-03 | tx.origin | Élevée | Wallet vidé de 5 ETH | msg.sender, Ownable2Step | Appel rejeté |
| ES-05 | Front-running / MEV | Élevée | Récompense de 10 ETH volée | Commit-reveal | Copie rejetée |
| ES-06 | Denial of Service | Élevée | 1 ETH bloque une offre de 50 ETH | Pull payment | Offre acceptée |

Échelle utilisée : **Critique** = perte ou prise de contrôle sans interaction de la victime ; **Élevée** = perte de fonds sous condition, ou blocage durable.

## Périmètre et méthode

L’audit couvre les six contrats de `src/vulnerable/` et leurs six versions corrigées dans `src/secure/`. Toutes les expériences ont eu lieu sur Anvil (chaîne 31337), avec des comptes et des fonds fictifs. Le script de déploiement refuse toute autre chaîne.

Pour chaque faille, la méthode est la même :

1. Reproduire la faille avec un test Forge dont le résultat est vérifiable.
2. Écrire la propriété de sécurité attendue et constater qu’elle échoue.
3. Lancer Slither et comparer ses résultats à l’analyse manuelle.
4. Corriger, puis rejouer le même scénario.
5. Chercher des contre-exemples par fuzzing et invariants.

| Outil | Version |
| --- | --- |
| Foundry (Forge, Anvil, Cast) | 1.7.1 |
| Solidity (solc) | 0.8.28, EVM Cancun |
| Slither | 0.11.6 |
| OpenZeppelin Contracts | 5.6.1 |

## ES-01 Reentrancy (Critique)

**Description.** `VulnerableVault.withdrawAll()` envoie l’ETH avant de remettre le solde à zéro.

```solidity
(bool ok,) = msg.sender.call{value: amount}("");
require(ok, "transfer failed");
balances[msg.sender] = 0; // trop tard
```

**Cause racine.** L’appel externe donne la main au destinataire alors que l’état est encore périmé. Son `receive()` rappelle `withdrawAll()` et trouve un solde intact.

**Impact.** Tous les dépôts sont perdus. Avec 10 ETH déposés par Alice et 1 ETH par l’attaquant, l’attaquant repart avec 11 ETH.

**Preuve.** `test_ES01_Reentrancy_VideLeVault`, et la démonstration en direct sur Anvil.

**Correctif.** Le solde passe à zéro avant l’envoi (Checks-Effects-Interactions). `nonReentrant` ajoute une seconde barrière.

**Validation.** `test_ES01_ReentrancyBloquee` : la transaction est annulée et le vault garde ses 10 ETH. Sans `nonReentrant`, les tests passent encore : l’ordre CEI suffit ici. Si l’on retire aussi cet ordre, le test et l’invariant de solvabilité échouent.

## ES-02 Access Control (Critique)

**Description.** `mint()`, `setFee()` et `setTreasury()` de `VulnerableToken` sont appelables par tous.

**Cause racine.** Aucune vérification de `msg.sender` sur des fonctions d’administration `external`, et aucune borne sur les valeurs.

**Impact.** L’attaquant se désigne trésorerie et fixe les frais à 100 %. Alice envoie 100 jetons à Bob : Bob reçoit 0, l’attaquant 100. Il peut aussi créer des jetons sans limite.

**Preuve.** `test_ES02_AccessControl_DetourneLesFraisEtMint`.

**Correctif.** Deux rôles séparés, `MINTER_ROLE` et `CONFIG_ROLE`, avec `AccessControl`. Les frais sont plafonnés à 5 % et l’offre à 1 000 000 de jetons.

**Validation.** Trois tests de non-régression, deux tests de fuzzing et un invariant sur les bornes.

## ES-03 Authentification par tx.origin (Élevée)

**Description.** `VulnerableWallet.transferTo()` vérifie `tx.origin == owner`.

**Cause racine.** `tx.origin` est le compte qui a signé la transaction, pas l’appelant direct. Tout contrat appelé par le propriétaire peut donc agir en son nom.

**Impact.** Alice réclame un faux airdrop. Ce contrat appelle son wallet, qui accepte : les 5 ETH partent chez l’attaquant. La victime doit interagir, d’où la sévérité Élevée.

**Preuve.** `test_ES03_TxOrigin_VideLeWallet`.

**Correctif.** `onlyOwner` vérifie `msg.sender`. `Ownable2Step` évite en plus un transfert de propriété vers une mauvaise adresse.

**Validation.** `test_ES03_PhishingTxOriginBloque` : l’appel est rejeté avec `OwnableUnauthorizedAccount`.

## ES-04 Signature Replay (Critique)

**Description.** `VulnerableMultisig` exige deux signatures sur trois, mais le message signé contient seulement `(to, amount)`.

**Cause racine.** Rien ne rend la signature unique : ni nonce, ni expiration, ni adresse du contrat, ni identifiant de chaîne.

**Impact.** Une approbation de 2 ETH est exécutée cinq fois et vide les 10 ETH du contrat. Les mêmes signatures fonctionnent aussi sur un second multisig ayant les mêmes signataires.

**Preuve.** `test_ES04_SignatureReplay_MemeContrat` et `test_ES04_SignatureReplay_AutreContrat`.

**Correctif.** Signatures EIP-712 sur `(to, amount, nonce, deadline)`. Le domaine contient l’adresse du contrat et le `chainId`. Le nonce est consommé avant l’appel externe.

**Validation.** Cinq tests : rejeu sur le même contrat, sur un autre contrat, sur une autre chaîne, signature expirée, signataire en double. Un test de fuzzing confirme qu’un paramètre modifié invalide les signatures.

## ES-05 Front-running / MEV (Élevée)

**Description.** `VulnerableBounty.solve(answer)` paie le premier appelant qui fournit la bonne réponse.

**Cause racine.** La réponse est lisible dans le mempool avant son inclusion, et rien ne la lie à celui qui l’a trouvée.

**Impact.** L’attaquant copie le calldata d’Alice avec un pourboire plus élevé (40 gwei contre 1). Il passe en position 0 du bloc, Alice en position 1, et il encaisse la récompense.

**Preuve.** `test_ES05_FrontRunning_OrdreDesTransactions`, et la démonstration dans le mempool d’Anvil (`script/demo.sh`, étape 4).

**Correctif.** Commit-reveal : le joueur publie d’abord `keccak256(adresse, réponse, sel)`, puis révèle au moins 5 blocs plus tard.

**Validation.** `test_ES05_CopieDeLaRevelationBloquee` : copier l’engagement ou la révélation échoue, et un engagement tardif arrive trop tard. Alice reçoit la récompense.

## ES-06 Denial of Service (Élevée)

**Description.** `VulnerableAuction.bid()` rembourse l’ancien meilleur enchérisseur dans la même transaction.

**Cause racine.** Le modèle « push » fait dépendre l’opération de tous du succès d’un appel vers un tiers non fiable.

**Impact.** Un contrat qui refuse l’ETH enchérit 1 ETH. L’offre de 50 ETH d’Alice est alors annulée, comme toutes les suivantes.

**Preuve.** `test_ES06_DoS_BloqueLesEncheres`.

**Correctif.** Modèle « pull » : `bid()` note seulement le montant dû dans `pendingReturns`, et chacun retire avec `withdrawRefund()`.

**Validation.** Deux tests de non-régression, un test de fuzzing et un invariant : l’enchère détient toujours exactement ce qu’elle doit.

## Analyse Slither

Slither identifie directement la cause de deux failles sur six : la reentrancy et `tx.origin`. L’analyse manuelle reste donc indispensable pour les erreurs de logique.

| Détecteur | Niveau | Nombre | Classement | Justification |
| --- | --- | --- | --- | --- |
| `reentrancy-eth` | High | 1 | Confirmé | ES-01 |
| `tx-origin` | Medium | 1 | Confirmé | ES-03 |
| `arbitrary-send-eth` (contrats vulnérables) | High | 3 | Confirmé, cause imprécise | Bonnes fonctions (ES-03, ES-04, ES-05), sans nommer le phishing, le rejeu ni le front-running |
| `missing-zero-check` | Low | 4 | Confirmé | Contrats vulnérables, laissés en l’état |
| `locked-ether` | Medium | 1 | Confirmé, accepté | `EvmBasics` est un exemple de cours sans fonction de retrait |
| `arbitrary-send-eth` (`SecureMultisig`) | High | 1 | Faux positif | L’envoi exige deux signatures valides |
| `incorrect-equality` | Medium | 1 | Faux positif | `c.hash == bytes32(0)` teste l’absence d’engagement, pas un solde |
| `timestamp` | Low | 3 | Accepté | Un écart de quelques secondes est sans effet sur des durées longues |
| `low-level-calls` | Info | 10 | Accepté | `call` est voulu et son retour est vérifié |
| `immutable-states` | Optimisation | 1 | Accepté | Gain de gas seulement, dans un contrat vulnérable |

**Total : 26 résultats**, dont 10 confirmés, 2 faux positifs et 14 acceptés.

La première analyse en comptait 29. Les trois écarts venaient de nos contrats corrigés : `SecureAuction`, `SecureWallet` et `SecureMultisig` acceptaient l’adresse zéro. Nous avons ajouté la vérification et le test `test_Slither_AdresseZeroRejetee`.

**Non détectés :** ES-02 (seule l’absence de contrôle d’adresse zéro est signalée) et ES-06 (seul un appel bas niveau est noté, à titre d’information).

## Tests automatisés

Les 36 tests de la suite principale réussissent. Les 6 propriétés appliquées aux contrats vulnérables échouent, comme prévu.

| Suite | Tests | Résultat |
| --- | --- | --- |
| Avant correction : propriétés sur les contrats vulnérables | 6 | 6 échecs voulus |
| Fondamentaux EVM | 4 | Réussis |
| Reproduction des failles | 7 | Réussis |
| Non-régression | 16 | Réussis |
| Fuzzing, 1 000 cas par test | 6 | Réussis |
| Invariants, 256 séquences de 50 appels | 3 | Réussis |

Les trois invariants :

- Le solde du vault égale la somme des dépôts, même avec un déposant réentrant.
- L’enchère détient exactement les remboursements dus et la meilleure offre.
- Les frais et l’offre du token ne dépassent jamais leurs plafonds.

## Limites résiduelles

Les tests montrent que les attaques étudiées échouent. Ils ne prouvent pas l’absence de toute faille.

- **SecureVault** : aucune limite connue sur la reentrancy, mais pas de pause en cas d’incident.
- **SecureToken** : un administrateur compromis peut distribuer les rôles. Un multisig et un délai (timelock) réduiraient ce risque.
- **SecureWallet** : la clé du propriétaire reste un point unique de défaillance.
- **SecureMultisig** : les signataires sont fixes, et le nonce séquentiel impose un ordre d’exécution.
- **SecureBounty** : si une révélation reste plus de 5 blocs dans le mempool, un observateur peut s’engager puis révéler avant elle. Entre deux joueurs honnêtes, le premier à révéler gagne, pas le premier à s’engager.
- **SecureAuction** : une offre de dernière seconde reste possible. Un contrat incapable de recevoir de l’ETH perd l’accès à son propre remboursement, sans gêner les autres.
- **Méthode** : ni vérification formelle, ni audit externe.

## Reproduction

```bash
forge test                         # 36 réussis
FOUNDRY_PROFILE=before forge test  # 6 échecs voulus
slither . --config-file slither.config.json
anvil                              # terminal 1
./script/demo.sh                   # terminal 2
```

Les sorties complètes sont dans `docs/resultats-tests.txt` et `docs/slither.txt`.
