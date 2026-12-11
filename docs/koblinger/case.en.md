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

There are two parts:

- **`scripts/lag-case.py`** reads from the sandbox and makes one package per curriculum, as JSON files.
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
| `u:uri` | `uri`, and `identifier` is derived from it (see below) |
| `u:kode` | `humanCodingScheme`. `CFDocument` has no such attribute, so the curriculum code goes in `notes`. |
| `u:tittel` | `fullStatement` (`CFItem`) and `title` (`CFDocument`), in the language the curriculum was adopted in |
| `u:sist-endret` | `lastChangeDateTime` |
| `u:rekkefoelge` | `sequenceNumber` on the `isChildOf` association |
| `u:etter-aarstrinn` | `educationLevel`, with Grep's short form ("10. trinn", "vg1") |
| `u:fastsatt-spraak` | `language` (nob, nno, sme …) |
| `u:status` | `adoptionStatus`: published gives "Adopted", expired gives "Deprecated" |
| `u:gyldig-fra`, `u:gyldig-til` | `statusStartDate`, `statusEndDate` |
| Licence | `licenseURI` to NLOD 2.0 |

**Identification.** The PSI in `u:uri` is the identity, for example `http://psi.udir.no/kl06/KM1638`. It is used as
`uri`. CASE requires a UUID in `identifier`, so it is derived from the PSI with UUID v5 in the URL namespace. The
same PSI always gives the same UUID, and anyone can compute it again:

```python
import uuid
uuid.uuid5(uuid.NAMESPACE_URL, "http://psi.udir.no/kl06/KM1638")   # 94edf953-7269-59a1-a15e-0ed2f5cf343c
```

Grep's own `u:id` is not used. It does not fit the CASE pattern for LK06 (`uuid:…`), and the PSI is what Grep
itself uses as the address.

## The associations in the packages

| Association type | From Grep | Count |
|---|---|---|
| `isChildOf` | The hierarchy: competence aim → set → curriculum, core element → curriculum | 18,368 |
| `isRelatedTo` | Competence aim → core element (`u:tilknyttede-kjerneelementer`) | 27,065 |
| `isRelatedTo` | Competence aim → ESCO skill (`urn:graph:koblinger`) | 23,940 |
| `precedes` | `u:bygger-paa`, in the opposite direction: the aim that is built on comes first | 13,937 |
| `replacedBy` | Curriculum → the curriculum that replaces it (`u:erstattes-av`) | 73 |

The figures are from 11 December 2026: 518 curricula, 18,368 items and 83,383 associations.

**The ESCO links** are the same as in [competence aims and ESCO skills](km-esco.en.md). The SKOS relation goes in
`notes`, for example `skos:narrowMatch`. `skos:exactMatch` would become `exactMatchOf`, but no links are that strong
today. The target node has `targetType` `ext:ESCO`, because it is not a CASE object.

A link to ESCO looks like this:

```json
{
  "identifier": "4ff8def1-9b23-59ea-88bf-7dbbd5240557",
  "associationType": "isRelatedTo",
  "uri": "urn:uuid:4ff8def1-9b23-59ea-88bf-7dbbd5240557",
  "originNodeURI": {
    "title": "KM9902",
    "identifier": "8bb0e394-573b-572f-956f-9ea08fb69acc",
    "uri": "http://psi.udir.no/kl06/KM9902"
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

```
python -I -X utf8 scripts/lag-case.py --ut case-ut
python -I -X utf8 scripts/lag-case.py --ut case-ut --laereplan SAF01-04
```

The script only uses `/ds/query` and takes about 20 seconds for all curricula. It writes:

| File | Content |
|---|---|
| `CFPackages/<uuid>.json` | One package per curriculum (the response to `CFPackages/{id}`) |
| `CFDocuments.json` | All `CFDocument`s (the response to `CFDocuments`) |
| `indeks.json` | From UUID to package for items and associations, and from curriculum code to UUID |

In total it is about 60 MB. Every package is checked: required attributes, the UUID pattern, the date format and
unique identifiers. If the script finds errors, it prints them and exits with code 1.

## What remains

The packages are made, but not yet published. For a CASE tool to read them, we need:

1. **An address.** For example a route in sparql-workbench, `https://sparql.mjolne.com/ims/case/v1p1/...`, that
   reads the files. `CFItems/{id}` and `CFItemAssociations/{id}` look up `indeks.json`.
2. **A nightly run.** The script runs after the load, and the files are placed where the route reads them.

Open questions:

- **Time zone.** Grep gives `sist-endret` without a time zone. The script treats the times as UTC. This is not
  confirmed.
- **educationLevel.** CASE has no fixed code list. American tools often use the CEDS codes ("09", "10"), but the
  Norwegian 10th grade (10. trinn) is not the same as American "grade 10". The sandbox uses Grep's short form.
- **Language.** The packages are in the language the curriculum was adopted in. An English package can be made
  where the translation exists, with `isTranslationOf` (new in CASE 1.1) between the items.
- **LK06.** Only LK20 is included.
- **Certification.** 1EdTech has a test suite for CASE providers. Whether it requires membership has not been
  checked.

## Maintenance

The packages are made from the graph every time, so they follow the Grep data and the ESCO links without manual
updates. If the mapping changes, change both `scripts/lag-case.py` and `ontologi/case.ttl`. Set the date
`KARTLEGGING_ENDRET` in the script and `dcterms:modified` in `case.ttl` to the same day.

## Terms

The Grep data is licensed under NLOD 2.0, and the packages have `licenseURI` pointing there. Packages with ESCO
links carry the sentence ESCO requires in `notes` on the `CFDocument`:

> **This service uses the ESCO classification of the European Commission.** The links from competence aims to ESCO
> skills are the sandbox's own proposals and not part of ESCO. See [ESCO: occupations and skills](esco.en.md#terms-of-use).

## Sources

- [CASE 1.1, information model](https://www.imsglobal.org/sites/default/files/spec/case/v1p1/information_model/caseservicev1p1_infomodelv1p0.html)
- [CASE 1.1, REST binding](https://standards.1edtech.org/case/specifications/standards/v1p1/rest)
