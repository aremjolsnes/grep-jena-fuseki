# Grep in CASE format

Learning platforms and edtech tools exchange curricula with the **CASE** standard (Competencies and Academic
Standards Exchange) from 1EdTech, formerly IMS Global. A tool that supports CASE can read a framework without
knowing Grep. The sandbox therefore turns the LK20 curricula into CASE 1.1, with the competence aims, the core
elements and the links to ESCO.

CASE is not a knowledge graph that Grep is linked to, like STYRK-08 and ESCO. It is an exchange format: the Grep
data is presented *in* CASE. See the [overview](oversikt.en.md) for the other links.

## What CASE is

A CASE framework is exchanged as a **package** (CFPackage) in JSON. The package has four parts:

| Part | What it is | In Grep |
|---|---|---|
| `CFDocument` | The framework: title, publisher, language, status, licence | The curriculum |
| `CFItems` | The items, with a type in `CFItemType` | Competence aim sets, competence aims and core elements |
| `CFAssociations` | Links between two nodes, with a type | The hierarchy, core elements, "builds on", "replaced by", ESCO |
| `CFDefinitions` | The code lists the package uses | The three item types |

Every object must have `identifier` (a UUID), `uri` and `lastChangeDateTime`. The association types are fixed:
`isChildOf`, `isRelatedTo`, `precedes`, `replacedBy`, `exactMatchOf` and a few more, plus custom ones with an `ext:`
prefix.

The API is a set of `GET` calls under `/ims/case/v1p1/`, for example `CFPackages/{id}` and `CFItems/{id}`.

## How it is set up in the sandbox

There are three parts:

- **`scripts/lag-case.py`** reads from the sandbox and makes one package per curriculum, as JSON files. The nightly
  job runs the script after the load and puts the files in the `case-pakker` branch.
- **The CASE API** at `https://sparql.mjolne.com/ims/case/v1p1/` serves the files (see [the API](#the-api)).
- **`ontologi/case.ttl`** describes the mapping, so it can be read and queried in the graph. The file is loaded
  into `urn:graph:ontologi` together with the rest of the ontology.

The packages are not triples in the graph. They are made from the graph. The mapping in `case.ttl` consists of
annotations (`owl:AnnotationProperty`), not equivalences: a curriculum *is* not a CFDocument, it is *turned into*
one. The annotations therefore produce no inferences.

| Property | From | To |
|---|---|---|
| `udir:caseKlasse` | Grep class | The CASE class it is turned into |
| `udir:caseElementtype` | Grep class | The value in `CFItemType` |
| `udir:caseFelt` | Grep property | The CASE attribute it fills |
| `udir:caseKobling` | Grep property | The association type it becomes |

The `case:` prefix is `https://purl.imsglobal.org/spec/case/v1p0/vocab#`, the CASE 1.0 vocabulary. We have not
found a published RDF vocabulary for 1.1. The attribute names are mostly the same.

## The mapping

| Grep | CASE |
|---|---|
| Curriculum (`u:laereplan_lk20`) | One package with one `CFDocument`. All statuses are included. |
| Competence aim set | `CFItem`, type "Competence aim set", `isChildOf` the curriculum |
| Core element | `CFItem`, type "Core element", `isChildOf` the curriculum. The description goes in `notes`, without HTML. |
| Competence aim | `CFItem`, type "Competence aim", `isChildOf` the competence aim set |
| `u:uri` | `identifier` is derived from it. The PSI goes in `officialSourceURL` (`CFDocument`) and in an `exactMatchOf` association (`CFItem`). See below. |
| `u:kode` | `humanCodingScheme`. `CFDocument` has no such attribute, so the curriculum code goes in `notes`. |
| `u:tittel` | `fullStatement` (`CFItem`) and `title` (`CFDocument`), in the language the curriculum was adopted in |
| `u:sist-endret` | `lastChangeDateTime`. Grep gives no time zone, but the times are UTC, so the script adds `Z`. |
| `u:rekkefoelge` | `sequenceNumber` on the `isChildOf` association |
| `u:etter-aarstrinn` | `educationLevel`, with the CEDS code for the grade (see [Decisions](#decisions)) |
| `u:fastsatt-spraak` | `language` (nob, nno, sme …) |
| `u:status` | `adoptionStatus`: published gives "Adopted", expired gives "Deprecated" |
| `u:gyldig-fra`, `u:gyldig-til` | `statusStartDate`, `statusEndDate` |
| Licence | `licenseURI` to NLOD 2.0 |

**Identification.** The PSI in `u:uri` is the identity, for example `http://psi.udir.no/kl06/KM1638`. CASE requires
a UUID in `identifier`, so it is derived from the PSI with UUID v5 in the URL namespace. The same PSI always gives the
same UUID, and anyone can compute it again:

```python
import uuid
uuid.uuid5(uuid.NAMESPACE_URL, "http://psi.udir.no/kl06/KM1638")   # 94edf953-7269-59a1-a15e-0ed2f5cf343c
```

Grep's own `u:id` is not used. It does not fit the CASE pattern for LK06 (`uuid:…`), and the PSI is what Grep
itself uses as the address.

**`uri`** is the address where the object can be fetched in the API, for example
`https://sparql.mjolne.com/ims/case/v1p1/CFItems/94edf953-7269-59a1-a15e-0ed2f5cf343c`. CASE requires `uri` to return
CASE JSON, and the PSI returns Grep's own data. So the curriculum's PSI goes in `officialSourceURL`, and every item
has an `exactMatchOf` association to its PSI with `targetType` `ext:Grep`. That node has its own UUID (v5 of `"grep "`
plus the PSI), so that it differs from the item's. If the API moves, `uri` changes, but `identifier` stays the same (see [If the API moves](#if-the-api-moves)).

## The associations in the packages

| Association type | From Grep | Count |
|---|---|---|
| `isChildOf` | The hierarchy: competence aim → set → curriculum, core element → curriculum | 18,368 |
| `exactMatchOf` | Each item → its PSI in Grep (`ext:Grep`) | 18,368 |
| `isRelatedTo` | Competence aim → core element (`u:tilknyttede-kjerneelementer`) | 27,065 |
| `isRelatedTo` | Competence aim → ESCO skill (`urn:graph:koblinger`) | 23,940 |
| `precedes` | `u:bygger-paa`, in the opposite direction: the aim that is built on comes first | 13,937 |
| `replacedBy` | Curriculum → the curriculum that replaces it (`u:erstattes-av`) | 73 |

The figures are from 13 December 2026: 518 curricula, 18,368 items and 101,751 associations.

**The ESCO links** are the same as in [competence aims and ESCO skills](km-esco.en.md). The SKOS relation goes in
`notes`, for example `skos:narrowMatch`. `skos:exactMatch` would become `exactMatchOf`, but no links are that strong
today. The target node has `targetType` `ext:ESCO`, because it is not a CASE object.

A link to ESCO looks like this:

```json
{
  "identifier": "4ff8def1-9b23-59ea-88bf-7dbbd5240557",
  "associationType": "isRelatedTo",
  "uri": "https://sparql.mjolne.com/ims/case/v1p1/CFAssociations/4ff8def1-9b23-59ea-88bf-7dbbd5240557",
  "originNodeURI": {
    "title": "KM9902",
    "identifier": "8bb0e394-573b-572f-956f-9ea08fb69acc",
    "uri": "https://sparql.mjolne.com/ims/case/v1p1/CFItems/8bb0e394-573b-572f-956f-9ea08fb69acc"
  },
  "destinationNodeURI": {
    "title": "kvalitetsstandarder",
    "identifier": "0f993688-e05c-5441-b60d-73e4ca3a462c",
    "uri": "http://data.europa.eu/esco/skill/8d4271ca-c9fd-40b3-875f-15f78332a49e",
    "targetType": "ext:ESCO"
  },
  "lastChangeDateTime": "2021-01-15T10:12:58Z",
  "notes": "skos:narrowMatch. Grep-sandkassens forslag, se docs/koblinger/km-esco.md."
}
```

Associations that leave the curriculum, to ESCO, to competence aims in other curricula (`precedes`) and to newer
curricula (`replacedBy`), point to nodes that are not in the package. CASE allows that.

## Queries

**The mapping.** What does each Grep class become in CASE?

```sparql
SELECT ?grepklasse ?caseklasse ?elementtype WHERE {
  ?grepklasse udir:caseKlasse ?caseklasse .
  OPTIONAL { ?grepklasse udir:caseElementtype ?elementtype }
} ORDER BY ?grepklasse
```

**What a package contains.** The items in the curriculum for Vg3 timber and glulam production:

```sparql
SELECT ?type (COUNT(DISTINCT ?x) AS ?antall) WHERE {
  VALUES (?type ?klasse) {
    ("Competence aim set" u:kompetansemaalsett_lk20)
    ("Competence aim" u:kompetansemaal_lk20)
    ("Core element" u:kjerneelement_lk20)
  }
  ?x a ?klasse ; u:tilhoerer-laereplan d:TLT03-01 .
} GROUP BY ?type
```

The package has the same 96 items: 4 sets, 89 competence aims and 3 core elements.

## Making the packages

The nightly job (`.github/workflows/ingest-data.yml`, job `case`) makes the packages after the load and puts them in
the [`case-pakker`](https://github.com/aremjolsnes/grep-jena-fuseki/tree/case-pakker) branch. The branch is
overwritten each time, so it does not grow. If the check in the script finds errors, nothing is published, and the
previous version stays.

Locally:

```
python -I -X utf8 scripts/lag-case.py --ut case-ut
python -I -X utf8 scripts/lag-case.py --ut case-ut --laereplan SAF01-04
```

The script only uses `/ds/query` and takes about 20 seconds for all curricula. It writes:

| File | Content |
|---|---|
| `CFPackages/<uuid>.json` | One package per curriculum |
| `CFDocuments.json` | All `CFDocument`s |
| `CFItemTypes.json` | The three item types |
| `laereplaner.json` | From curriculum code to the package UUID |
| `indeks/<xx>.json` | From UUID to the package, for items and associations. Split on the first two characters of the UUID, so a lookup does not have to load the whole index (256 files of about 30 kB). |

In total it is about 60 MB. Every package is checked: required attributes, the UUID pattern, the date format and
unique identifiers. If the script finds errors, it prints them and exits with code 1.

## The API

The API lives in sparql-workbench (`app/ims/case/v1p1/[...sti]/route.ts`). It is open, read-only, and answers with
the CORS header `Access-Control-Allow-Origin: *`, so it can be used straight from a browser.

| Call | Response |
|---|---|
| `GET /ims/case/v1p1/CFDocuments` | All curricula. `limit` and `offset` work. |
| `GET /ims/case/v1p1/CFDocuments/{id}` | One curriculum, with `CFPackageURI` |
| `GET /ims/case/v1p1/CFPackages/{id}` | The whole curriculum |
| `GET /ims/case/v1p1/CFItems/{id}` | One competence aim set, competence aim or core element, with `CFDocumentURI` |
| `GET /ims/case/v1p1/CFItemAssociations/{id}` | The item and the associations to and from it in the curriculum |
| `GET /ims/case/v1p1/CFAssociations/{id}` | One association |
| `GET /ims/case/v1p1/CFItemTypes/{id}` | One item type |

`{id}` is the UUID, that is UUID v5 of the PSI. Unknown identifiers give 404 with `unknownobject` in the CASE format
(`imsx_StatusInfo`), and anything that is not a UUID gives 400. `CFSubjects`, `CFConcepts`, `CFLicenses`,
`CFRubrics` and `CFAssociationGroupings` are not supported. Nor are the filters `sort`, `orderBy`, `filter` and
`fields`.

Example: the whole social studies curriculum (SAF01-05) as one package:

```
python -c "import uuid; print(uuid.uuid5(uuid.NAMESPACE_URL, 'http://psi.udir.no/kl06/SAF01-05'))"
curl https://sparql.mjolne.com/ims/case/v1p1/CFPackages/<the uuid above>
```

`laereplaner.json` in the `case-pakker` branch has the UUIDs for all curriculum codes.

**Speed.** The route fetches the files from the branch, keeps them in memory for an hour and lets Vercel's CDN cache
the responses for an hour (and serve an older response for up to a day while it fetches a new one). A response that
is not cached takes about 0.2–0.5 seconds. `CFItemAssociations` only includes associations from the same curriculum:
a `precedes` association from a competence aim in another curriculum is in that other curriculum's package.

## Decisions

Decided on 11 December 2026:

- **Time zone.** Grep gives `sist-endret` without a time zone, but the times are UTC.
- **educationLevel.** CASE has no fixed code list, but CASE tools use the American CEDS codes. The grades are matched
  by school year and age, not by content: Norwegian children start 1st grade (1. trinn) in the year they turn six,
  roughly like American "grade 1".

  | Grep | CEDS |
  |---|---|
  | 1st–10th grade (1.–10. trinn) | `01`–`10` |
  | vg1, vg2 | `11`, `12` |
  | vg3, supplementary year for general university admission (påbygging) | `13` |
  | Preparatory adult education (FOV) | `AE` (Adult Education), decided 13 December 2026 |
  | Apprenticeship (opplæring i bedrift) | no code |

  Grep's own name for the grade is in the title of the competence aim set, for example "Kompetansemål og vurdering
  10. trinn".
- **Language.** The packages are in the language the curriculum was adopted in. An English package with
  `isTranslationOf` (new in CASE 1.1) may come later.
- **LK06.** Only LK20 is included.
- **`uri`** (decided 13 December 2026) is the address in the API, not the PSI. The PSI goes in `officialSourceURL` and
  in the `exactMatchOf` associations. See [Identification](#the-mapping).

## Not certified

The API and the packages follow CASE 1.1, but are **not certified by 1EdTech**. Certification is a voluntary test
of one particular implementation, and it is not needed for other systems to read the packages. Some public
procurements, especially in the US, still require a product to be certified. Do not use the sandbox's CASE API as
the basis for a procurement or an agreement. It is an experiment, not a service from Udir.

**Validated against the schemas.** 1EdTech publishes JSON schemas for CASE 1.1
([purl.imsglobal.org/spec/case/v1p1/schema/json](https://purl.imsglobal.org/spec/case/v1p1/schema/json/)). All 518
packages and the responses from every endpoint were validated against them on 11 December 2026, without errors.
The schemas do not allow attributes beyond the standard, so the validation also catches attributes we have added
ourselves.

## Maintenance

The packages are made from the graph every time, so they follow the Grep data and the ESCO links without manual
updates. If the mapping changes, change both `scripts/lag-case.py` and `ontologi/case.ttl`. Set the date
`KARTLEGGING_ENDRET` in the script and `dcterms:modified` in `case.ttl` to the same day.

### If the API moves

`uri` is tied to the domain `sparql.mjolne.com`. That is the price of `uri` returning CASE JSON, as the standard
requires. `identifier` and the PSI are tied to Grep and do not change.

To move the API:

1. Put the route (`app/ims/case/v1p1/[...sti]/route.ts` and `lib/case.ts` in sparql-workbench) where the API is to
   live. The route builds its own links from the address it is called on, so it needs no changes.
2. Set the environment variable `CASE_API_URL` to the new address (for example `https://new.example/ims/case/v1p1`)
   in the step that runs `lag-case.py` in `.github/workflows/ingest-data.yml`.
3. The next nightly run writes all the packages again with new `uri` values.
4. Let the old address redirect (HTTP 308) to the new one for a while, so that links others have stored keep working.

**For those who use the API:** Store and compare on `identifier`, not on `uri`. CASE uses `identifier` as the key,
so a tool that fetches the packages again after a move sees the same objects at a new address, not new objects. To
link to Grep, use the PSI in the `exactMatchOf` association (`ext:Grep`) or `officialSourceURL`, which do not change
either.

## Terms

The Grep data is licensed under NLOD 2.0, and the packages have `licenseURI` pointing there. Packages with ESCO
links carry the sentence ESCO requires in `notes` on the `CFDocument`:

> **This service uses the ESCO classification of the European Commission.** The links from competence aims to ESCO
> skills are the sandbox's own proposals and not part of ESCO. See [ESCO: occupations and skills](esco.en.md#terms-of-use).

## Sources

- [CASE 1.1, information model](https://www.imsglobal.org/sites/default/files/spec/case/v1p1/information_model/caseservicev1p1_infomodelv1p0.html)
- [CASE 1.1, REST binding](https://standards.1edtech.org/case/specifications/standards/v1p1/rest)
