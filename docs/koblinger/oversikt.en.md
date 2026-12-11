# Linked knowledge graphs: overview

Grep describes education and training: curricula, competence aims, subjects and programme areas. Grep says little about what lies
outside: which occupations an education leads to, how it is classified in statistics, and which skills
working life asks for. Other knowledge graphs exist for that. The sandbox links Grep to them, so that one
query can go from a competence aim to an occupation, or from a programme area to a European field of education.

| Page | Content |
|---|---|
| **Overview** (this page) | What is linked, the relations, who made what |
| [Occupations: STYRK-08 and ISCO-08](styrk.en.md) | The programme areas linked to Statistics Norway's (SSB) occupational classification |
| [ESCO: occupations and skills](esco.en.md) | The EU classification of occupations and skills |
| [Competence aims and ESCO skills](km-esco.en.md) | The links from competence aims, with SSSOM |
| [Education: NUS and ISCED](nus.en.md) | The programme areas linked to SSB's classification of education |
| [Grep in CASE format](case.en.md) | The curricula as CASE packages for learning platforms, with the links to ESCO |

The code lists inside Grep (subject types, languages etc.) and the link to the EU language table are described under
[Concept schemes (SKOS)](../ontologi/begrepssystemer.en.md).

## The map

```mermaid
flowchart LR
  km["Competence aim<br/>(Grep)"]
  po["Programme area<br/>(Grep)"]
  styrk["STYRK-08<br/>occupational groups (SSB)"]
  isco["ISCO-08<br/>occupational groups"]
  yrke["ESCO occupations"]
  ferd["ESCO skills"]
  nus["NUS<br/>education (SSB)"]
  iscedf["ISCED-F 2013<br/>fields of education"]
  isced["ISCED 2011<br/>level"]
  po -- "udir:yrkesklassifisering" --> styrk
  styrk -- "skos:exactMatch" --> isco
  yrke -- "skos:broader" --> isco
  ferd -- "esco:isEssentialSkillFor<br/>esco:isOptionalSkillFor" --> yrke
  km -- "skos:narrowMatch etc." --> ferd
  po -- "udir:utdanningsklassifisering" --> nus
  nus -- "skos:broadMatch" --> iscedf
  nus -- "skos:broadMatch" --> isced
  ferd -- "skos:broader" --> iscedf
```

There are two ways out of Grep:

- **The occupation route** goes from a Vg3 programme area to the occupational group in STYRK-08, on to the same group in ISCO-08
  and from there to ESCO's occupations and the skills they require. The competence aims in the Vg3 curricula are linked directly to
  the skills.
- **The education route** goes from a programme area, at all levels, to the education in NUS, and on to the field of education and
  level in ISCED.

The routes meet in ISCED-F: ESCO's knowledge skills are organised under the same fields of education that the NUS codes point
to.

## The vocabularies

| Vocabulary | Owner | Prefix | In the sandbox | Number |
|---|---|---|---|---|
| STYRK-08 | SSB | `styrk:` | All the groups at four levels | 582 |
| ISCO-08 | ILO, published by ESCO | `isco:` | Only the addresses, as links | 576 |
| ESCO occupations | The European Commission | (ESCO's addresses) | The occupations under the ISCO groups the programme areas are linked to | 727 |
| ESCO skills | The European Commission | (ESCO's addresses) | The skills of the occupations, and all transversal skills | 6,606 |
| NUS | SSB | `nus:` | The codes the programme areas use, and the groups above | 593 |
| ISCED-F 2013 | UNESCO, published by ESCO | `iscedf:` | The fields of education | 125 |
| ISCED 2011 | UNESCO | `isced2011:` | The levels the NUS codes point to | 5 |
| EU language table | The Publications Office of the EU | (the EU's addresses) | Only the addresses | 10 |

Everything is in the graph `urn:graph:koblinger`, about 338,000 triples. The exception is the link to the EU language table,
which is inferred every night and is in `urn:graph:utledet`.

**The addresses.** Where the owner has fixed addresses, the sandbox uses them: ESCO, ISCO-08, ISCED-F and the EU
language table. SSB has no fixed addresses for the codes in STYRK-08 and NUS, and the EU's addresses for ISCED 2011 did
not work. For these, the sandbox makes its own addresses, in `http://psi.udir.no/ontologi/`. These addresses are the sandbox's
own and not something SSB or Udir has adopted.

**What is in the graph now**, per type:

```sparql
SELECT ?type (COUNT(DISTINCT ?s) AS ?antall) WHERE {
  GRAPH <urn:graph:koblinger> { ?s a ?type }
} GROUP BY ?type ORDER BY DESC(?antall)
```

## The relations

Almost everything is expressed with SKOS. There are two kinds of relations, and the difference is important.

**Within one vocabulary**, the hierarchy is used:

| Relation | Means | Example |
|---|---|---|
| `skos:broader` | the concept above | `styrk:7231` (motor vehicle mechanics) → `styrk:723` |
| `skos:inScheme` | the concept scheme the concept belongs to | `styrk:7231` → `udir:Styrk08` |
| `skos:topConceptOf` | the concept is at the top of the scheme | `styrk:7` → `udir:Styrk08` |

**Between two vocabularies**, the mapping relations are used. They say how well two concepts correspond to each other:

| Relation | Means | Used for |
|---|---|---|
| `skos:exactMatch` | the same concept | STYRK-08 → ISCO-08, language → EU language table |
| `skos:closeMatch` | about the same | competence aim → ESCO skill |
| `skos:broadMatch` | the other concept is broader | NUS → ISCED, competence aim → ESCO skill |
| `skos:narrowMatch` | the other concept is narrower | competence aim → ESCO skill |
| `skos:relatedMatch` | related, without being above or below | competence aim → ESCO skill |

The relation is read from the subject. `nus:455204 skos:broadMatch iscedf:0716` means that the field of education is broader than
the NUS code.

Two relations are the sandbox's own and go out of Grep:

| Relation | From | To |
|---|---|---|
| `udir:yrkesklassifisering` | programme area | occupational group in STYRK-08 |
| `udir:utdanningsklassifisering` | programme area | education in NUS |

Both are described in the ontology (`ontologi/udir.ttl`). From ESCO come `esco:isEssentialSkillFor` and
`esco:isOptionalSkillFor`, which go from skill to occupation.

## Who made the links?

The vocabularies are official. The links between them are of different kinds, and you should know which ones you build on:

| Link | Number | Source |
|---|---|---|
| STYRK-08 → ISCO-08 | 576 | The same codes. STYRK-08 is based on ISCO-08. |
| ESCO occupation → ISCO-08, skill → occupation | 727 and 26,650 | ESCO itself |
| NUS → ISCED-F and ISCED 2011 | 858 | SSB's correspondence tables |
| Programme area → STYRK-08 | 301 | 194 from SSB's occupation catalogue (Yrkeskatalogen), 107 assessed manually in the sandbox |
| Programme area → NUS | 492 | The sandbox's proposal. 421 have the same name and year level as the NUS code. |
| Competence aim → ESCO skill | 23,940 | The sandbox's proposal from a language model. 454 have been assessed by a human. |
| Language → EU language table | 10 | The same ISO 639 codes |

The links from programme areas and competence aims are the sandbox's own. There is no official table from
programme area to NUS or from competence aim to ESCO. Use them as an experiment, not as the definitive answer.

The sources of the sandbox's own links are open files in the repository, where the method is given for each link:
[styrk.csv](https://github.com/aremjolsnes/grep-jena-fuseki/blob/main/ontologi/koblinger/styrk.csv),
[nus.csv](https://github.com/aremjolsnes/grep-jena-fuseki/blob/main/ontologi/koblinger/nus.csv) and
[km-esco/](https://github.com/aremjolsnes/grep-jena-fuseki/tree/main/ontologi/koblinger/km-esco).

## Querying across

Because everything is in the same graph, one query can follow the whole route. Three examples:

**From programme area to occupations and skills.** How many ESCO occupations and essential skills lie behind
three programme areas?

```sparql
SELECT ?programomraade ?styrk ?yrkesgruppe
       (COUNT(DISTINCT ?y) AS ?escoYrker) (COUNT(DISTINCT ?f) AS ?ferdigheter) WHERE {
  VALUES ?p { d:TPBTK3---- d:HSHEA3---- d:ELELE3---- }
  ?p u:tittel ?programomraade ; udir:yrkesklassifisering ?k .
  FILTER(LANG(?programomraade) = "default")
  ?k skos:notation ?styrk ; skos:prefLabel ?yrkesgruppe ; skos:exactMatch ?isco .
  ?y skos:broader+ ?isco ; a esco:Occupation .
  ?f esco:isEssentialSkillFor ?y .
} GROUP BY ?programomraade ?styrk ?yrkesgruppe
```

**From competence aim to occupations.** Which occupations need the skills in one competence aim?

```sparql
SELECT ?yrke (COUNT(DISTINCT ?f) AS ?ferdigheter) WHERE {
  d:KM8644 skos:closeMatch|skos:narrowMatch ?f .
  ?f esco:isEssentialSkillFor ?y .
  ?y skos:prefLabel ?yrke .
} GROUP BY ?yrke ORDER BY DESC(?ferdigheter) LIMIT 10
```

**From skill to curricula.** Which curricula have a competence aim that covers an ESCO skill (here *balance tyres*)?

```sparql
SELECT ?laereplan ?kode ?relasjon WHERE {
  ?f skos:prefLabel "balansere dekk"@nb .
  ?km ?r ?f ; u:kode ?kode ; u:tilhoerer-laereplan/u:kode ?laereplan .
  VALUES ?r { skos:closeMatch skos:narrowMatch skos:broadMatch skos:relatedMatch }
  BIND(STRAFTER(STR(?r), "#") AS ?relasjon)
} ORDER BY ?laereplan
```

## Updating and checking

The links are files in the repository, made by scripts, and are loaded at every load. They do not change by themselves
when SSB or ESCO publishes something new. Instead, the nightly job checks whether they are out of date, and
reports deviations:

| Check | Reports when |
|---|---|
| Expired codes | SSB has removed a STYRK or NUS code that is in use |
| New programme areas | Grep has got a programme area that has not been assessed |
| ESCO version | ESCO has published a newer version than the one the sandbox uses (v1.2.1) |

The deviations become an issue in the repository and are fixed by hand. See [Operations and setup](../../README.en.md#nightly-loading).

## Terms of use

STYRK-08 and NUS are SSB's classifications, fetched from SSB's KLASS. ESCO is used according to the European Commission's terms, which
require this sentence:

> **This service uses the ESCO classification of the European Commission.** The sandbox has a *modified* version of ESCO:
> only an extract, and the language code has been changed from `no` to `nb`. The links from Grep to ESCO are the
> sandbox's own and not part of ESCO. See [ESCO: occupations and skills](esco.en.md#terms-of-use).
