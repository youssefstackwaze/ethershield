# EtherShield

Laboratoire de sécurité Ethereum : six vulnérabilités reproduites, auditées et corrigées, sur réseau local uniquement.

> **Périmètre.** Les contrats de `src/vulnerable/` sont volontairement défaillants. Ne les déployez jamais sur un réseau public. Aucune clé privée réelle ni aucun actif de valeur n'est utilisé ; le script de déploiement refuse toute chaîne autre que 31337 (Anvil).

| ID | Vulnérabilité | Contrat vulnérable | Contrat corrigé | Correction |
|---|---|---|---|---|
| ES-01 | Reentrancy | `VulnerableVault` | `SecureVault` | Checks-Effects-Interactions + `ReentrancyGuard` |
| ES-02 | Access Control | `VulnerableToken` | `SecureToken` | Rôles `AccessControl`, frais et offre bornés |
| ES-03 | tx.origin | `VulnerableWallet` | `SecureWallet` | `msg.sender` via `Ownable2Step` |
| ES-04 | Signature Replay | `VulnerableMultisig` | `SecureMultisig` | EIP-712 : nonce, expiration, domaine |
| ES-05 | Front-running / MEV | `VulnerableBounty` | `SecureBounty` | Commit-reveal lié à `msg.sender` |
| ES-06 | Denial of Service | `VulnerableAuction` | `SecureAuction` | Pull payment |

## Installation

Linux, macOS ou WSL sous Windows.

```bash
curl -L https://foundry.paradigm.xyz | bash && foundryup
pip install slither-analyzer
forge build        # télécharge solc 0.8.28 la première fois : à faire AVANT la soutenance
```

Les bibliothèques sont incluses dans `lib/` : OpenZeppelin Contracts 5.6.1 et forge-std 1.9.7.
Projet validé avec Foundry 1.7.1, solc 0.8.28 et Slither 0.11.6.

## Reproduire

| Commande | Résultat attendu |
|---|---|
| `forge test` | 36 tests réussis |
| `make exploits` | 7 tests réussis : les six failles sont reproduites |
| `make before` | **6 échecs voulus** : propriétés de sécurité sur les contrats vulnérables |
| `make regression` | 29 tests réussis sur les contrats corrigés et les fondamentaux |
| `make audit` | 26 résultats Slither, classés dans `docs/RAPPORT_AUDIT.md` |

Démonstration en direct, dans deux terminaux :

```bash
anvil                         # terminal 1
make deploy                   # terminal 2 : déploie les 12 contrats
make demo                     # terminal 2 : démo guidée, Entrée pour avancer
./script/demo.sh --auto       # répétition sans pause
```

## Organisation

```
src/fundamentals/   M1  EVM, storage, événements, payable
src/vulnerable/     M2  contrats volontairement vulnérables
test/exploits/      M3  reproduction des failles
test_before/        M3  propriétés qui échouent avant correction
docs/               M4  sortie Slither et rapport d'audit
src/secure/         M5  contrats corrigés
test/regression/    M5  mêmes scénarios, désormais bloqués
test/fuzz/          M5  6 propriétés, 1 000 cas chacune
test/invariant/     M5  3 invariants, 256 séquences de 50 appels
script/             déploiement local et démonstration
```

## Publier le dépôt

```bash
git init -b main && git add . && git commit -m "EtherShield"
```
