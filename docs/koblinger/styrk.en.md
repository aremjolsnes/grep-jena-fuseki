# Occupations: STYRK-08 and ISCO-08

A Vg3 programme area in vocational education ends in an occupation: Vg3 motor vehicle subject, light vehicles (bilfaget, lette kjøretøy) educates
motor vehicle mechanics for light vehicles. Grep has the professional title as text (`u:yrkestittel`), and text cannot be linked to statistics
or to other countries' occupations. The sandbox therefore links the programme areas to **STYRK-08**, Statistics Norway's (SSB)
occupational classification, and from there to **ISCO-08**, the international standard.

See the [overview](oversikt.en.md) for how this fits together with ESCO and NUS.

## What STYRK-08 is

STYRK-08 is SSB's standard for the classification of occupations, and is used in labour market statistics. The standard has
four levels, and the code gets one digit longer for each level:

| Level | Digits | Number | Example |
|---|---|---|---|
| Major group | 1 | 10 | `7` Craft and related trades workers |
| Sub-major group | 2 | 43 | `72` Metal, machinery and related trades workers |
| Minor group | 3 | 122 | `723` Machinery mechanics and repairers |
| Unit group | 4 | 407 | `7231` Motor vehicle mechanics and repairers |

STYRK-08 is the Norwegian version of ISCO-08 from the International Labour Organization (ILO), and the codes are the
same. Six codes are Norwegian adaptations that ISCO-08 does not have.

## How it is stored in the sandbox

STYRK-08 is a SKOS concept scheme, `udir:Styrk08`, with all 582 groups:

```turtle
styrk:7231 a skos:Concept ;
    skos:inScheme udir:Styrk08 ;
    skos:notation "7231" ;
    skos:prefLabel "Bilmekanikere"@nb ;
    skos:broader styrk:723 ;
    skos:exactMatch isco:C7231 ;
    rdfs:seeAlso <https://data.ssb.no/api/klass/v1/classifications/7/codesAt?date=2026-11-09&selectCodes=7231> .
```

| Property | Content |
|---|---|
| `skos:notation` | The STYRK code |
| `skos:prefLabel` | The name in Bokmål, as SSB has it |
| `skos:broader` | The group at the level above |
| `skos:exactMatch` | The same group in ISCO-08, with ESCO's address |
| `rdfs:seeAlso` | The code in SSB's KLASS, where the group is described |

**The addresses are the sandbox's own.** SSB has no fixed addresses for the codes. The sandbox uses
`http://psi.udir.no/ontologi/styrk08/` plus the code, with the prefix `styrk:`. The source is SSB's KLASS,
classification 7.

**The way up from an occupation to the major group:**

```sparql
SELECT ?kode ?navn WHERE {
  styrk:7231 skos:broader* ?g .
  ?g skos:notation ?kode ; skos:prefLabel ?navn .
} ORDER BY ?kode
```

`skos:broader*` follows the hierarchy upwards, and includes the starting point itself.

**All the occupations under a minor group:**

```sparql
SELECT ?kode ?navn WHERE {
  ?g skos:broader styrk:723 ; skos:notation ?kode ; skos:prefLabel ?navn .
} ORDER BY ?kode
```

## The link from the programme areas

The property `udir:yrkesklassifisering` goes from a programme area to the occupation in STYRK-08, always at the four-digit level:

```mermaid
flowchart LR
  po["d:TPBMK3----<br/>Bilfaget, lette kjøretøy<br/>professional title: Bilmekaniker, lette kjøretøy"]
  po -- "udir:yrkesklassifisering" --> s["styrk:7231<br/>Bilmekanikere"]
  s -- "skos:broader" --> s3["styrk:723"]
  s -- "skos:exactMatch" --> i["isco:C7231"]
```

**301 of 310** programme areas with a professional title have a link. Expired programme areas are included, so that those who
took the education earlier can also be placed.

| Method | Number | Means |
|---|---|---|
| `ssb-yrkeskatalog` | 194 | The professional title is in SSB's occupation catalogue (Yrkeskatalogen) with a STYRK code |
| `forslag` and `manuell` | 107 | The professional title is not in the catalogue. The code has been assessed manually in the sandbox, for 15 of them with ESCO as support. |
| `ingen` | 9 | Deliberately without a link |

The method is given in the source, [styrk.csv](https://github.com/aremjolsnes/grep-jena-fuseki/blob/main/ontologi/koblinger/styrk.csv),
and is not included in the graph.

Two rules have been followed:

- **Never major group 1 or 2.** Managers and professionals require higher education. Some programme areas are
  without a link precisely because the right group is in major group 2.
- **One code per programme area.** No programme area has two occupations.

**Programme areas without a link:**

```sparql
SELECT ?kode ?yrkestittel WHERE {
  ?p a u:Programomraade ; u:kode ?kode ; u:yrkestittel ?yrkestittel .
  FILTER(LANG(?yrkestittel) = "default")
  FILTER NOT EXISTS { ?p udir:yrkesklassifisering ?k }
} ORDER BY ?kode
```

They include media designer, drone operator and industrial surveyor. The proposals that were assessed and rejected are
in the comment field in `styrk.csv`.

## Queries

**The occupation of one programme area:**

```sparql
SELECT ?yrkestittel ?styrk ?gruppe WHERE {
  d:TPBMK3---- u:yrkestittel ?yrkestittel ; udir:yrkesklassifisering ?k .
  FILTER(LANG(?yrkestittel) = "default")
  ?k skos:notation ?styrk ; skos:prefLabel ?gruppe .
}
```

**The other way: the programme areas that educate for an occupation.** Several programme areas can lead to the same STYRK occupation:

```sparql
SELECT ?kode ?yrkestittel ?status WHERE {
  ?p udir:yrkesklassifisering styrk:7115 ; u:kode ?kode ; u:yrkestittel ?yrkestittel ; u:status ?s .
  FILTER(LANG(?yrkestittel) = "default")
  BIND(STRAFTER(STR(?s), "status_") AS ?status)
} ORDER BY ?kode
```

`styrk:7115` is carpenters and joiners. The list has both published and expired programme areas.

**Programme areas per major group.** The path `skos:broader+` goes from the occupation up to the major group:

```sparql
SELECT ?hovedgruppe ?navn (COUNT(DISTINCT ?p) AS ?antall) WHERE {
  ?h skos:topConceptOf udir:Styrk08 ; skos:notation ?hovedgruppe ; skos:prefLabel ?navn .
  OPTIONAL { ?p udir:yrkesklassifisering/skos:broader+ ?h }
} GROUP BY ?hovedgruppe ?navn ORDER BY ?hovedgruppe
```

In November 2026, 190 of 301 are in major group 7, craft and related trades workers. Major groups 0, 1 and 2 have none.

**Only current programme areas.** Add the status when you want today's offer:

```sparql
SELECT ?styrk ?gruppe (COUNT(?p) AS ?antall) WHERE {
  ?p udir:yrkesklassifisering ?k ; u:status st:publisert .
  ?k skos:notation ?styrk ; skos:prefLabel ?gruppe .
} GROUP BY ?styrk ?gruppe ORDER BY DESC(?antall) LIMIT 10
```

## ISCO-08: the bridge to Europe

Each STYRK group has `skos:exactMatch` to the same group in ISCO-08. The addresses are ESCO's, because ESCO publishes
ISCO-08 as part of its classification: `isco:C7231` is `http://data.europa.eu/esco/isco/C7231`.

576 of the 582 groups have such a link. The six without are Norwegian adaptations:

```sparql
SELECT ?kode ?navn WHERE {
  ?g skos:inScheme udir:Styrk08 ; skos:notation ?kode ; skos:prefLabel ?navn .
  FILTER NOT EXISTS { ?g skos:exactMatch ?isco }
} ORDER BY ?kode
```

No programme areas are linked to these six.

**The ISCO groups have no names in the sandbox.** Only the addresses are included, as a link to ESCO. You get the name
from the STYRK group, which is the same group:

```sparql
SELECT ?isco ?navn WHERE {
  d:TPBMK3---- udir:yrkesklassifisering ?k .
  ?k skos:exactMatch ?isco ; skos:prefLabel ?navn .
}
```

From the ISCO group the way goes on to ESCO's occupations. See [ESCO: occupations and skills](esco.en.md).

## Maintenance

`styrk.ttl` is made by `scripts/lag-styrk-ttl.py` from `styrk.csv` and SSB's KLASS. The file is not edited by hand.
Every night it is checked whether SSB has removed a code that is in use, and whether Grep has got a programme area with a
professional title that is not in `styrk.csv`. Both are reported as deviations.

A new link is a new row in `styrk.csv`:

```
programomraade,status,yrkestittel,styrk,metode,merknad
BAAMF3----,publisert,Anleggsmaskinfører,8342,ssb-yrkeskatalog,
```
