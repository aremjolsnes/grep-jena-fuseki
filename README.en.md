# Grep SPARQL sandbox (Apache Jena Fuseki on Fly.io)

Operations documentation. The user guide for the endpoint is in [docs/bruk.en.md](docs/bruk.en.md). The ontology is
documented in [docs/ontologi/](docs/ontologi/oversikt.en.md), and the links to STYRK-08, ESCO, NUS and ISCED in
[docs/koblinger/](docs/koblinger/oversikt.en.md). The checks of the data after each load are in
[docs/kontroller.en.md](docs/kontroller.en.md).

An unofficial copy of the Grep data (curriculum data from Udir, the Norwegian Directorate for Education and Training)
in Apache Jena Fuseki, with a Grep ontology added. The purpose is to experiment with an ontology and a knowledge graph
without touching Udir's production endpoint (`https://sparql-data.udir.no/repositories/201906`, Apache Jena Fuseki).

- **Queries:** `https://grep-fuseki-v3.fly.dev/ds/query` (open)
- **Web interface:** `https://grep-fuseki-v3.fly.dev/#/dataset/ds/query`
- **Repository:** `github.com/aremjolsnes/grep-jena-fuseki` (public)
- **Further plans:** [docs/plan-nattlig-normalisering.md](docs/plan-nattlig-normalisering.md) (in Norwegian)

## Overview

```
data.udir.no (nightly JSON-LD dump)
        │
        ▼
GitHub Actions: ingest-data.yml ──► scripts/nattlig-innlasting.sh
        │  (riot: JSON-LD → N-Triples, PUT to staging graph, MOVE in Fuseki)
        ▼
Fly.io: app grep-fuseki-v3 (the Udir account), region arn
        Fuseki 5.3.0, TDB2 on the volume fuseki_storage_v4 (/fuseki)
        ▲
GitHub Actions: deploy.yml (builds the Dockerfile, flyctl deploy)
```

## Access

| Endpoint | Access |
|---|---|
| `/ds/query`, `/ds/sparql` (SPARQL queries) | Open |
| `/ds/get` (reading via the Graph Store Protocol) | Open |
| `/ds/update` (SPARQL Update), `/ds/data` (writing via the Graph Store Protocol) | The user `admin` with a password |
| `/$/...` (administration API) | Only from localhost, that is via `fly ssh console` |
| `/$/ping`, `/$/server` | Open |

The setup is in [fuseki/config.ttl](fuseki/config.ttl) (endpoints and `fuseki:allowedUsers`) and
[fuseki/shiro.ini](fuseki/shiro.ini) (administration API). [fuseki/entrypoint.sh](fuseki/entrypoint.sh)
writes the password file from the environment variable `FUSEKI_PASSWORD` at startup, and **refuses to start without it**.

## Graphs

The dataset `ds` runs with `tdb2:unionDefaultGraph true`: queries without `GRAPH`/`FROM` see the union of all
named graphs. The stored default graph is invisible and should be empty.

| Graph | Content | Source |
|---|---|---|
| `urn:graph:grep` | Raw data from the dump (about 1.2 million triples). Dates and numbers are converted to the correct data types (N3, B4), otherwise unchanged. | Replaced in full every night (`PUT` to `urn:graph:grep-ny`, then `MOVE`) |
| `urn:graph:ontologi` | `ontologi/grep.ttl` and `ontologi/udir.ttl` | Loaded from the repository at every load |
| `urn:graph:normalisert` | `udir:Gyldighet` resources (N1), periods as dates (N4) and a title per written form of Norwegian (N5), about 328,000 triples | Emptied and rebuilt by `sparql/normalisering/*.ru` |
| `urn:graph:utledet` | Types from the ontology via `rdfs:subClassOf+` (R1), including the superordinate concepts in `udir.ttl`, revision (R3), SKOS concepts (R4), languages linked to the EU language table (R5) and Dublin Core and schema.org properties (R2), about 270,000 triples | Emptied and rebuilt by `sparql/utledning/*.ru` |
| `urn:graph:koblinger` | `ontologi/koblinger/styrk.ttl`: STYRK-08 as a SKOS concept scheme (582 groups, `skos:exactMatch` to ISCO-08 in ESCO) and `udir:yrkesklassifisering` from 301 programme areas. Made by `scripts/lag-styrk-ttl.py` from `ontologi/koblinger/styrk.csv`. `ontologi/koblinger/nus.ttl`: the NUS codes in use, with groups (`skos:broadMatch` to ISCED-F 2013 in ESCO and ISCED 2011), and `udir:utdanningsklassifisering` from 492 programme areas. Made by `scripts/lag-nus-ttl.py` from `ontologi/koblinger/nus.csv`. `ontologi/koblinger/esco-yrker.ttl`: the ESCO occupations under the ISCO groups, with Norwegian names and descriptions and ESCO's own URIs. Made by `scripts/lag-esco-ttl.py` from the ESCO API. `ontologi/koblinger/esco-ferdigheter.ttl`: the skills of the occupations (ESCO v1.2.1, around 6,500 skills and 26,000 links, with the groups above them). Made by `scripts/lag-esco-ferdigheter-ttl.py` from the downloaded ESCO classification. `ontologi/koblinger/km-esco.ttl`: links from competence aims to ESCO skills (SSSOM nodes and SKOS), for the 223 current Vg3 curricula with a STYRK link. Made by `scripts/lag-km-esco-ttl.py` from `ontologi/koblinger/km-esco/*.sssom.tsv`. `scripts/sjekk-koblinger.py` reports deviations for expired codes and new programme areas | Loaded from the repository at every load |
| `urn:graph:meta` | `last-id` (change id), `lastet` (our time, UTC), `endret-hos-udir` (Udir's time of the last change, when available), `antall-tripler`, `antall-tripler-normalisert`, `antall-tripler-utledet`, and the description of the dataset according to DCAT-AP-NO and VoID (`ontologi/datasett.ttl`, with `dcterms:modified` and `void:triples` per graph) | Written last in every load |

## Files

| File | What |
|---|---|
| `Dockerfile` | Builds Fuseki 5.3.0 from Maven Central (fixed SHA-512), and copies in `fuseki/` |
| `fuseki/config.ttl`, `fuseki/shiro.ini`, `fuseki/entrypoint.sh` | Fuseki configuration and startup |
| `fly.toml` | Fly app: volume, VM (shared-cpu-2x, 4 GB), stop when inactive. **No secrets here.** |
| `scripts/nattlig-innlasting.sh` | The loading, which can be tested locally (see below) |
| `scripts/komprimer.sh` | Compacts the TDB2 database in production via `flyctl ssh` (the admin API is only open from localhost) |
| `scripts/rapporter-avvik.sh` | Turns deviations in the data into one GitHub issue per check and a summary for the run |
| `scripts/sjekk-koblinger.py` | Deviation checks for the links: codes SSB has removed, programme areas that have not been assessed, a new ESCO version |
| `scripts/lag-maalform-ord.py` | Finds the words that mark Bokmål and Nynorsk in the Grep data, for the check «Bokmål og nynorsk blandet». Writes `ontologi/maalform-ord.tsv` and `docs/maalform-ord.md`. Run by hand on an unpacked dump (takes about 20 minutes). |
| `scripts/sjekk-verneverdige.py` | Deviation check: the list of traditional crafts worthy of preservation on udir.no against the tag in Grep |
| `sparql/normalisering/*.ru` | The normalisation rules (phase 2), run in alphabetical order: `01-gyldighet` (N1), `02-datatyper` (N3), `03-perioder` (N4), `04-titler` (N5) |
| `sparql/utledning/*.ru` | The inference rules (phase 3), run after the normalisation: `01-typer` (R1), `02-egenskaper` (R2), `03-revisjon` (R3), `04-skos` (R4), `05-spraak` (R5) |
| `ontologi/grep.ttl` | The Grep ontology (`u:`) as it applies today: the classes (capital initial) with the link to the type in the data (lower case), and all the properties used in the data. Written by hand. |
| `ontologi/udir.ttl` | The `udir:` layer (phase 4): superordinate concepts across the revisions, reform and revision, SKOS concept schemes, languages and language levels, Dublin Core, the validity vocabulary and titles per written form of Norwegian. Written by hand, step by step. |
| `.github/workflows/ingest-data.yml` | Nightly loading, compaction and keepalive |
| `.github/workflows/komprimer.yml` | Manual compaction |
| `.github/workflows/deploy.yml` | Deploy to Fly |
| `docs/` | Plan and user guide. `docs/ontologi/` and `docs/koblinger/` go into depth on the ontology and the linked knowledge graphs. |

## Nightly loading

- **When:** `cron: '30 1 * * *'`, that is 02:30 in winter and 03:30 in summer (Norwegian time). Udir's export is finished at about 01:20.
  GitHub often starts scheduled jobs 5–30 minutes late.
- **Skips** when Udir's latest `endrings-id` (change id) is the same as the one in `urn:graph:meta`. Applies only to scheduled runs.
  A manual start and a `push` always load. If the change API answers with an empty list (happened on 07.11.2026),
  `sha256:` of the dump file is used as the id, with a yellow warning in Actions.
- **Also starts on a push** to `ontologi/**`, `sparql/**`, `scripts/nattlig-innlasting.sh` or `ingest-data.yml`.
- **Order:** wake Fuseki → compare the change id → download and convert → `PUT` the raw data to the empty
  staging graph `urn:graph:grep-ny` → `MOVE` to `urn:graph:grep` → load the ontology
  → `DROP SILENT DEFAULT` → normalisation (`DROP` of `urn:graph:normalisert`, then `sparql/normalisering/*.ru`)
  → inference (`DROP` of `urn:graph:utledet`, then `sparql/utledning/*.ru`)
  → smoke test and checks → write metadata → report deviations → compact the database.
  The metadata is written last, so a run that fails is retried the next night.
- **Smoke test:** at least 1,000,000 triples in the raw data (`MIN_TRIPLER`), at least 36,000 `udir:Gyldighet` (`MIN_GYLDIGHET`),
  a validity period (`udir:gyldigFra`/`udir:gyldigTil`) on all subject codes, at least one inferred
  `u:Kompetansemaal_lk20`, inferred superordinate concepts from `udir.ttl` and `udir:revisjon` for both LK06 and LK20,
  without any resource having both, concepts in all five SKOS concept schemes, a subject category on all subject areas and a link to the EU
  language table on all languages, all five Dublin Core properties, `udir:bokmaalTittel` and `udir:nynorskTittel` on
  all curricula and what belongs to them, and `schema:validFrom`/`schema:validThrough`.
- **Deviations in the data** do not stop the job, but should be seen by a human. The checks are dates with years before 1990
  or after 2100, validity without a link, values N3 could not convert, links to STYRK-08, NUS and ESCO
  that need updating, competence aims that build on curricula that do not apply, the list of traditional crafts
  worthy of preservation on udir.no against the tag in Grep, and three checks of the ontology against
  the data: properties missing in `ontologi/grep.ttl`, new types without a class, and links without a counterpart for
  properties marked `owl:inverseOf`. The last three tell when Grep has changed and the ontology must follow. `nattlig-innlasting.sh` writes them
  to `AVVIK_FIL`, and `scripts/rapporter-avvik.sh` creates one issue per check, **«Avvik: name of the check»** (deviation), with the
  label `avvik`. A new check gets its own issue without changes to the script. It is assigned to
  the repository owner, who is notified. An issue is only commented on when the deviations in its check change, and is closed when they are gone.
  The deviations are also in the summary for the run in Actions, with a yellow warning. Deviations are fixed in Grep (production)
  and then disappear after the next load. Test locally with `TORRKJORING=1 bash scripts/rapporter-avvik.sh avvik.md`.
  All the checks: [docs/kontroller.en.md](docs/kontroller.en.md).
- **Why a staging graph:** a `PUT` straight to `urn:graph:grep` reads the first buffer and then deletes the old
  graph before reading more. On a newly started machine that takes more than 30 seconds, and then the Fly proxy drops the connection
  (502, 07.11.2026). `MOVE` is one call with no content to send, and one transaction. It is not retried
  automatically, because a new attempt would have moved an empty graph over the correct one.
- **Compaction:** TDB2 keeps old versions of the data, and the volume was filled to 8.1 of 10 GB after
  a few months of loads. The current data takes up around 0.7 GB. `scripts/komprimer.sh` runs
  `/$/compact/ds?deleteOld=true` after every load that actually loaded something.
- Takes around 30 minutes in production when something is loaded (upload about 5 min, `MOVE` about 15 min, normalisation about 5 min,
  compaction about 4 min), and under one minute when nothing has changed. Locally the whole job takes about 3 minutes. `concurrency: ingest` prevents two loads from running at the same time.
- **Keepalive:** GitHub disables scheduled workflows after 60 days without activity in the repository. That happened on
  16.05.2026. The job `keepalive` therefore makes an empty commit (`[skip ci]`) when the last commit is older than 50 days.

## Deploy

`deploy.yml` runs on a push to `main`, but **not** when only `ontologi/`, `scripts/`, `docs/`, `sparql/`,
`ingest-data.yml` or `*.md` have changed (`paths-ignore`). It can also be started manually.

**When deploy and loading must happen in order**, for example for changes in `fuseki/config.ttl` that affect
where the data is stored:

1. Commit with `[skip ci]` in the message, so that nothing starts automatically.
2. Actions → **PLAN-E-DEPLOY** → *Run workflow*. Wait until it is green.
3. Actions → **Ingest Grep Data** → *Run workflow*.

The message «Name has already been taken» in the deploy log is harmless. It comes from `flyctl apps create || true`.

## Secrets

| Where | Name | Note |
|---|---|---|
| Fly, app `grep-fuseki-v3` | `FUSEKI_PASSWORD` | The app is on the **Udir account** (are.mjolsnes@udir.no), not the Gmail account |
| GitHub, repository → Settings → Secrets and variables → Actions | `FUSEKI_PASSWORD`, `FUSEKI_USER` (= `admin`), `FUSEKI_PROD_URL`, `FLY_API_TOKEN` | The password must be the same in Fly and GitHub |

**Changing the password.** Use Git Bash. PowerShell on the machine runs in Constrained Language Mode and cannot make
passwords with .NET. Run one line at a time, from the repository folder:

```bash
pw=$(openssl rand -base64 48 | tr -dc 'A-Za-z0-9' | head -c 32)
echo ${#pw}                                   # skal gi 32
./flyctl.exe auth whoami                      # skal vise Udir-kontoen
printf 'FUSEKI_PASSWORD=%s\n' "$pw" | ./flyctl.exe secrets import --stage -a grep-fuseki-v3
printf '%s' "$pw" | clip                      # lim inn i GitHub-secreten FUSEKI_PASSWORD
printf ' ' | clip; unset pw
```

Then: run PLAN-E-DEPLOY (`--stage` means the password is only taken into use at deploy), and then Ingest Grep Data
to confirm.

Note: older passwords are in the git history of `fly.toml`, and the repository is public. They no longer give access.

## Local testing

Docker is not available on the machine. Test with Java and the same Fuseki distribution:

```bash
M=https://repo1.maven.org/maven2/org/apache/jena
curl -sSfO $M/apache-jena-fuseki/5.3.0/apache-jena-fuseki-5.3.0.tar.gz && tar -xzf apache-jena-fuseki-5.3.0.tar.gz
sed 's#"/fuseki/databases"#"'"$PWD"'/testdb"#' fuseki/config.ttl > /tmp/config.ttl
printf 'admin: testpass\n' > /tmp/passwd
java -Xmx2g -jar apache-jena-fuseki-5.3.0/fuseki-server.jar --port=3399 \
     --config=/tmp/config.ttl --passwd=/tmp/passwd --auth=basic &

FUSEKI_URL=http://localhost:3399 FUSEKI_USER=admin FUSEKI_PASSWORD=testpass TVING=1 \
  NT_FIL=grep.nt bash scripts/nattlig-innlasting.sh
```

`NT_FIL` skips download and conversion. **Pitfall:** RIOT run as
`java -cp fuseki-server.jar riotcmd.riot` on Windows writes log lines (`… INFO riot :: File: …`) to
standard output, that is straight into the N-Triples file. Clean it with
`tr -d '\r' < grep.nt | grep -E '^(<|_:)' > grep-ren.nt`. The official `riot` script on the GitHub runner
does not have this problem.

## The ontology

- Three kinds of names (agreed on 06.11.2026): `udir:` (`http://psi.udir.no/ontologi/`) for concepts that are not tied to
  one revision, `u:` with a capital initial for Grep classes, and `u:` in lower case for the types in the data.
  The `udir:` layer is in `ontologi/udir.ttl` and is built step by step (phase 4). New concepts are added directly in `udir:`,
  as a proposal to Udir (B6). `udir:` is only used where it adds something, for example a superordinate concept across
  the revisions. Classes that already apply to both revisions, such as `u:Fagkode`, get no `udir:` version.
- **`ontologi/grep.ttl` is today's Grep ontology** and is maintained by hand (from 2026-11-17). It replaces Udir's
  experimental draft from 2024 and the corrected version of it. The principles are at the top of the file: each
  `u:` property in the data is in the ontology and vice versa, several possible classes are given as `owl:unionOf` (several
  `rdfs:domain` means *intersection* in RDFS/OWL), and properties used on more than ten classes have no domain. Check
  against the data after a change with the queries in `docs/ontologi/sporringer.md`.
  The definitions of classes and properties (`rdfs:comment`) follow Termlosen (data.norge.no/specification/termlosen),
  and additional information on a definition is in `skos:scopeNote`.
- **Data types (B4):** `rdfs:range` in `ontologi/grep.ttl` determines the data type. The rule `02-datatyper.ru` converts
  the string values of properties with the range `xsd:dateTime`, `xsd:integer` or `xsd:decimal`. If a new
  property is to get a data type, set the range in the ontology.
- Domain and range are **not** used for inference. The inferences are calculated every night with our own SPARQL rules
  (phase 3, `sparql/utledning/`): R1 follows `rdfs:subClassOf`, R2 follows `rdfs:subPropertyOf`. Both follow what
  is in `urn:graph:ontologi`, so new classes and properties in the ontology take effect without rule changes.
- **Subproperties:** R2 follows all `rdfs:subPropertyOf`, so they must make sense. The two yes/no properties for the
  highest level (pupil and external candidate) are therefore not subproperties of a shared property (clarified 2026-11-08):
  the value can differ for pupils and external candidates. The subproperties today are in `udir.ttl` (Dublin Core, SKOS,
  schema.org).
- The classes with a capital initial were chosen because many lower-case URIs are also used as properties,
  e.g. `u:kompetansemaalsett` and `u:opplaeringsfag`.

## Troubleshooting

| Symptom | Cause and action |
|---|---|
| The data is old, no nightly runs | The workflow has been disabled after 60 days without activity. Actions → Ingest Grep Data → *Enable workflow* (requires logging in to GitHub). |
| Deploy fails when downloading Fuseki | Network problem. We use Maven Central; `archive.apache.org` has been unavailable. |
| Loading fails with 502 in the middle of a `PUT` | The Fly proxy lost the connection to the machine. See the Fuseki log in Grafana (fly.io → Monitoring), and look for «Broken token» and `[PU02] … Operation timed out`. Happened before the staging graph was introduced, because Fuseki deleted the old graph in the middle of the upload. The old data remains, because the transaction is aborted. |
| The volume fills up | Run «Komprimer databasen» (compact the database) under Actions. |
| Loading fails with 401 | The password differs in Fly and GitHub. Change it in both places (see above). |
| The first query takes 5–10 seconds | The machine was stopped when inactive (`auto_stop_machines`). The next one is fast. |
| Queries give 0 hits after a change in the configuration | The data is in the stored default graph, which is invisible with the union. Run Ingest Grep Data. |
| `flyctl`: «Could not find App» | Wrong account. `./flyctl.exe auth logout` and log in with the Udir account. |

## Loose ends

- Outdated files in the repository folder that are not in use: `ingest.ps1` (loads to the default graph), `docker-compose.yml`
  (different image, no configuration) and `shiro.ini` in the root. The one in use is in `fuseki/`.
- `Rapport_Fuseki_Azure*.docx` and `generate_report.py` are not committed.
