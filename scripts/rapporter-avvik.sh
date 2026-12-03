#!/usr/bin/env bash
# Gjør avvik fra den nattlige innlastingen synlige for et menneske.
#
# Leser avviksfilen fra nattlig-innlasting.sh (Markdown, tom fil = ingen avvik). Filen har ett avsnitt per
# kontroll som fant noe, med overskriften «### Navn på kontrollen (antall)». Skriptet
#   - skriver en oppsummering på siden for kjøringen i GitHub Actions,
#   - lager én issue per kontroll, «Avvik: Navn på kontrollen», med etiketten «avvik» og tildelt
#     repo-eieren (som da får varsel),
#   - oppdaterer og kommenterer en issue bare når avvikene i den kontrollen har endret seg siden sist
#     (ingen e-post hver natt for det samme),
#   - lukker issuen for en kontroll som ikke lenger finner noe,
#   - lar issuen stå når kontrollen feilet (markøren «<!-- kontroll-feilet: Navn -->» fra nattlig-innlasting.sh),
#     og viser det som en advarsel.
# En ny kontroll i nattlig-innlasting.sh får dermed sin egen issue uten endringer her.
# Finnes ikke filen, ble innlastingen hoppet over, og ingenting gjøres.
#
# Bruk:  scripts/rapporter-avvik.sh avvik.md
# Miljøvariabler:
#   GH_TOKEN       token med issues: write (i workflowen: github.token)
#   TORRKJORING    1 = vis hva som ville blitt gjort, uten å røre GitHub (for testing)
#   GITHUB_*       settes av GitHub Actions
set -euo pipefail

FIL="${1:?Bruk: rapporter-avvik.sh avviksfil}"
TORRKJORING="${TORRKJORING:-0}"
ETIKETT="avvik"
PREFIKS="Avvik: "
GAMMEL_TITTEL="Avvik i Grep-dataene" # samleissuen fra før 2026-12-03, lukkes ved første kjøring
KJORING="${GITHUB_SERVER_URL:-https://github.com}/${GITHUB_REPOSITORY:-lokal}/actions/runs/${GITHUB_RUN_ID:-0}"
SAMMENDRAG="${GITHUB_STEP_SUMMARY:-/dev/null}"

if [ ! -f "$FIL" ]; then
  echo "Ingen avviksfil. Innlastingen ble hoppet over, så det er ingenting å rapportere."
  exit 0
fi

gh_() {  # kjører gh, eller viser kommandoen ved tørrkjøring
  if [ "$TORRKJORING" = "1" ]; then echo "[tørrkjøring] gh $*" >&2; else gh "$@"; fi
}

MAPPE="$(mktemp -d)"
trap 'rm -rf "$MAPPE"' EXIT

# Del avviksfilen i ett avsnitt per kontroll: avsnitt-1.md, avsnitt-2.md, ...
awk -v mappe="$MAPPE" '
  /^<!-- kontroll-feilet: / { next }
  /^### / { n++ }
  n > 0   { print > (mappe "/avsnitt-" n ".md") }
' "$FIL"

# Kontroller som feilet: issuene deres skal verken oppdateres eller lukkes
sed -n 's/^<!-- kontroll-feilet: \(.*\) -->$/\1/p' "$FIL" > "$MAPPE/feilet.txt"
sed "s/^/$PREFIKS/" "$MAPPE/feilet.txt" > "$MAPPE/feilet-titler.txt"
HAR_AVVIK=0
grep -q '^### ' "$FIL" && HAR_AVVIK=1

# Åpne avviksissues: «nummer<TAB>tittel» per linje. Ved tørrkjøring leses de også (det endrer ingenting),
# hvis gh er logget inn, slik at det går an å se hva som ville blitt oppdatert og lukket.
if [ "$TORRKJORING" = "1" ] && ! gh auth status >/dev/null 2>&1; then
  : > "$MAPPE/apne.tsv"
else
  if [ "$TORRKJORING" != "1" ]; then
    gh label create "$ETIKETT" --color d93f0b \
      --description "Avvik i Grep-dataene fra den nattlige innlastingen" --force >/dev/null
  fi
  gh issue list --state open --label "$ETIKETT" --limit 200 --json number,title \
    --jq '.[] | "\(.number)\t\(.title)"' > "$MAPPE/apne.tsv"
fi

if [ -s "$MAPPE/feilet.txt" ]; then
  { echo "## Kontroller som feilet"; echo; sed 's/^/- /' "$MAPPE/feilet.txt"; echo
    echo "Issuene for disse er ikke endret."; echo; } >> "$SAMMENDRAG"
fi
if [ "$HAR_AVVIK" = 1 ]; then
  { echo "## Avvik i Grep-dataene"; echo; grep -v '^<!-- kontroll-feilet: ' "$FIL"; } >> "$SAMMENDRAG"
  echo "::warning title=Avvik i Grep-dataene::Innlastingen fant avvik i dataene. Se issuene med etiketten «$ETIKETT» og sammendraget for kjøringen."
else
  { echo "## Avvik i Grep-dataene"; echo; echo "Ingen avvik."; } >> "$SAMMENDRAG"
fi

: > "$MAPPE/funnet.txt"
for AVSNITT in "$MAPPE"/avsnitt-*.md; do
  [ -e "$AVSNITT" ] || break
  # «### Navn på kontrollen (14)» -> «Navn på kontrollen». Antallet holdes utenfor tittelen, så den er stabil.
  NAVN=$(head -n 1 "$AVSNITT" | sed -E 's/^### //; s/ \([0-9]+\)$//')
  TITTEL="$PREFIKS$NAVN"
  echo "$TITTEL" >> "$MAPPE/funnet.txt"

  # Beskrivelsen inneholder ikke lenke til kjøringen, slik at den er lik fra natt til natt når avvikene er like
  BESKRIVELSE="$MAPPE/beskrivelse.md"
  {
    echo "Den nattlige innlastingen til Grep-sandkassen fant data som bør sjekkes i Grep."
    echo "Innlastingen er ikke stoppet. Issuen oppdateres når avvikene endrer seg, og lukkes når alt er rettet."
    echo
    sed -e :a -e '/^\n*$/{$d;N;ba' -e '}' "$AVSNITT"   # uten tomme linjer til slutt
  } > "$BESKRIVELSE"

  NR=$(awk -F'\t' -v t="$TITTEL" '$2 == t { print $1; exit }' "$MAPPE/apne.tsv")
  if [ -z "$NR" ]; then
    echo "Oppretter issuen «$TITTEL»."
    gh_ issue create --title "$TITTEL" --body-file "$BESKRIVELSE" --label "$ETIKETT" \
      --assignee "${GITHUB_REPOSITORY_OWNER:-@me}"
  elif [ "$(gh issue view "$NR" --json body --jq .body | tr -d '\r')" != "$(cat "$BESKRIVELSE")" ]; then
    echo "Avvikene i «$NAVN» har endret seg. Oppdaterer og kommenterer issue #$NR."
    gh_ issue edit "$NR" --body-file "$BESKRIVELSE"
    { echo "Avvikene har endret seg i [kjøringen]($KJORING):"; echo; cat "$AVSNITT"; } > "$MAPPE/kommentar.md"
    gh_ issue comment "$NR" --body-file "$MAPPE/kommentar.md"
  else
    echo "Avvikene i «$NAVN» er de samme som i issue #$NR. Ingen ny kommentar."
  fi
  if [ "$TORRKJORING" = "1" ]; then echo "--- $TITTEL ---"; cat "$BESKRIVELSE"; echo; fi
done

# Kontroller som ikke lenger finner noe
while IFS=$'\t' read -r NR TITTEL; do
  [ -n "$NR" ] || continue
  if grep -Fxq "$TITTEL" "$MAPPE/feilet-titler.txt"; then
    echo "Kontrollen «${TITTEL#"$PREFIKS"}» feilet. Lar issue #$NR stå."
  elif ! grep -Fxq "$TITTEL" "$MAPPE/funnet.txt"; then
    echo "Ingen avvik lenger i «${TITTEL#"$PREFIKS"}». Lukker issue #$NR."
    gh_ issue close "$NR" --comment "Ingen avvik i [kjøringen]($KJORING). Lukker."
  fi
done < "$MAPPE/apne.tsv"

# Samleissuen fra før er erstattet av én issue per kontroll
if [ "$TORRKJORING" != "1" ]; then
  for NR in $(gh issue list --state open --limit 100 --json number,title \
                --jq ".[] | select(.title == \"$GAMMEL_TITTEL\") | .number"); do
    echo "Lukker samleissuen #$NR. Avvikene står nå i én issue per kontroll."
    gh issue close "$NR" --comment "Avvikene er delt opp i én issue per kontroll, med etiketten «$ETIKETT»."
  done
fi

[ "$HAR_AVVIK" = 1 ] || echo "Ingen avvik."
