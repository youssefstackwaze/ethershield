#!/usr/bin/env bash
# Démo courte EtherShield : reentrancy (ES-01) seulement, sur Anvil uniquement.
#   ./script/demo.sh            avec pauses (Entrée pour avancer)
#   ./script/demo.sh --auto     sans pause (répétition)
# Prérequis : `anvil` lancé dans un autre terminal.
set -euo pipefail
cd "$(dirname "$0")/.."
RPC=${RPC:-http://127.0.0.1:8545}
AUTO=${1:-}

ROUGE='\033[1;31m'; VERT='\033[1;32m'; BLEU='\033[1;36m'; FIN='\033[0m'
pause() { [ "$AUTO" = "--auto" ] || read -rp $'\n[Entrée pour continuer] '; }
titre() { printf "\n${BLEU}=== %s ===${FIN}\n" "$*"; }
solde() { cast balance --ether "$1" --rpc-url "$RPC" | sed -E 's/\.?0+$//; s/^$/0/'; }

[ "$(cast chain-id --rpc-url "$RPC" 2>/dev/null || true)" = "31337" ] || {
  echo "Anvil ne répond pas sur $RPC. Lancez 'anvil' dans un autre terminal."; exit 1; }

# Comptes de test déverrouillés par Anvil : aucune clé privée ici.
COMPTES=()
while IFS= read -r a; do COMPTES+=("$a"); done < <(cast rpc eth_accounts --rpc-url "$RPC" | grep -oE '0x[0-9a-fA-F]{40}')
DEPLOYEUR=${COMPTES[0]}; ALICE=${COMPTES[1]}; MALLORY=${COMPTES[2]}

envoyer() { # envoyer <compte> <arguments de cast send...>
  local compte=$1; shift
  cast send --rpc-url "$RPC" --unlocked --from "$compte" "$@"
}
deployer() { # deployer <chemin:Contrat> [options...]
  local contrat=$1; shift
  forge create "$contrat" --rpc-url "$RPC" --unlocked --from "$DEPLOYEUR" --broadcast "$@" | awk '/Deployed to/ {print $3}'
}

attaquer() { # attaquer <chemin:Contrat>
  local vault voleur
  vault=$(deployer "$1")
  voleur=$(deployer test/helpers/LabActors.sol:ReentrantDepositor --constructor-args "$vault")
  envoyer "$ALICE" "$vault" "deposit()" --value 10ether >/dev/null
  echo "Alice dépose 10 ETH dans le vault."
  echo "Avant : vault = $(solde "$vault") ETH, attaquant = $(solde "$voleur") ETH"
  echo "Mallory attaque avec 1 ETH..."
  # gas-limit explicite : la transaction est minée même si elle échoue
  envoyer "$MALLORY" "$voleur" "run()" --value 1ether --gas-limit 2000000 >/dev/null 2>&1 || true
  echo "Après : vault = $(solde "$vault") ETH, attaquant = $(solde "$voleur") ETH"
  if [ "$(solde "$vault")" = "0" ]; then
    printf "${ROUGE}Attaque RÉUSSIE : le vault est vide.${FIN}\n"
  else
    printf "${VERT}Attaque BLOQUÉE : l'argent d'Alice est toujours là.${FIN}\n"
  fi
}

retrait() { sed -n '/function withdrawAll/,/^    }/p' "$1"; }
resultat() { grep -E '^\[(PASS|FAIL)' | awk '!vu[$0]++' || true; }

titre "1/4  L'attaque sur le contrat vulnérable"
attaquer src/vulnerable/Reentrancy.sol:VulnerableVault
pause

titre "2/4  La correction (fonction withdrawAll)"
echo "Avant : le contrat envoie l'argent, puis met le solde à zéro."
echo "Après : il met le solde à zéro, puis envoie l'argent."
echo "En plus, nonReentrant interdit de rappeler la fonction pendant le retrait."
echo "Rouge (-) = ancien code, vert (+) = nouveau code."
echo
diff --color=always -U 20 <(retrait src/vulnerable/Reentrancy.sol) <(retrait src/secure/SecureVault.sol) | tail -n +4 || true
pause

titre "3/4  La même attaque sur le contrat corrigé"
attaquer src/secure/SecureVault.sol:SecureVault
pause

titre "4/4  Le test ES-01, avant et après"
echo "AVANT la correction : FAIL est normal, il prouve que la faille existe."
FOUNDRY_PROFILE=before forge test --match-test test_ES01_VaultResteSolvable 2>&1 | resultat || true
pause
echo "APRÈS la correction : PASS, l'attaque est bloquée."
forge test --match-test test_ES01_ReentrancyBloquee 2>&1 | resultat || true

printf "\n${VERT}Fin de la démo.${FIN}\n"
