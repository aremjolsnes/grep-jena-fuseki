#!/usr/bin/env bash
# Nattlig innlasting av Grep-data til Fuseki-sandkassen.
#
# Grafstruktur (Fuseki kjører med tdb2:unionDefaultGraph, så spørringer uten GRAPH ser alt):
#   urn:graph:grep         rådata fra dumpen (erstattes i sin helhet hver gang)
#   urn:graph:ontologi     ontologi/grep.ttl + ontologi/udir.ttl + ontologi/case.ttl fra repoet
#   urn:graph:normalisert  resultatet av sparql/normalisering/*.ru (bygges på nytt hver gang)
#   urn:graph:utledet      resultatet av sparql/utledning/*.ru (bygges på nytt hver gang)
#   urn:graph:koblinger    koblinger til andre kunnskapsgrafer fra ontologi/koblinger/*.ttl (STYRK-08, NUS, ESCO-yrker)
#   urn:graph:meta         siste endrings-id og tidspunkt, og DCAT/VoID fra ontologi/datasett.ttl (skrives sist)
#   urn:graph:grep-ny      mellomgraf under innlasting; flyttes til urn:graph:grep med MOVE
#
# Miljøvariabler:
#   FUSEKI_URL, FUSEKI_USER, FUSEKI_PASSWORD   påkrevd
#   DATASET        datasettnavn (standard: ds)
#   TVING          1 = last inn selv om endrings-id er uendret (standard: 0)
#   NT_FIL         ferdig N-Triples-fil; hopper over nedlasting og konvertering (for testing)
#   RIOT           kommando for Jena RIOT (standard: riot)
#   PYTHON         Python 3 for scripts/sjekk-koblinger.py (standard: python3)
#   MIN_TRIPLER    røyktest: minste antall tripler i urn:graph:grep (standard: 1000000)
#   MIN_GYLDIGHET  røyktest: minste antall udir:Gyldighet i urn:graph:normalisert (standard: 36000)
#   AVVIK_FIL      skriv avvik i dataene som Markdown hit (tom fil = ingen avvik). Brukes av
#                  scripts/rapporter-avvik.sh. Filen skrives ikke når innlastingen hoppes over.
set -euo pipefail

: "${FUSEKI_URL:?FUSEKI_URL mangler}" "${FUSEKI_USER:?FUSEKI_USER mangler}" "${FUSEKI_PASSWORD:?FUSEKI_PASSWORD mangler}"
DATASET="${DATASET:-ds}"
TVING="${TVING:-0}"
NT_FIL="${NT_FIL:-}"
RIOT="${RIOT:-riot}"
MIN_TRIPLER="${MIN_TRIPLER:-1000000}"
MIN_GYLDIGHET="${MIN_GYLDIGHET:-36000}"
AVVIK_FIL="${AVVIK_FIL:-}"

REPO="$(cd "$(dirname "$0")/.." && pwd)"
ARBEID="$(mktemp -d)"
trap 'rm -rf "$ARBEID"' EXIT

BASE="${FUSEKI_URL%/}"
QUERY="$BASE/$DATASET/query"
UPDATE="$BASE/$DATASET/update"
GSP="$BASE/$DATASET/data"
AUTH=(-u "$FUSEKI_USER:$FUSEKI_PASSWORD")
# Nye forsøk ved forbigående feil (tidsavbrudd, 5xx). Fly-proxyen har gitt 502 midt i en PUT (2026-11-06).
# Trygt fordi alle kallene kan gjentas: PUT erstatter grafen, og reglene gir samme resultat to ganger.
RETRY=(--retry 3 --retry-delay 15 --retry-connrefused)
# Nedlasting fra Udir: avbryt hvis den står (under 10 kB/s i 60 s) eller tar over 10 min, og prøv på nytt.
# 03.12.2026 hang nedlastingen av dumpen i over en time uten grense og blokkerte køen.
NEDLASTING=(--speed-limit 10000 --speed-time 60 --max-time 600)

G_GREP="urn:graph:grep"
G_GREP_NY="urn:graph:grep-ny"   # mellomgraf under innlasting (se steg 4)
G_ONTOLOGI="urn:graph:ontologi"
G_NORM="urn:graph:normalisert"
G_UTLEDET="urn:graph:utledet"
G_KOBLINGER="urn:graph:koblinger"
G_META="urn:graph:meta"
META="https://grep.udir.no/meta"
SCHEMA="https://grep.udir.no/schema"

logg() { echo "[$(date -u +%H:%M:%S)] $*"; }

# Første verdi i første rad av et SELECT-svar (CSV), tom streng hvis ingen treff
sporr() {
  curl -sS "${RETRY[@]}" --fail-with-body -H 'Accept: text/csv' --data-urlencode "query=$1" "$QUERY" \
    | tr -d '\r' | sed -n '2p' | cut -d, -f1
}

oppdater() {
  curl -sS "${RETRY[@]}" --fail-with-body "${AUTH[@]}" --data-urlencode "update=$1" "$UPDATE" > /dev/null
}

# Erstatter (PUT) eller legger til (POST) innhold i en named graph
last_graf() {  # metode graf filtype fil
  curl -sS "${RETRY[@]}" --fail-with-body "${AUTH[@]}" -X "$1" -H "Content-Type: $3" \
       --data-binary "@$4" "$GSP?graph=$2" > /dev/null
}

tell_graf() { sporr "SELECT (COUNT(*) AS ?n) WHERE { GRAPH <$1> { ?s ?p ?o } }"; }

# Kjører alle .ru-filer i en mappe i alfabetisk rekkefølge
kjor_regler() {  # mappe
  local f t0
  for f in "$1"/*.ru; do
    t0=$(date +%s)
    curl -sS "${RETRY[@]}" --fail-with-body "${AUTH[@]}" -H 'Content-Type: application/sparql-update' \
         --data-binary "@$f" "$UPDATE" > /dev/null
    logg "  ${f#"$REPO"/}: $(( $(date +%s) - t0 )) s"
  done
}

# Skriver ut alle rader i et SELECT-svar (CSV) uten overskrift
sporr_alle() {
  curl -sS "${RETRY[@]}" --fail-with-body -H 'Accept: text/csv' --data-urlencode "query=$1" "$QUERY" | tr -d '\r' | sed '1d'
}

# 1. Sørg for at Fuseki er våken (Fly stopper maskinen ved inaktivitet)
logg "Vekker Fuseki ..."
for i in $(seq 1 30); do
  curl -s -o /dev/null --fail "$BASE/\$/ping" && break
  [ "$i" = 30 ] && { echo "Fuseki svarer ikke"; exit 1; }
  sleep 5
done

# 2. Sammenlign siste endrings-id hos Udir med den lagrede
last_ned_dump() {
  [ -f "$ARBEID/dump.zip" ] && return 0
  logg "Laster ned JSON-LD-dump ..."
  curl -sS "${RETRY[@]}" "${NEDLASTING[@]}" --fail -L "https://data.udir.no/kl06/v201906/dump/jsonld" -o "$ARBEID/dump.zip"
}
ENDRINGER=$(curl -sS "${RETRY[@]}" --max-time 60 --fail "https://data.udir.no/kl06/v201906/endringer?antall=1")
SISTE_ID=$(printf '%s' "$ENDRINGER" | grep -oE '"endrings-id":\s*"[^"]+"' | head -n 1 | cut -d'"' -f4 || true)
# Udirs tidspunkt for siste endring, i norsk lokal tid uten tidssone (slik API-et gir det).
# Brøkdelen av sekundet kuttes. Tomt hvis API-et ikke ga noe gyldig.
UDIR_TIDSPUNKT=$(printf '%s' "$ENDRINGER" | grep -oE '"tidspunkt":\s*"[^"]+"' | head -n 1 | cut -d'"' -f4 | cut -d. -f1 || true)
if ! printf '%s' "$UDIR_TIDSPUNKT" | grep -qE '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}$'; then
  UDIR_TIDSPUNKT=""
fi
if [ -z "$SISTE_ID" ]; then
  # Endrings-API-et har svart med en tom liste ([], 2026-11-07). Uten reserve døde skriptet
  # stille her. Dumpen har verken ETag eller Last-Modified, så sjekksummen brukes som id.
  echo "::warning::Endrings-API-et hos Udir ga ingen endrings-id (svar: ${ENDRINGER:0:100}). Bruker sjekksummen til dumpen i stedet."
  if [ -z "$NT_FIL" ]; then
    last_ned_dump
    SISTE_ID="sha256:$(sha256sum "$ARBEID/dump.zip" | cut -c1-64)"
  else
    SISTE_ID="lokal:$(basename "$NT_FIL")"
  fi
fi
LAGRET_ID=$(sporr "SELECT ?id WHERE { GRAPH <$G_META> { <$META> <$SCHEMA/last-id> ?id } }" || true)
logg "Siste endrings-id hos Udir: $SISTE_ID"
logg "Lagret endrings-id:         ${LAGRET_ID:-(ingen)}"
if [ "$SISTE_ID" = "$LAGRET_ID" ] && [ "$TVING" != "1" ]; then
  logg "Ingen nye endringer. Avslutter."
  exit 0
fi

# 3. Last ned dumpen og konverter til N-Triples (med mindre NT_FIL er gitt)
if [ -z "$NT_FIL" ]; then
  last_ned_dump
  unzip -q "$ARBEID/dump.zip" -d "$ARBEID/dump"
  logg "Konverterer til N-Triples ..."
  find "$ARBEID/dump" -name '*.jsonld' -print0 | xargs -0 $RIOT --output=nt > "$ARBEID/grep.nt"
  NT_FIL="$ARBEID/grep.nt"
fi
logg "N-Triples: $(wc -l < "$NT_FIL") linjer"

# 4. Rådata: last opp til en tom mellomgraf, og bytt den inn med MOVE.
#    En PUT rett til urn:graph:grep stopper opp: Fuseki leser den første bufferen og sletter
#    så den gamle grafen (1,2 mill. tripler) før den leser mer. På en nystartet maskin tar det
#    over 30 s, og da bryter Fly-proxyen forbindelsen (502, 2026-11-07). Mot en tom graf er det
#    ingenting å slette, og slettingen skjer i stedet i MOVE, et kall uten innhold å sende.
logg "Laster rådata til <$G_GREP_NY> ..."
oppdater "DROP SILENT GRAPH <$G_GREP_NY>"
last_graf PUT "$G_GREP_NY" application/n-triples "$NT_FIL"
N_NY=$(tell_graf "$G_GREP_NY")
logg "<$G_GREP_NY>: $N_NY tripler"
# Mellomgrafen er synlig i union default graph, så den skal ikke bli liggende hvis noe feiler
rydd_ny() { oppdater "DROP SILENT GRAPH <$G_GREP_NY>" || true; }
if [ "${N_NY:-0}" -lt "$MIN_TRIPLER" ]; then
  echo "FEIL: <$G_GREP_NY> har bare ${N_NY:-0} tripler (minst $MIN_TRIPLER). <$G_GREP> er ikke rørt." >&2
  rydd_ny
  exit 1
fi
logg "Bytter inn <$G_GREP> ..."
t0=$(date +%s)
# Ikke RETRY her: kjøres MOVE to ganger, er mellomgrafen tom andre gang og ville tømt urn:graph:grep.
if ! curl -sS --fail-with-body "${AUTH[@]}" --data-urlencode "update=MOVE <$G_GREP_NY> TO <$G_GREP>" "$UPDATE" > /dev/null; then
  # MOVE er én transaksjon: grafen er enten uendret eller helt byttet (fikk bare proxyen 502,
  # kan Fuseki ha fullført). Meta er ikke skrevet, så neste kjøring laster uansett på nytt.
  echo "FEIL: MOVE feilet." >&2
  rydd_ny
  exit 1
fi
logg "  MOVE: $(( $(date +%s) - t0 )) s"

# 5. Ontologi fra repoet
logg "Laster ontologi til <$G_ONTOLOGI> ..."
last_graf PUT  "$G_ONTOLOGI" text/turtle "$REPO/ontologi/grep.ttl"
last_graf POST "$G_ONTOLOGI" text/turtle "$REPO/ontologi/udir.ttl"
last_graf POST "$G_ONTOLOGI" text/turtle "$REPO/ontologi/case.ttl"   # Grep i CASE-format (docs/koblinger/case.md)

# 5b. Koblinger til andre kunnskapsgrafer (idé 4 i docs/ideer.md). styrk.ttl lages av scripts/lag-styrk-ttl.py.
# Tømmes først med DROP og fylles så med POST, ikke PUT: grafen er stor (340 000 tripler), og en PUT sletter den gamle
# før Fuseki leser resten av innholdet. Etter en treg MOVE tok det over 30 s, og Fly-proxyen brøt forbindelsen (502,
# 2026-12-03), samme sak som for rådataene over.
logg "Laster koblinger til <$G_KOBLINGER> ..."
oppdater "DROP SILENT GRAPH <$G_KOBLINGER>"
last_graf POST "$G_KOBLINGER" text/turtle "$REPO/ontologi/koblinger/styrk.ttl"
last_graf POST "$G_KOBLINGER" text/turtle "$REPO/ontologi/koblinger/nus.ttl"   # lages av scripts/lag-nus-ttl.py
last_graf POST "$G_KOBLINGER" text/turtle "$REPO/ontologi/koblinger/esco-yrker.ttl"   # lages av scripts/lag-esco-ttl.py
last_graf POST "$G_KOBLINGER" text/turtle "$REPO/ontologi/koblinger/esco-ferdigheter.ttl"   # scripts/lag-esco-ferdigheter-ttl.py
last_graf POST "$G_KOBLINGER" text/turtle "$REPO/ontologi/koblinger/km-esco.ttl"   # scripts/lag-km-esco-ttl.py (SSSOM)

# 6. Rydd bort data i den lagrede default graph (før B2 lå rådata der).
#    Med unionDefaultGraph er den usynlig for spørringer; DROP DEFAULT rører ikke named graphs.
oppdater "DROP SILENT DEFAULT"

# 7. Normalisering (fase 2): urn:graph:normalisert bygges på nytt, og datoer og tall
#    gjøres om til riktige datatyper direkte i urn:graph:grep (B4)
logg "Normaliserer ..."
oppdater "DROP SILENT GRAPH <$G_NORM>"
kjor_regler "$REPO/sparql/normalisering"

# 7b. Utledning (fase 3): typer og egenskaper fra ontologien, i urn:graph:utledet.
#     Kjøres etter normaliseringen, slik at også udir:Gyldighet-ressursene er med.
logg "Utleder ..."
oppdater "DROP SILENT GRAPH <$G_UTLEDET>"
kjor_regler "$REPO/sparql/utledning"

# 8. Røyktest og kontroller
N_GREP=$(tell_graf "$G_GREP")
N_ONT=$(tell_graf "$G_ONTOLOGI")
N_NORM=$(tell_graf "$G_NORM")
N_UTLEDET=$(tell_graf "$G_UTLEDET")
N_KOBLINGER=$(tell_graf "$G_KOBLINGER")
# STYRK-08: programområder med yrkesklassifisering
N_STYRK=$(sporr "PREFIX udir: <http://psi.udir.no/ontologi/>
  SELECT (COUNT(*) AS ?n) WHERE { GRAPH <$G_KOBLINGER> { ?p udir:yrkesklassifisering ?k } }")
# NUS: programområder med utdanningsklassifisering
N_NUS=$(sporr "PREFIX udir: <http://psi.udir.no/ontologi/>
  SELECT (COUNT(*) AS ?n) WHERE { GRAPH <$G_KOBLINGER> { ?p udir:utdanningsklassifisering ?k } }")
# ESCO: yrker under ISCO-gruppene programområdene er koblet til
N_ESCO=$(sporr "SELECT (COUNT(*) AS ?n) WHERE { GRAPH <$G_KOBLINGER> { ?y a <http://data.europa.eu/esco/model#Occupation> } }")
N_ESCO_FERD=$(sporr "SELECT (COUNT(*) AS ?n) WHERE { GRAPH <$G_KOBLINGER> { ?f a <http://data.europa.eu/esco/model#Skill> } }")
N_KM_ESCO=$(sporr "SELECT (COUNT(*) AS ?n) WHERE { GRAPH <$G_KOBLINGER> { ?m a <https://w3id.org/sssom/Mapping> } }")
# R1: kompetansemål i LK20 skal ha typen fra Udirs ontologi
N_KM_TYPE=$(sporr "PREFIX u: <http://psi.udir.no/ontologi/kl06/>
  SELECT (COUNT(*) AS ?n) WHERE { GRAPH <$G_UTLEDET> { ?s a u:Kompetansemaal_lk20 } }")
# Fase 4: overbegrepene i ontologi/udir.ttl (på tvers av LK06 og LK20)
N_OVERBEGREP=$(sporr_alle "PREFIX udir: <http://psi.udir.no/ontologi/>
  SELECT ?k (COUNT(*) AS ?n) WHERE { GRAPH <$G_UTLEDET> { ?s a ?k
    VALUES ?k { udir:Laereplan udir:Kompetansemaal udir:Kompetansemaalsett } } } GROUP BY ?k ORDER BY ?k" \
  | sed 's#http://psi.udir.no/ontologi/#udir:#' | tr '\n' ' ')
# R3: revisjonstilhørighet, og ingen ressurs i begge revisjonene
N_REVISJON=$(sporr_alle "PREFIX udir: <http://psi.udir.no/ontologi/>
  SELECT ?r (COUNT(*) AS ?n) WHERE { GRAPH <$G_UTLEDET> { ?s udir:revisjon ?r } } GROUP BY ?r ORDER BY ?r" \
  | sed 's#http://psi.udir.no/ontologi/#udir:#' | tr '\n' ' ')
N_TO_REVISJONER=$(sporr "PREFIX udir: <http://psi.udir.no/ontologi/>
  SELECT (COUNT(DISTINCT ?s) AS ?n) WHERE { GRAPH <$G_UTLEDET> { ?s udir:revisjon udir:LK06 , udir:LK20 } }")
# R4: SKOS-begreper per begrepssystem, og fagområder uten fagkategori (skal være 0)
N_SKOS=$(sporr_alle "PREFIX skos: <http://www.w3.org/2004/02/skos/core#>
  SELECT ?ks (COUNT(*) AS ?n) WHERE { GRAPH <$G_UTLEDET> { ?s a skos:Concept ; skos:inScheme ?ks } }
  GROUP BY ?ks ORDER BY ?ks" \
  | sed 's#http://psi.udir.no/ontologi/#udir:#' | tr '\n' ' ')
N_FAGOMR_UTEN_KATEGORI=$(sporr "PREFIX skos: <http://www.w3.org/2004/02/skos/core#>
  PREFIX udir: <http://psi.udir.no/ontologi/> PREFIX u: <http://psi.udir.no/ontologi/kl06/>
  SELECT (COUNT(*) AS ?n) WHERE { GRAPH <$G_GREP> { ?fo a u:fagomraade }
    FILTER NOT EXISTS { GRAPH <$G_UTLEDET> { ?fo skos:broader ?fk . ?fk skos:inScheme udir:Fagkategorier } } }")
# R5: alle språk skal ha kobling til EUs språktabell
N_SPRAAK_UTEN_EU=$(sporr "PREFIX skos: <http://www.w3.org/2004/02/skos/core#> PREFIX u: <http://psi.udir.no/ontologi/kl06/>
  SELECT (COUNT(*) AS ?n) WHERE { GRAPH <$G_GREP> { ?s a u:spraak }
    FILTER NOT EXISTS { GRAPH <$G_UTLEDET> { ?s skos:exactMatch ?eu
      FILTER(STRSTARTS(STR(?eu), \"http://publications.europa.eu/resource/authority/language/\")) } } }")
# N5: læreplaner og alt som hører til dem, skal ha udir:bokmaalTittel og udir:nynorskTittel
N_UTEN_BOKMAALTITTEL=$(sporr "PREFIX u: <http://psi.udir.no/ontologi/kl06/> PREFIX udir: <http://psi.udir.no/ontologi/>
  SELECT (COUNT(DISTINCT ?s) AS ?n) WHERE {
    GRAPH <$G_GREP> { { ?s a u:laereplan } UNION { ?s a u:laereplan_lk20 } UNION { ?s u:tilhoerer-laereplan ?lp } ?s u:tittel ?x }
    FILTER(NOT EXISTS { GRAPH <$G_NORM> { ?s udir:bokmaalTittel ?t } }
        || NOT EXISTS { GRAPH <$G_NORM> { ?s udir:nynorskTittel ?t } }) }")
# Dublin Core (fase 4 steg 5): relasjonene fra Grep-egenskapene via R2
N_DCTERMS=$(sporr_alle "SELECT ?p (COUNT(*) AS ?n) WHERE { GRAPH <$G_UTLEDET> { ?s ?p ?o
    FILTER(STRSTARTS(STR(?p), \"http://purl.org/dc/terms/\")) } } GROUP BY ?p ORDER BY ?p" \
  | sed 's#http://purl.org/dc/terms/#dcterms:#' | tr '\n' ' ')
# schema.org (fase 4 steg 6): udir:gyldigFra/gyldigTil som schema:validFrom/validThrough via R2
N_SCHEMA=$(sporr_alle "SELECT ?p (COUNT(*) AS ?n) WHERE { GRAPH <$G_UTLEDET> { ?s ?p ?o
    FILTER(STRSTARTS(STR(?p), \"https://schema.org/\")) } } GROUP BY ?p ORDER BY ?p" \
  | sed 's#https://schema.org/#schema:#' | tr '\n' ' ')
N_GYLDIGHET=$(sporr "PREFIX udir: <http://psi.udir.no/ontologi/>
  SELECT (COUNT(*) AS ?n) WHERE { GRAPH <$G_NORM> { ?g a udir:Gyldighet } }")
# N4: alle fagkoder skal ha en gyldighetsperiode (eventuelt 1970-01-01–2100-12-31)
N_FAGKODER_UTEN_PERIODE=$(sporr "PREFIX u: <http://psi.udir.no/ontologi/kl06/> PREFIX udir: <http://psi.udir.no/ontologi/>
  SELECT (COUNT(*) AS ?n) WHERE { GRAPH <$G_GREP> { ?fk a u:fagkode }
    FILTER NOT EXISTS { GRAPH <$G_NORM> { ?fk udir:gyldigFra ?fra ; udir:gyldigTil ?til } } }")
N_PERIODER=$(sporr_alle "PREFIX udir: <http://psi.udir.no/ontologi/>
  SELECT ?p (COUNT(*) AS ?n) WHERE { GRAPH <$G_NORM> { ?r ?p ?d
    VALUES ?p { udir:gyldigFra udir:undervisningFra udir:eksamenFra udir:startdato } } } GROUP BY ?p ORDER BY ?p" \
  | sed 's#http://psi.udir.no/ontologi/#udir:#' | tr '\n' ' ')
logg "Tripler: $G_GREP=$N_GREP, $G_ONTOLOGI=$N_ONT, $G_NORM=$N_NORM, $G_UTLEDET=$N_UTLEDET, $G_KOBLINGER=$N_KOBLINGER"
logg "Programområder med STYRK-08 (koblinger): $N_STYRK, med NUS: $N_NUS. ESCO-yrker: $N_ESCO, ESCO-ferdigheter: $N_ESCO_FERD, kompetansemål ↔ ESCO: $N_KM_ESCO"
logg "u:Kompetansemaal_lk20 (utledet): $N_KM_TYPE"
logg "Overbegreper (utledet): $N_OVERBEGREP"
logg "Revisjon (utledet): $N_REVISJON, i begge revisjonene: $N_TO_REVISJONER"
logg "SKOS-begreper (utledet): $N_SKOS, fagområder uten fagkategori: $N_FAGOMR_UTEN_KATEGORI"
logg "Språk uten kobling til EUs språktabell: $N_SPRAAK_UTEN_EU"
logg "Dublin Core (utledet): $N_DCTERMS"
logg "schema.org (utledet): $N_SCHEMA"
logg "Uten udir:bokmaalTittel eller udir:nynorskTittel (læreplaner og det som hører til dem): $N_UTEN_BOKMAALTITTEL"
logg "udir:Gyldighet: $N_GYLDIGHET, fagkoder uten periode: $N_FAGKODER_UTEN_PERIODE"
logg "Perioder: $N_PERIODER"

# Avvik i dataene: noe et menneske bør se på, men som ikke stopper innlastingen.
# Hvert funn logges og samles i $ARBEID/avvik.md, som scripts/rapporter-avvik.sh gjør om til en GitHub-issue.
: > "$ARBEID/avvik.md"
N_AVVIK=0
kort_iri() {
  sed -e 's#http://psi.udir.no/ontologi/kl06/#u:#g' -e 's#http://psi.udir.no/ontologi/#udir:#g' \
      -e 's#http://psi.udir.no/kl06/#d:#g' -e 's#http://www.w3.org/2001/XMLSchema\##xsd:#g'
}
# Kjører spørringen eller skriptet til en kontroll: avvik "..." "..." "..." "$(kontroll sporr_alle "...")".
# Kommandoerstatningen i argumentet stopper ikke skriptet når den feiler, og tom utdata ville sett ut som «ingen avvik».
# Feiler kommandoen, merkes det i stedet, og avvik() melder kontrollen som feilet (se under).
kontroll() { "$@" || : > "$ARBEID/kontroll-feilet"; }

avvik() {  # overskrift forklaring kolonner(kommaseparert) csv-rader
  local n skille
  # Kontrollen feilet: ikke «ingen avvik», men en advarsel og en markør i avviksfilen, slik at
  # scripts/rapporter-avvik.sh lar issuen for kontrollen stå til den virker igjen.
  if [ -f "$ARBEID/kontroll-feilet" ]; then
    rm -f "$ARBEID/kontroll-feilet"
    logg "$1: kontrollen feilet"
    echo "::warning title=Kontroll feilet::$1. Issuen for kontrollen blir stående til den virker igjen."
    printf '<!-- kontroll-feilet: %s -->\n' "$1" >> "$ARBEID/avvik.md"
    return 0
  fi
  n=$(printf '%s' "$4" | grep -c . || true)
  logg "$1: $n"
  printf '%s\n' "$4" | sed '/^$/d; s/^/    /'
  [ "$n" -eq 0 ] && return 0
  N_AVVIK=$((N_AVVIK + n))
  skille=$(printf '%s' "$3" | sed 's/[^,]*/---/g')   # "A,B,C" -> "---,---,---"
  {
    printf '### %s (%s)\n\n%s\n\n' "$1" "$n" "$2"
    printf '%s\n%s\n' "$3" "$skille" | sed 's/,/ | /g; s/^/| /; s/$/ |/'
    printf '%s\n' "$4" | sed '/^$/d' | kort_iri | sed 's/,/ | /g; s/^/| /; s/$/ |/'
    printf '\n'
  } >> "$ARBEID/avvik.md"
}

# Datoer med urimelige årstall. Blanke noder vises via gyldighetsressursen i urn:graph:normalisert.
avvik "Datoer med urimelig årstall" \
  "Årstall før 1990 eller etter 2100. Sannsynligvis en skrivefeil i Grep. 1970-01-01 og 2100-12-31 er sandkassens egne verdier for åpne ender og telles ikke." \
  "Ressurs,Egenskap,Dato" "$(kontroll sporr_alle "$(cat <<EOF
PREFIX xsd: <http://www.w3.org/2001/XMLSchema#>
SELECT ?s ?p ?d WHERE {
  { GRAPH <$G_GREP> { ?s ?p ?d FILTER(!isBlank(?s)) } } UNION { GRAPH <$G_NORM> { ?s ?p ?d } }
  FILTER(DATATYPE(?d) IN (xsd:dateTime, xsd:date) && (YEAR(?d) < 1990 || YEAR(?d) > 2100))
  FILTER(?d NOT IN ("1970-01-01"^^xsd:date, "2100-12-31"^^xsd:date))
} ORDER BY ?s ?p
EOF
)")"

# Gyldighetsegenskaper i dumpen som N1 ikke fant koblingen til (skal være 0).
# IRI-en <…/gyldighet/S/REL/OBJ> svarer til u:gyldighet-REL-OBJ på S, og <…/S/REL/OBJ/N> til u:gyldighet-N-REL-OBJ.
avvik "Gyldighet uten kobling" \
  "Gyldighetsinformasjon for en kobling som ikke finnes på ressursen. Ikke med i urn:graph:normalisert." \
  "Ressurs,Gyldighetsegenskap" "$(kontroll sporr_alle "$(cat <<EOF
PREFIX udir: <http://psi.udir.no/ontologi/>
SELECT ?s ?gp WHERE {
  GRAPH <$G_GREP> { ?s ?gp ?b FILTER(STRSTARTS(STR(?gp), "http://psi.udir.no/ontologi/kl06/gyldighet-")) }
  FILTER NOT EXISTS {
    GRAPH <$G_NORM> { ?s udir:gyldighet ?g }
    BIND(REPLACE(STR(?g), "^http://psi.udir.no/kl06/gyldighet/[^/]*/", "") AS ?sti)
    FILTER(STR(?gp) = CONCAT("http://psi.udir.no/ontologi/kl06/gyldighet-",
      REPLACE(REPLACE(?sti, "^([^/]*)/([^/]*)/([0-9]+)\$", "\$3-\$1-\$2"), "^([^/]*)/([^/]*)\$", "\$1-\$2")))
  }
}
EOF
)")"

# STYRK-08-koblinger (ontologi/koblinger/styrk.csv) til programområder som ikke lenger finnes i Grep
avvik "Kobling til ukjent programområde" \
  "Programområdet står i ontologi/koblinger/styrk.csv eller nus.csv, men finnes ikke i Grep-dataene. Fjern raden eller rett koden." \
  "Programområde,Egenskap,Kode" "$(kontroll sporr_alle "$(cat <<EOF
PREFIX udir: <http://psi.udir.no/ontologi/>
PREFIX u: <http://psi.udir.no/ontologi/kl06/>
SELECT ?p ?e ?k WHERE {
  GRAPH <$G_KOBLINGER> { ?p ?e ?k VALUES ?e { udir:yrkesklassifisering udir:utdanningsklassifisering } }
  FILTER NOT EXISTS { GRAPH <$G_GREP> { ?p a u:programomraade } }
} ORDER BY ?p
EOF
)")"

# Koblingene holdes oppdatert (scripts/sjekk-koblinger.py): koder SSB har tatt ut, og nye programområder i Grep
avvik "Kode tatt ut av klassifikasjonen hos SSB" \
  "Koden står i ontologi/koblinger/styrk.csv eller nus.csv, men finnes ikke i versjonen av STYRK-08 eller NUS som gjelder i dag. Velg en ny kode, og kjør scripts/lag-styrk-ttl.py eller lag-nus-ttl.py på nytt." \
  "Kode,Klassifikasjon,Programområde" "$(kontroll "${PYTHON:-python3}" "$REPO/scripts/sjekk-koblinger.py" utgaatte-koder)"
avvik "Nye programområder som ikke er vurdert" \
  "Programområdet finnes i Grep, men står ikke i ontologi/koblinger/nus.csv (alle programområder) eller styrk.csv (programområder med yrkestittel). Legg til en rad, eventuelt med metoden «ingen»." \
  "Programområde,Tittel,Mangler i" "$(FUSEKI_URL="$BASE" DATASET="$DATASET" kontroll "${PYTHON:-python3}" "$REPO/scripts/sjekk-koblinger.py" nye-programomraader)"
avvik "Ny ESCO-versjon" \
  "ESCO har publisert en nyere versjon enn den sandkassen bygger på. Last ned (classification, ttl), og kjør scripts/lag-esco-ferdigheter-ttl.py og lag-esco-ttl.py på nytt. Skriptet viser hva som er endret." \
  "Ny versjon,Sandkassen bruker,Nedlasting" "$(kontroll "${PYTHON:-python3}" "$REPO/scripts/sjekk-koblinger.py" esco-versjon)"

# Udirs liste over verneverdige tradisjonshåndverksfag på udir.no mot merkelappen i Grep (scripts/sjekk-verneverdige.py).
# Sammenligner på tittel blant publiserte programområder. 20.11.2026: 4 fag manglet merkelappen, 2 hadde den uten å stå på lista.
avvik "Verneverdige tradisjonshåndverksfag: udir.no og Grep er ulike" \
  "Udir avgjør hvilke fag som er verneverdige tradisjonshåndverksfag, og lista står på udir.no (Små verneverdige fag, tilskudd lærebedrifter). I Grep skal de samme programområdene ha merkelappen d:verneverdig_tradisjonshaandverk. Et menneske bør avgjøre om lista eller Grep skal rettes." \
  "Fag,Programområde,Avvik" "$(FUSEKI_URL="$BASE" DATASET="$DATASET" kontroll "${PYTHON:-python3}" "$REPO/scripts/sjekk-verneverdige.py")"

# Endringsloggen hos Udir mot dataene (scripts/sjekk-endringslogg.py): står det kommentaren sier, faktisk i dataene?
# Bare de siste 30 dagene, og bare endringer som er med i dumpen som nettopp ble lastet inn (UDIR_TIDSPUNKT).
avvik "Endringsloggen stemmer ikke med dataene" \
  "Endringsloggen hos Udir sier at noe er gjort, men det står ikke slik i dataene. Kommentarene som kjennes igjen, er lagt til eller rettet engelsk/nordsamisk/nynorsk tittel, ISO-kode, settes utgått, merkelapp for verneverdige fag, koblinger til opplæringsfag og programområder, rettet årstall og nye objekter. Bare endringer fra de siste 30 dagene. Kan også bety at kommentaren er unøyaktig." \
  "Kode,Endret,Kommentar,Avvik" "$(FUSEKI_URL="$BASE" DATASET="$DATASET" ENDRET_HOS_UDIR="$UDIR_TIDSPUNKT" kontroll "${PYTHON:-python3}" "$REPO/scripts/sjekk-endringslogg.py")"

# u:bygger-paa fra en læreplan som gjelder i dag, til mål i en læreplan som ikke gjelder lenger.
# «Gjelder» = et opplæringsfag har læreplanen som laereplan-referanse med gyldighet (N1) som omfatter dagens dato.
# Én rad per par av læreplaner, med antall mål og ett eksempel. Tok 43 s i prod 12.11.2026.
# Status (publisert/utgått) for begge læreplanene er med, og rapporten er gruppert etter dem (07.12.2026).
avvik "Bygger på læreplan som ikke gjelder" \
  "Kompetansemål i en læreplan som gjelder i dag, bygger på (u:bygger-paa) mål i en læreplan som ikke gjelder lenger. Stemmer for elever som hadde den gamle læreplanen, men blir feil for senere kull. Bør vurderes av de fagansvarlige. Oversikt: docs/avvik-bygger-paa.md. Gruppert etter status for læreplanen og for den den bygger på." \
  "Læreplan,Status læreplan,Bygger på,Status bygger på,Mål,Eksempel" "$(kontroll sporr_alle "$(cat <<EOF
PREFIX u: <http://psi.udir.no/ontologi/kl06/>
PREFIX udir: <http://psi.udir.no/ontologi/>
PREFIX xsd: <http://www.w3.org/2001/XMLSchema#>
SELECT ?lp ?stLp ?flp ?stFlp (COUNT(*) AS ?antall) (CONCAT(SAMPLE(?kmKode), " -> ", SAMPLE(?fKode)) AS ?eksempel) WHERE {
  { SELECT DISTINCT ?lp WHERE {
      GRAPH <$G_NORM> { ?of udir:gyldighet ?g . ?g udir:relasjon u:laereplan-referanse ;
                          udir:objekt ?lp ; udir:gyldigFra ?a ; udir:gyldigTil ?b }
      FILTER(?a <= xsd:date(SUBSTR(STR(NOW()), 1, 10)) && xsd:date(SUBSTR(STR(NOW()), 1, 10)) <= ?b) } }
  GRAPH <$G_GREP> {
    ?lp a u:laereplan_lk20 .
    ?km u:tilhoerer-laereplan ?lp ; u:bygger-paa ?f ; u:kode ?kmKode .
    ?f u:tilhoerer-laereplan ?flp ; u:kode ?fKode .
    OPTIONAL { ?lp u:status ?s1 }
    OPTIONAL { ?flp u:status ?s2 }
  }
  BIND(COALESCE(REPLACE(STRAFTER(STR(?s1), "status_"), "utgaatt", "utg\u00E5tt"), "-") AS ?stLp)
  BIND(COALESCE(REPLACE(STRAFTER(STR(?s2), "status_"), "utgaatt", "utg\u00E5tt"), "-") AS ?stFlp)
  FILTER NOT EXISTS {
    GRAPH <$G_NORM> { ?of2 udir:gyldighet ?g2 . ?g2 udir:relasjon u:laereplan-referanse ;
                        udir:objekt ?flp ; udir:gyldigFra ?a2 ; udir:gyldigTil ?b2 }
    FILTER(?a2 <= xsd:date(SUBSTR(STR(NOW()), 1, 10)) && xsd:date(SUBSTR(STR(NOW()), 1, 10)) <= ?b2) }
} GROUP BY ?lp ?stLp ?flp ?stFlp ORDER BY ?stLp ?stFlp ?lp ?flp
EOF
)")"

# Publiserte objekter som peker på noe utgått, der koblingen fortsatt gjelder (gyldigheten fra N1 er ikke utløpt,
# eller koblingen har ingen gyldighet). Én rad per objekt og egenskap. Holdt utenfor: u:bygger-paa (egen kontroll over),
# u:erstatter og u:erstattes-av (peker naturlig nok på det utgåtte), og koblinger til LK06, som er historie.
# 03.12.2026: 19 rader, 0,5 s.
avvik "Publisert peker på utgått" \
  "Et publisert objekt har en kobling som fortsatt gjelder, til noe som har status utgått. Enten skal koblingen avsluttes (gyldig til), eller så er det andre objektet satt som utgått for tidlig. «Gjelder til» er gyldigheten på koblingen, «-» betyr at den ikke har noen. Rettes i Grep." \
  "Objekt,Egenskap,Utgåtte,Eksempel,Gjelder til" "$(kontroll sporr_alle "$(cat <<EOF
PREFIX u: <http://psi.udir.no/ontologi/kl06/>
PREFIX udir: <http://psi.udir.no/ontologi/>
PREFIX st: <https://data.udir.no/kl06/v201906/status/status_>
PREFIX xsd: <http://www.w3.org/2001/XMLSchema#>
SELECT ?s ?p (COUNT(DISTINCT ?o) AS ?antall) (SAMPLE(?o) AS ?eksempel) (COALESCE(STR(MAX(?til)), "-") AS ?gyldigTil) WHERE {
  VALUES ?p { u:laereplan-referanse u:opplaeringsfag u:tilknyttede-laereplaner u:etter-fag }
  GRAPH <$G_GREP> { ?s ?p ?o . ?o u:status st:utgaatt . ?s u:status st:publisert }
  FILTER NOT EXISTS { GRAPH <$G_UTLEDET> { ?o udir:revisjon udir:LK06 } }
  OPTIONAL { GRAPH <$G_NORM> { ?s udir:gyldighet ?g . ?g udir:relasjon ?p ; udir:objekt ?o ; udir:gyldigTil ?til } }
  FILTER(!BOUND(?til) || ?til >= xsd:date(SUBSTR(STR(NOW()), 1, 10)))
} GROUP BY ?s ?p ORDER BY ?p ?s
EOF
)")"

# Koblinger som gjelder lenger enn det de peker på: gyldig til på koblingen (N1) er senere enn u:gyldig-til på
# objektet. LK06 er holdt utenfor i begge ender. Én rad per objekt og egenskap.
# Undersøkt 03.12.2026 og ikke tatt med: fra-dato etter til-dato (ingen funn), og koblinger som starter før objektet
# (1 093, nesten alle med koblingen fra 2022-08-01 og fagkoden fra 2023-01-01, altså et mønster og ikke enkeltfeil).
# 03.12.2026: 62 koblinger, 0,9 s.
avvik "Kobling gjelder lenger enn det den peker på" \
  "Koblingen har gyldighet til en dato etter at det den peker på, sluttet å gjelde (gyldig til). Enten skal koblingen avsluttes tidligere, eller så er gyldig til på det andre objektet feil. Rettes i Grep." \
  "Objekt,Egenskap,Koblinger,Eksempel,Koblingen gjelder til,Eksempelet gjelder til" "$(kontroll sporr_alle "$(cat <<EOF
PREFIX u: <http://psi.udir.no/ontologi/kl06/>
PREFIX udir: <http://psi.udir.no/ontologi/>
PREFIX xsd: <http://www.w3.org/2001/XMLSchema#>
SELECT ?s ?rel (COUNT(*) AS ?antall) (SAMPLE(?o) AS ?eksempel) (MAX(?lTil) AS ?koblingTil) (MAX(?oTil) AS ?objektTil) WHERE {
  GRAPH <$G_NORM> { ?s udir:gyldighet ?g . ?g udir:relasjon ?rel ; udir:objekt ?o ; udir:gyldigTil ?lTil }
  GRAPH <$G_GREP> { ?o u:gyldig-til ?t0 }
  BIND(xsd:date(SUBSTR(STR(?t0), 1, 10)) AS ?oTil)
  FILTER(?lTil > ?oTil)
  FILTER NOT EXISTS { GRAPH <$G_UTLEDET> { ?s udir:revisjon udir:LK06 } }
  FILTER NOT EXISTS { GRAPH <$G_UTLEDET> { ?o udir:revisjon udir:LK06 } }
} GROUP BY ?s ?rel ORDER BY ?rel ?s
EOF
)")"

# Verdier som N3 ikke kunne gjøre om (rekkevidden er typet, men verdien passer ikke formatet)
avvik "Verdier med feil format" \
  "Egenskapen skal være dato eller tall, men verdien passer ikke formatet. Står som tekst." \
  "Ressurs,Egenskap,Verdi" "$(kontroll sporr_alle "$(cat <<EOF
PREFIX rdfs: <http://www.w3.org/2000/01/rdf-schema#>
PREFIX xsd: <http://www.w3.org/2001/XMLSchema#>
SELECT ?r ?p ?v WHERE {
  GRAPH <$G_ONTOLOGI> { ?p rdfs:range ?dt VALUES ?dt { xsd:dateTime xsd:integer xsd:decimal } }
  GRAPH <$G_GREP> { ?s ?p ?v FILTER(DATATYPE(?v) = xsd:string) }
  OPTIONAL { GRAPH <$G_GREP> { ?eier ?gp ?s } FILTER(isBlank(?s)) }  # blank node: vis eieren
  BIND(COALESCE(?eier, ?s) AS ?r)
} ORDER BY ?r ?p LIMIT 200
EOF
)")"

# Mellomrom først, sist eller dobbelt i tekstverdier (alle egenskaper). Målet er å
# fjerne unødige mellomrom. Først og sist gjelder teksten uten HTML-tagger. Dobbelt finnes på to måter:
#   dobbelt           to mellomrom rett etter hverandre i teksten slik den er lagret
#   dobbelt ved tagg  mellomrom på begge sider av en tagg («ord </b> ord»); usynlig i HTML, men blir dobbelt hos
#                     konsumenter som fjerner taggene. Kan stå sammen med «dobbelt» på samme tekst.
# Bare HTML-tagger med kjente navn regnes som tagger. Plassholdere som <fagkode>, <navn> og <dd.mm.åååå> står i
# titler og tekster (FAM46 m.fl.) og er tekst, ikke HTML.
# Taggene byttes med ¦ (U+00A6) i ?merket, så de to tilfellene kan skilles. Ingen Grep-tekster inneholdt ¦ 03.12.2026.
# Ikke-brytende mellomrom (U+00A0; &nbsp; o.l. gjøres om til U+00A0) regnes som mellomrom i alle fire. Et enkelt
# U+00A0 inne i teksten er riktig og flagges ikke. Ingen &nbsp;-entiteter 03.12.2026, men 295 tekster med U+00A0.
# I utdraget står ¦ der taggene var, ⍽ for U+00A0 og ␣ for mellomrom som er for mye. Komma byttes med ‚ fordi
# avvik() deler på komma. Én rad per kode, språk og utdrag, slik at tittel og kortform med samme verdi blir én rad.
# Språkene med samme utdrag slås sammen (default er som regel en kopi av nob).
# LK06 (udir:revisjon udir:LK06 fra R3) er holdt utenfor: det er historie. Fagkoder, programområder o.l. hører til
# begge revisjonene, har ingen udir:revisjon og er med.
# Tegnene står som escapes, så spørringen er ren ASCII (Git Bash på Windows ødelegger dem i curl-argumentet).
# Ingen andre backslash enn \uXXXX og \$ i spørringen: heredocen gjør \\ om til \, og «\s» i en
# SPARQL-streng gir 400 (skjedde 03.12.2026).
# 03.12.2026: 288 rader, 13 s. Etter at plassholdere ikke lenger regnes som tagger: 253 rader (145 dobbelt, 104 sist,
# 3 sist og dobbelt, 1 dobbelt ved tagg). Med U+00A0: 402 rader, 10 s (215 sist, 177 dobbelt, 7 sist og dobbelt, 1 først,
# 1 først og sist, 1 dobbelt ved tagg); 145 av dem har U+00A0, de fleste en tittel som slutter med det.
# Med læreplan og kompetansemålsett (04.12.2026): 402 rader, 12 s; 155 med læreplan (72 læreplaner).
# Utgåtte er med fra 07.12.2026, gruppert etter status: publisert først, så utgått.
avvik "Mellomrom først, sist eller dobbelt" \
  "En tekst begynner eller slutter med mellomrom, eller har to mellomrom etter hverandre (vist som ␣ i utdraget). Ikke-brytende mellomrom (vist som ⍽) regnes med. Det synes ikke på skjermen, men gir feil ved sortering, søk og sammenligning, og når teksten settes sammen med annen tekst. «Dobbelt ved tagg» betyr mellomrom på begge sider av en HTML-tagg (vist som ¦), som blir to mellomrom når taggene fjernes. Fjern det ene. Publiserte står først, så utgåtte. Rettes i Grep." \
  "Læreplan,Kompetansemålsett,Kode,Status,Egenskap,Språk,Hvor,Utdrag" "$(kontroll sporr_alle "$(cat <<EOF
PREFIX u: <http://psi.udir.no/ontologi/kl06/>
PREFIX udir: <http://psi.udir.no/ontologi/>
SELECT (GROUP_CONCAT(DISTINCT ?lp0; separator=" ") AS ?lp) (GROUP_CONCAT(DISTINCT ?kms0; separator=" ") AS ?kms)
       ?k ?status (GROUP_CONCAT(DISTINCT ?e; separator=" og ") AS ?egenskaper) (GROUP_CONCAT(DISTINCT ?spraak; separator=" ") AS ?spraakene) ?hvor ?vis WHERE {
  GRAPH <$G_GREP> {
    ?s ?p ?t
    FILTER(isLiteral(?t) && DATATYPE(?t) IN (<http://www.w3.org/1999/02/22-rdf-syntax-ns#langString>, <http://www.w3.org/2001/XMLSchema#string>))
    OPTIONAL { ?s u:status ?st }
    OPTIONAL { ?s u:kode ?kode }
  }
  FILTER NOT EXISTS { GRAPH <$G_UTLEDET> { ?s udir:revisjon udir:LK06 } }  # LK06 er historie
  BIND(COALESCE(REPLACE(STRAFTER(STR(?st), "status_"), "utgaatt", "utg\u00E5tt"), "-") AS ?status)
  BIND(IF(LANG(?t) = "", "-", LANG(?t)) AS ?spraak)
  # Ikke-brytende mellomrom (U+00A0, ogs\u00E5 som entitet) regnes som mellomrom. Alene, som i 10\u00A0%, er det riktig.
  BIND(REPLACE(STR(?t), "&(nbsp|#160|#x0*a0);", "\u00A0", "i") AS ?norm)
  BIND(REPLACE(?norm, "</?(a|b|br|div|em|h[1-6]|i|li|ol|p|s|span|strong|sub|sup|table|tbody|td|th|thead|tr|u|ul)([\u0009\u000A\u000D ][^>]*)?/?>", "\u00A6", "i") AS ?merket)
  BIND(REPLACE(?merket, "\u00A6", "") AS ?ren)
  BIND(REGEX(?ren, "^[ \u00A0]") AS ?forst)
  BIND(REGEX(?ren, "[ \u00A0]\$") AS ?sist)
  BIND(REGEX(?merket, "[ \u00A0]{2}") AS ?dobbelt)
  BIND(REGEX(?merket, "[ \u00A0]\u00A6[\u00A6 \u00A0]*[ \u00A0]") AS ?vedtagg)
  FILTER(?forst || ?sist || ?dobbelt || ?vedtagg)
  # L\u00E6replan og kompetansem\u00E5lsett, s\u00E5 rapporten kan sendes l\u00E6replan for l\u00E6replan (samme som i Bokm\u00E5l og nynorsk blandet).
  # Bare det objektet tilh\u00F8rer; oppl\u00E6ringsfag via laereplan-referanse og tilhoerende-kompetansemaalsett, ogs\u00E5 utg\u00E5tte.
  OPTIONAL { GRAPH <$G_GREP> { ?s u:tilhoerer-laereplan/u:kode ?lpeget } }
  OPTIONAL { GRAPH <$G_GREP> { ?s u:laereplan-referanse/u:kode ?lpref } }
  OPTIONAL { GRAPH <$G_GREP> { ?s u:tilhoerer-kompetansemaalsett/u:kode ?kmseget } }
  OPTIONAL { GRAPH <$G_GREP> { ?s u:tilhoerende-kompetansemaalsett/u:kode ?kmsref } }
  BIND(COALESCE(?lpeget, ?lpref) AS ?lp0)
  BIND(COALESCE(?kmseget, ?kmsref) AS ?kms0)
  BIND(CONCAT(IF(?forst, "f\u00F8rst;", ""), IF(?sist, "sist;", ""), IF(?dobbelt, "dobbelt;", ""), IF(?vedtagg, "dobbelt ved tagg;", "")) AS ?hvor0)
  BIND(REPLACE(REPLACE(?hvor0, ";\$", ""), ";", " og ") AS ?hvor)
  # Til visning: linjeskift og anf\u00F8rselstegn blir mellomrom, flere tagger p\u00E5 rad blir \u00E9n \u00A6, U+00A0 blir \u237D,
  # og mellomrom som st\u00E5r inntil et annet (ev. med en tagg imellom) blir \u2423. Enkle mellomrom vises som de er.
  BIND(REPLACE(REPLACE(REPLACE(?merket, "[\u000A\u000D\u0009\u0022]", " "), "\u00A6+", "\u00A6"), "\u00A0", "\u237D") AS ?linje)
  BIND(REPLACE(?linje, " (?=\u00A6?[ \u237D])|(?<=[ \u237D]\u00A6?) ", "\u2423") AS ?merkelinje)
  BIND(REPLACE(?linje, "\u00A6", "") AS ?renlinje)
  # Utdrag rundt det f\u00F8rste doble mellomrommet, ellers rundt taggen, ellers starten (bare f\u00F8rst) eller slutten
  BIND(IF(?dobbelt,
          REPLACE(?merkelinje, "^.*?(.{0,30})([\u2423\u237D]{2,}.{0,30}).*\$", "\u2026\$1\$2\u2026", "s"),
          IF(?vedtagg,
             REPLACE(?merkelinje, "^.*?(.{0,30})([\u2423\u237D]\u00A6[\u00A6\u2423\u237D]*[\u2423\u237D].{0,30}).*\$", "\u2026\$1\$2\u2026", "s"),
             IF(STRLEN(?renlinje) <= 40, ?renlinje,
                IF(?forst && !?sist, CONCAT(SUBSTR(?renlinje, 1, 40), "\u2026"),
                   CONCAT("\u2026", SUBSTR(?renlinje, STRLEN(?renlinje) - 39)))))) AS ?utdrag0)
  BIND(REPLACE(REPLACE(REPLACE(?utdrag0, "^ +", "\u2423"), " +\$", "\u2423"), ",", "\u201A") AS ?vis)
  BIND(COALESCE(?kode, STR(?s)) AS ?k)
  BIND(STRAFTER(STR(?p), "kl06/") AS ?e)
} GROUP BY ?k ?status ?hvor ?vis ORDER BY ?status (MIN(COALESCE(?lp0, ?k))) (MIN(COALESCE(?kms0, ""))) ?k ?vis
EOF
)")"

# Grav aksent der det skal være akutt: «idè» for «idé», «èn» for «én». Grav aksent brukes nesten ikke i norsk.
# è, ì og ù flagges overalt. ò flagges bare utenfor nynorsk, fordi Nynorskordboka har ò i tillatte former (òg, ròte,
# hòl, fòr); default er utelatt for ò, fordi den ofte er en kopi av nno. à er utelatt (à som i «4 à 5» er riktig).
# Utgåtte er med (07.12.2026), men gruppert etter status: publisert først, så utgått. LK06 er holdt utenfor.
# Én rad per kode og ord.
# Tegnene står som escapes, så spørringen er ren ASCII. 03.12.2026: idè (BLDV101, BLD5Z02, KV983) og èn (5 koder).
avvik "Grav aksent der det skal være akutt" \
  "Et ord har grav aksent (è) der norsk har akutt (é), for eksempel «idè» for «idé» og «èn» for «én». Nynorske former med ò som Nynorskordboka tillater (òg, ròte, hòl), er ikke med. Publiserte står først, så utgåtte. Rettes i Grep." \
  "Status,Kode,Egenskap,Språk,Ord,Utdrag" "$(kontroll sporr_alle "$(cat <<EOF
PREFIX u: <http://psi.udir.no/ontologi/kl06/>
PREFIX udir: <http://psi.udir.no/ontologi/>
SELECT ?status ?k (GROUP_CONCAT(DISTINCT ?e; separator=" og ") AS ?egenskaper) (GROUP_CONCAT(DISTINCT ?spraak; separator=" ") AS ?spraakene) ?ord (SAMPLE(?vis) AS ?utdrag) WHERE {
  GRAPH <$G_GREP> {
    ?s ?p ?t
    FILTER(isLiteral(?t) && DATATYPE(?t) IN (<http://www.w3.org/1999/02/22-rdf-syntax-ns#langString>, <http://www.w3.org/2001/XMLSchema#string>))
    FILTER(REGEX(STR(?t), "[\u00E8\u00EC\u00F9\u00C8\u00CC\u00D9\u00F2\u00D2]"))
    OPTIONAL { ?s u:status ?st }
    OPTIONAL { ?s u:kode ?kode }
  }
  FILTER NOT EXISTS { GRAPH <$G_UTLEDET> { ?s udir:revisjon udir:LK06 } }  # LK06 er historie
  BIND(COALESCE(REPLACE(STRAFTER(STR(?st), "status_"), "utgaatt", "utg\u00E5tt"), "-") AS ?status)
  BIND(IF(LANG(?t) = "", "-", LANG(?t)) AS ?spraak)
  BIND(IF(?spraak IN ("nob", "eng", "sme", "-"), "[\u00E8\u00EC\u00F9\u00C8\u00CC\u00D9\u00F2\u00D2]", "[\u00E8\u00EC\u00F9\u00C8\u00CC\u00D9]") AS ?klasse)
  BIND(CONCAT("[^ ,.;:!?()\u0022]*", ?klasse, "[^ ,.;:!?()\u0022]*") AS ?ordmonster)
  BIND(REPLACE(REPLACE(STR(?t), "<[^>]*>", " "), "[\u000A\u000D\u0009\u0022]", " ") AS ?linje)
  FILTER(REGEX(?linje, ?klasse))
  BIND(REPLACE(?linje, CONCAT("^.*?(", ?ordmonster, ").*\$"), "\$1", "s") AS ?ord)
  BIND(REPLACE(?linje, CONCAT("^.*?(.{0,30})(", ?ordmonster, ")(.{0,30}).*\$"), "\u2026\$1\$2\$3\u2026", "s") AS ?utdrag0)
  BIND(REPLACE(?utdrag0, ",", "\u201A") AS ?vis)
  BIND(COALESCE(?kode, STR(?s)) AS ?k)
  BIND(STRAFTER(STR(?p), "kl06/") AS ?e)
} GROUP BY ?status ?k ?ord ORDER BY ?status ?k ?ord
EOF
)")"

# Bokmål og nynorsk blandet: tekster merket nynorsk (nno) med ord som kjennetegner bokmål, og omvendt. Ordene står i
# ontologi/maalform-ord.tsv og er funnet i Grep-dataene selv av scripts/lag-maalform-ord.py: ord som er vanlige i den ene
# målformen og nesten aldri forekommer i den andre (ord som brukes i begge, som «fag» og «mellom», faller bort).
# Sitater kan gi treff, for eksempel paragraftitler fra opplæringslova, som er på nynorsk. LK06 er holdt utenfor.
# Ordene og spørringen er ren ASCII (escapes), fordi Git Bash på Windows ødelegger andre tegn i curl-argumentet.
# 03.12.2026: 137 rader med ordene fra lista (18 med en håndplukket liste), 11 s.
# Læreplan og kompetansemålsett er med og sorterer rapporten, så den kan sendes til de fagansvarlige læreplan for
# læreplan. Kolonnene viser bare det objektet tilhører: læreplaner, globale verb og fagkoder har ingen læreplan.
# Rapporten er gruppert etter objektets status (07.12.2026): publisert først, så utgått.
ORD_NOB=$(awk -F'\t' '$1 == "nob" { print $5 }' "$REPO/ontologi/maalform-ord.tsv" | paste -sd'|')
ORD_NNO=$(awk -F'\t' '$1 == "nno" { print $5 }' "$REPO/ontologi/maalform-ord.tsv" | paste -sd'|')
avvik "Bokmål og nynorsk blandet" \
  "Teksten er merket bokmål, men har ord som bare finnes på nynorsk, eller omvendt. Enten er teksten lagt på feil målform, eller så er den ikke oversatt helt. Sitater kan gi treff, for eksempel fra opplæringslova, som er på nynorsk. Publiserte står først, så utgåtte." \
  "Status,Læreplan,Kompetansemålsett,Kode,Egenskap,Merket som,Ord,Utdrag" "$(kontroll sporr_alle "$(cat <<EOF
PREFIX u: <http://psi.udir.no/ontologi/kl06/>
PREFIX udir: <http://psi.udir.no/ontologi/>
SELECT ?status (GROUP_CONCAT(DISTINCT ?lp0; separator=" ") AS ?lp) (GROUP_CONCAT(DISTINCT ?kms0; separator=" ") AS ?kms)
       ?k ?e ?sprak ?ord ?utdrag WHERE {
  GRAPH <$G_GREP> {
    ?s ?p ?t FILTER(isLiteral(?t) && LANG(?t) IN ("nno", "nob")) OPTIONAL { ?s u:kode ?kode }
    OPTIONAL { ?s u:status ?st }
  }
  BIND(COALESCE(REPLACE(STRAFTER(STR(?st), "status_"), "utgaatt", "utg\u00E5tt"), "-") AS ?status)
  FILTER NOT EXISTS { GRAPH <$G_UTLEDET> { ?s udir:revisjon udir:LK06 } }  # LK06 er historie
  BIND(LANG(?t) AS ?sprak)
  BIND(IF(?sprak = "nno", "$ORD_NOB", "$ORD_NNO") AS ?ordliste)
  BIND(CONCAT("(^|[^a-z\u00E6\u00F8\u00E5])(", ?ordliste, ")([^a-z\u00E6\u00F8\u00E5]|\$)") AS ?m)
  FILTER(REGEX(STR(?t), ?m, "i"))
  BIND(LCASE(REPLACE(STR(?t), CONCAT("^.*?", ?m, ".*\$"), "\$2", "is")) AS ?ord)
  # Hvem teksten h\u00F8rer til, s\u00E5 rapporten kan sendes l\u00E6replan for l\u00E6replan. Oppl\u00E6ringsfag bruker
  # laereplan-referanse og tilhoerende-kompetansemaalsett, ogs\u00E5 utg\u00E5tte (da kan det bli flere),
  # de andre tilhoerer-*. L\u00E6replaner, globale verb og fagkoder tilh\u00F8rer ingen l\u00E6replan;
  # en rad uten l\u00E6replan sorteres p\u00E5 sin egen kode, s\u00E5 l\u00E6replanen st\u00E5r sammen med sine m\u00E5l.
  OPTIONAL { GRAPH <$G_GREP> { ?s u:tilhoerer-laereplan/u:kode ?lpeget } }
  OPTIONAL { GRAPH <$G_GREP> { ?s u:laereplan-referanse/u:kode ?lpref } }
  OPTIONAL { GRAPH <$G_GREP> { ?s u:tilhoerer-kompetansemaalsett/u:kode ?kmseget } }
  OPTIONAL { GRAPH <$G_GREP> { ?s u:tilhoerende-kompetansemaalsett/u:kode ?kmsref } }
  BIND(COALESCE(?lpeget, ?lpref) AS ?lp0)
  BIND(COALESCE(?kmseget, ?kmsref) AS ?kms0)
  BIND(REPLACE(REPLACE(STR(?t), "<[^>]*>", " "), "[\u000A\u000D\u0009 \u0022]+", " ") AS ?ren)
  BIND(SUBSTR(REPLACE(REPLACE(?ren, CONCAT("^.*?(.{0,40})", ?m, "(.{0,40}).*\$"), "\u2026\$1\$2\$3\$4\$5\u2026", "is"), ",", "\u201A"), 1, 120) AS ?utdrag)
  BIND(COALESCE(?kode, STR(?s)) AS ?k)
  BIND(STRAFTER(STR(?p), "kl06/") AS ?e)
} GROUP BY ?status ?k ?e ?sprak ?ord ?utdrag ORDER BY ?status (MIN(COALESCE(?lp0, ?k))) (MIN(COALESCE(?kms0, ""))) ?e ?k
EOF
)")"

# Ontologien (ontologi/grep.ttl) skal beskrive dataene slik de er. De tre kontrollene under fanger opp når Grep
# endrer seg, slik at ontologien kan oppdateres. Alle ga tomt svar 17.11.2026, på til sammen omtrent 7 s.
avvik "Egenskap mangler i ontologien" \
  "Grep bruker en egenskap som ikke står i ontologi/grep.ttl. Legg den inn med navn, forklaring, domene og rekkevidde (se docs/ontologi/oversikt.md#hvordan-den-er-bygd). Er den en datatype som dato eller tall, gjør N3 om verdiene når rekkevidden er satt." \
  "Egenskap,Brukt,Eksempel" "$(kontroll sporr_alle "$(cat <<EOF
SELECT ?p (COUNT(*) AS ?antall) (SAMPLE(?s) AS ?eksempel) WHERE {
  GRAPH <$G_GREP> { ?s ?p ?o }
  FILTER(?p != <http://www.w3.org/1999/02/22-rdf-syntax-ns#type>
         && !STRSTARTS(STR(?p), "http://psi.udir.no/ontologi/kl06/gyldighet-"))
  FILTER NOT EXISTS { GRAPH <$G_ONTOLOGI> { ?p a ?slag } }
} GROUP BY ?p ORDER BY ?p
EOF
)")"

avvik "Ny type i dataene" \
  "Grep bruker en type som ikke er koblet til noen klasse i ontologi/grep.ttl. Ressursene får da ingen typer fra ontologien (R1), ingen revisjon (R3) og ingen plass i begrepssystemene (R4). Legg inn klassen og typekoblingen i grep.ttl, og vurder overbegrep og revisjon i udir.ttl." \
  "Type,Ressurser,Eksempel" "$(kontroll sporr_alle "$(cat <<EOF
PREFIX rdfs: <http://www.w3.org/2000/01/rdf-schema#>
SELECT ?t (COUNT(?s) AS ?antall) (SAMPLE(?s) AS ?eksempel) WHERE {
  { SELECT DISTINCT ?t WHERE { GRAPH <$G_GREP> { ?x a ?t } } }
  FILTER NOT EXISTS { GRAPH <$G_ONTOLOGI> { ?t rdfs:subClassOf ?klasse } }
  GRAPH <$G_GREP> { ?s a ?t }
} GROUP BY ?t ORDER BY ?t
EOF
)")"

avvik "Kobling uten motpart" \
  "Egenskapen er merket som motsatt av en annen (owl:inverseOf i ontologi/grep.ttl), men koblingen finnes bare i én retning i Grep. Sannsynligvis en feil i Grep. Er det tilsiktet, må owl:inverseOf tas ut av ontologien." \
  "Egenskap,Motsatt egenskap,Uten motpart,Eksempel" "$(kontroll sporr_alle "$(cat <<EOF
PREFIX owl: <http://www.w3.org/2002/07/owl#>
SELECT ?p ?motsatt (COUNT(*) AS ?antall) (CONCAT(STR(SAMPLE(?s)), " -> ", STR(SAMPLE(?o))) AS ?eksempel) WHERE {
  GRAPH <$G_ONTOLOGI> { ?p owl:inverseOf ?motsatt }
  GRAPH <$G_GREP> { ?s ?p ?o }
  FILTER NOT EXISTS { GRAPH <$G_GREP> { ?o ?motsatt ?s } }
} GROUP BY ?p ?motsatt ORDER BY ?p
EOF
)")"

if [ "${N_GREP:-0}" -lt "$MIN_TRIPLER" ] || [ "${N_ONT:-0}" -lt 1 ] \
   || [ "${N_GYLDIGHET:-0}" -lt "$MIN_GYLDIGHET" ] || [ "${N_FAGKODER_UTEN_PERIODE:-1}" -ne 0 ] \
   || [ "${N_KM_TYPE:-0}" -lt 1 ] || [ -z "${N_OVERBEGREP// /}" ] \
   || [ "$(printf '%s' "$N_REVISJON" | grep -o 'udir:LK' | wc -l)" -ne 2 ] || [ "${N_TO_REVISJONER:-1}" -ne 0 ] \
   || [ "$(printf '%s' "$N_SKOS" | grep -o 'udir:' | wc -l)" -ne 5 ] || [ "${N_FAGOMR_UTEN_KATEGORI:-1}" -ne 0 ] \
   || [ "${N_SPRAAK_UTEN_EU:-1}" -ne 0 ] || [ "$(printf '%s' "$N_DCTERMS" | grep -o 'dcterms:' | wc -l)" -ne 5 ] \
   || [ "${N_UTEN_BOKMAALTITTEL:-1}" -ne 0 ] || [ "$(printf '%s' "$N_SCHEMA" | grep -o 'schema:' | wc -l)" -ne 2 ] \
   || [ "${N_STYRK:-0}" -lt 1 ] || [ "${N_NUS:-0}" -lt 1 ] || [ "${N_ESCO:-0}" -lt 1 ] || [ "${N_ESCO_FERD:-0}" -lt 1 ]; then
  echo "Røyktest feilet (forventet minst $MIN_TRIPLER tripler i $G_GREP, >0 i $G_ONTOLOGI," \
       "minst $MIN_GYLDIGHET udir:Gyldighet og gyldighetsperiode på alle fagkoder i $G_NORM," \
       ">0 u:Kompetansemaal_lk20, overbegreper fra udir.ttl og udir:revisjon for LK06 og LK20" \
       "(ingen ressurs i begge), begreper i alle fem SKOS-begrepssystemene, fagkategori på alle" \
       "fagområder, EU-kobling på alle språk og alle fem Dublin Core-egenskapene i $G_UTLEDET," \
       "udir:bokmaalTittel og udir:nynorskTittel på alle læreplaner og det som hører til dem i $G_NORM," \
       "schema:validFrom og schema:validThrough i $G_UTLEDET, og STYRK-08- og NUS-koblinger og ESCO-yrker og -ferdigheter i $G_KOBLINGER)"
  exit 1
fi

# 9. Lagre endrings-id sist, slik at en kjøring som feiler, blir forsøkt på nytt neste gang
NAA=$(date -u +%Y-%m-%dT%H:%M:%SZ)
cat > "$ARBEID/meta.nt" <<EOF
<$META> <$SCHEMA/last-id> "$SISTE_ID" .
<$META> <$SCHEMA/lastet> "$NAA"^^<http://www.w3.org/2001/XMLSchema#dateTime> .
<$META> <$SCHEMA/antall-tripler> "$N_GREP"^^<http://www.w3.org/2001/XMLSchema#integer> .
<$META> <$SCHEMA/antall-tripler-normalisert> "$N_NORM"^^<http://www.w3.org/2001/XMLSchema#integer> .
<$META> <$SCHEMA/antall-tripler-utledet> "$N_UTLEDET"^^<http://www.w3.org/2001/XMLSchema#integer> .
EOF
if [ -n "$UDIR_TIDSPUNKT" ]; then
  echo "<$META> <$SCHEMA/endret-hos-udir> \"$UDIR_TIDSPUNKT\"^^<http://www.w3.org/2001/XMLSchema#dateTime> ." >> "$ARBEID/meta.nt"
fi
# DCAT og VoID (idé 6): ontologi/datasett.ttl beskriver datasettet; her kommer det som endrer seg ved hver innlasting
DS="https://grep-fuseki-v3.fly.dev/ds#"
XI="http://www.w3.org/2001/XMLSchema#integer"
VT="http://rdfs.org/ns/void#triples"
{
  echo "<${DS}datasett> <http://purl.org/dc/terms/modified> \"$NAA\"^^<http://www.w3.org/2001/XMLSchema#dateTime> ."
  echo "<${DS}datasett> <$VT> \"$(( N_GREP + N_ONT + N_NORM + N_UTLEDET + N_KOBLINGER ))\"^^<$XI> ."
  echo "<${DS}grep> <$VT> \"$N_GREP\"^^<$XI> ."
  echo "<${DS}ontologi> <$VT> \"$N_ONT\"^^<$XI> ."
  echo "<${DS}normalisert> <$VT> \"$N_NORM\"^^<$XI> ."
  echo "<${DS}utledet> <$VT> \"$N_UTLEDET\"^^<$XI> ."
  echo "<${DS}koblinger> <$VT> \"$N_KOBLINGER\"^^<$XI> ."
} >> "$ARBEID/meta.nt"
last_graf PUT "$G_META" application/n-triples "$ARBEID/meta.nt"
last_graf POST "$G_META" text/turtle "$REPO/ontologi/datasett.ttl"
logg "Avvik i dataene: $N_AVVIK"
if [ -n "$AVVIK_FIL" ]; then cp "$ARBEID/avvik.md" "$AVVIK_FIL"; fi
logg "Ferdig. Oppdatert til endrings-id $SISTE_ID."
