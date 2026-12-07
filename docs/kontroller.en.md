# Checks of the Grep data

*[Norsk](kontroller.md)*

After each load, `scripts/nattlig-innlasting.sh` runs a number of checks on the data. They find things a person
should look at, but do not stop the load. Deviations are fixed in Grep (production), or in the sandbox's own files
when those are out of date, and disappear after the next load.

## How deviations are reported

Each check that finds something gets its own issue in the repository, **«Avvik: name of the check»** (deviation),
with the label [`avvik`](https://github.com/aremjolsnes/grep-jena-fuseki/issues?q=is%3Aissue+is%3Aopen+label%3Aavvik).
The issue is assigned to the repository owner, who is notified. It is only updated and commented on when the
deviations in its check change, and is closed when the check no longer finds anything. The deviations are also in
the summary for the run in GitHub Actions. This is done by `scripts/rapporter-avvik.sh`.

If the query or script in a check fails, it is not reported as «no deviations». The run gets a yellow warning
(«Kontroll feilet», check failed), the summary lists the check, and its issue is left unchanged until the check works again.

The admin page in SPARQL Workbench (`/admin/avvik`) shows the same issues.

## The checks

The names are in Norwegian, as they appear in the issue titles. The order is the same as in
`scripts/nattlig-innlasting.sh`.

### The data in Grep

| Check | What it finds | What to do |
| --- | --- | --- |
| Datoer med urimelig årstall (dates with an unreasonable year) | Dates before 1990 or after 2100. 1970-01-01 and 2100-12-31 are the sandbox's own values for open ends and are not counted. | Probably a typo. Fixed in Grep. |
| Gyldighet uten kobling (validity without a link) | Validity information for a link the resource does not have. It is not included in `urn:graph:normalisert` (N1). | Fixed in Grep. |
| Verdier med feil format (values in the wrong format) | Properties that should be a date or a number (the range in the ontology), where the value does not fit the format. N3 leaves them as text. Shows at most 200. | Fixed in Grep. |
| Mellomrom først, sist eller dobbelt (space at the start, at the end or doubled) | Unnecessary spaces in text values (all properties). The report is grouped by status: published first, then expired. «først»/«sist» (start/end): the text without HTML tags starts or ends with a space. «dobbelt» (double): two spaces in a row in the text as stored. «dobbelt ved tagg» (double at tag): a space on both sides of a tag (`word </b> word`). It is invisible in HTML, but becomes two spaces for consumers that strip the tags. Only known HTML tags count as tags; placeholders such as `<fagkode>` are text. Non-breaking spaces (U+00A0 or `&nbsp;`) count as spaces; a single one inside the text is correct and not flagged. In the excerpt, superfluous spaces are shown as ␣, non-breaking spaces as ⍽ and the tag as ¦. The report includes the curriculum and competence aim set and is sorted by them, like «Bokmål og nynorsk blandet». | Fixed in Grep: remove one of the spaces. |
| Grav aksent der det skal være akutt (grave accent where it should be acute) | Words with a grave accent where Norwegian uses an acute one, for example «idè» for «idé» and «èn» for «én». The report is grouped by status: published first, then expired. è, ì and ù are flagged everywhere, ò only outside Nynorsk, because the Nynorsk dictionary allows ò in some forms (òg, ròte, hòl). à is left out (à as in «4 à 5» is correct). | Fixed in Grep. |
| Bokmål og nynorsk blandet (Bokmål and Nynorsk mixed) | Texts tagged Nynorsk with words that mark Bokmål, and the other way round. The words are found in the Grep data itself: common in one written standard and hardly ever used in the other (see [maalform-ord.md](maalform-ord.md), Norwegian). Quotations can give hits, for instance from the Education Act, which is in Nynorsk. The report includes the curriculum (læreplan) and competence aim set (kompetansemålsett) and is sorted by them, so it can be sent to those responsible for each curriculum. The columns only show what the object belongs to, so curricula, global verbs and subject codes have no curriculum; they are sorted by their own code. The report is grouped by the status of the object: published first, then expired. For training subjects (opplæringsfag) all curricula and competence aim sets are shown, expired ones included, so there may be several. | Move the text to the right written standard, or translate the rest. |
| Publisert peker på utgått (published points to expired) | Published objects with a link still in force to something with status expired (training subject, curriculum reference, associated curricula, after subject). Left out: `bygger-paa` (own check), `erstatter`/`erstattes-av` and links to LK06. | End the link, or check whether the other object was set as expired too early. |
| Kobling gjelder lenger enn det den peker på (link lasts longer than what it points to) | Links whose valid-to date is later than the valid-to date of the object they point to. | End the link earlier, or fix the valid-to date of the other object. |
| Bygger på læreplan som ikke gjelder (builds on a curriculum no longer in force) | Competence aims in a curriculum in force today that build on (`u:bygger-paa`) aims in a curriculum no longer in force. One row per pair of curricula, with the status of both, grouped by status. | Assessed by those responsible for the subjects. See [avvik-bygger-paa.md](avvik-bygger-paa.md) (Norwegian). |
| Verneverdige tradisjonshåndverksfag: udir.no og Grep er ulike (traditional crafts worthy of preservation: udir.no and Grep differ) | The list of traditional crafts worthy of preservation on udir.no against the tag `d:verneverdig_tradisjonshaandverk` in Grep (`scripts/sjekk-verneverdige.py`). | A person decides whether the list or Grep should be fixed. |
| Endringsloggen stemmer ikke med dataene (the change log does not match the data) | Changes from the last 30 days in the [change log](https://data.udir.no/kl06/v201906/endringer) where the data does not show what the comment says (`scripts/sjekk-endringslogg.py`). Recognises English, Northern Sami and Nynorsk title, ISO code, «settes utgått» (set as expired), the tag for crafts worthy of preservation, links to training subjects and programme areas, corrected years and new objects. Other comments are only checked for the object existing. Only the newest change of each kind per object counts. | Fix in Grep, or consider whether the comment is inaccurate. |

### The links to STYRK-08, NUS and ESCO

These check the sandbox's own links in `ontologi/koblinger/` (`scripts/sjekk-koblinger.py` for the last three).

| Check | What it finds | What to do |
| --- | --- | --- |
| Kobling til ukjent programområde (link to an unknown programme area) | Programme areas in `styrk.csv` or `nus.csv` that do not exist in the Grep data. | Remove the row or fix the code. |
| Kode tatt ut av klassifikasjonen hos SSB (code removed from the classification by SSB) | Codes in `styrk.csv` or `nus.csv` that do not exist in the version of STYRK-08 or NUS in force today. | Choose a new code and run `scripts/lag-styrk-ttl.py` or `lag-nus-ttl.py` again. |
| Nye programområder som ikke er vurdert (new programme areas not assessed) | Programme areas in Grep missing from `nus.csv` (all) or `styrk.csv` (those with an occupational title). | Add a row, if need be with the method «ingen» (none). |
| Ny ESCO-versjon (new ESCO version) | ESCO has published a newer version than the one the sandbox is built on. | Download it and run `scripts/lag-esco-ferdigheter-ttl.py` and `lag-esco-ttl.py` again. |

### The ontology against the data

These catch when Grep has changed and `ontologi/grep.ttl` must follow. See
[Using the ontology in queries](ontologi/sporringer.en.md#checking-the-data-against-the-ontology).

| Check | What it finds | What to do |
| --- | --- | --- |
| Egenskap mangler i ontologien (property missing in the ontology) | Properties in Grep that are not in `ontologi/grep.ttl`. | Add it with name, description, domain and range. |
| Ny type i dataene (new type in the data) | Types in Grep not linked to any class. The resources then get no types (R1), revision (R3) or place in the concept schemes (R4). | Add the class and the type link to `grep.ttl`, and consider broader concept and revision in `udir.ttl`. |
| Kobling uten motpart (link without a counterpart) | Links marked `owl:inverseOf` that exist in only one direction in Grep. | Probably an error in Grep. If it is intended, `owl:inverseOf` is removed from the ontology. |

## LK06

LK06 is history, and the checks that look at text and links leave it out. These are the objects the sandbox tags with
`udir:revisjon udir:LK06` (R3): curricula, competence aims, competence aim sets, main areas and programme subjects in LK06.
Subject codes, training subjects, programme areas and the like belong to both revisions, have no `udir:revisjon` and are included.

## Looked at, but not included

- **Valid from after valid to**, on links or objects: no findings (03.12.2026).
- **Links that start before the object they point to:** 1,093 (03.12.2026), nearly all with the link from 2022-08-01 and
  the subject code from 2023-01-01. A pattern, not individual errors. Worth raising internally.
- **Identical titles on different valid codes of the same type:** may well be intended. Worth raising internally.
- **Missing English or Northern Sami title:** not a deviation, but a reminder list for those responsible for the subjects.

## Adding a new check

Add a call to `avvik` in `scripts/nattlig-innlasting.sh`, next to the others:

```bash
avvik "Navn på kontrollen" \
  "Explanation: what was found, and what a person should do." \
  "Column 1,Column 2" "$(kontroll sporr_alle "SELECT ...")"
```

The last argument is CSV rows, one per finding, from a SPARQL query or a script. No rows means no deviations.
`kontroll` in front of the command makes a failure count as a failed check, not as no deviations. Use it for
scripts too, for example `$(kontroll "${PYTHON:-python3}" "$REPO/scripts/sjekk-verneverdige.py")`. Commas in values
split the columns. Non-ASCII characters in the query should be written as escapes (backslash, u and the character
code), because Git Bash on Windows breaks them in the curl argument.
The name becomes the title of the issue, so it should not be changed later: the old issue is then closed and a
new one created. `scripts/rapporter-avvik.sh` needs no change. Also add the check to the tables above.
