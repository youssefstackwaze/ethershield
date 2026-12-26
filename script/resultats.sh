#!/usr/bin/env bash
# Résumé simple des tests : une ligne par faille. Anvil n'est pas nécessaire.
set -uo pipefail
cd "$(dirname "$0")/.."
ROUGE='\033[1;31m'; VERT='\033[1;32m'; FIN='\033[0m'

forge build >/dev/null 2>&1 || { echo "Erreur de compilation : lancez 'forge build'."; exit 1; }
AVANT=$(forge test --match-path 'test/exploits/*' 2>&1)
APRES=$(forge test --no-match-path 'test/exploits/*' 2>&1)

compte() { grep -cE "^\[$2.*$3" <<<"$1" || true; } # compte <sortie> <PASS|FAIL> <motif>
valide() { [ "$(compte "$1" PASS "$2")" -gt 0 ] && [ "$(compte "$1" FAIL "$2")" -eq 0 ]; }

ERREUR=0
printf '\n%-25s %-20s %s\n' "FAILLE" "AVANT CORRECTION" "APRES CORRECTION"
echo "------------------------------------------------------------------"
while IFS='|' read -r id nom; do
  if valide "$AVANT" "test_${id}_"; then a="${ROUGE}attaque réussie     ${FIN}"; else a="à vérifier          "; ERREUR=1; fi
  if valide "$APRES" "test_${id}_"; then b="${VERT}attaque bloquée${FIN}"; else b="${ROUGE}à vérifier${FIN}"; ERREUR=1; fi
  printf "%-25s $a $b\n" "$nom"
done <<'L'
ES01|1. Reentrancy
ES02|2. Access Control
ES03|3. tx.origin
ES04|4. Signature Replay
ES05|5. Front-running
ES06|6. Denial of Service
L

TOUT="$AVANT"$'\n'"$APRES"
OK=$(grep -E '^\[PASS' <<<"$TOUT" | sort -u | wc -l)
KO=$(grep -E '^\[FAIL' <<<"$TOUT" | sort -u | wc -l)
[ "$KO" -eq 0 ] || ERREUR=1
echo "------------------------------------------------------------------"
if [ "$ERREUR" -eq 0 ]; then
  printf "${VERT}Total : %s tests réussis, 0 échec${FIN}\n\n" "$OK"
else
  printf "${ROUGE}Total : %s réussis, %s échec(s). Détail : forge test${FIN}\n\n" "$OK" "$KO"
fi
exit "$ERREUR"
