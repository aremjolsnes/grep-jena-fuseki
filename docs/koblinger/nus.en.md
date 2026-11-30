# Education: NUS and ISCED

A programme area is an education, and education is classified in statistics. In Norway, SSB does this with **NUS**,
the Norwegian Standard Classification of Education. Internationally, **ISCED** from UNESCO is used, which has one classification
for fields of education and one for levels. The sandbox links the programme areas to NUS, and NUS on to ISCED, so that Grep
can be combined with education statistics and with European data.

The occupation link ([STYRK-08](styrk.en.md)) only applies to Vg3 in vocational education. The education link applies to **all
the programme areas**, including Vg1, Vg2 and general studies.

See the [overview](oversikt.en.md) for the whole picture.

```mermaid
flowchart LR
  po["d:TPBMK3----<br/>Bilfaget, lette kjøretøy"]
  po -- "udir:utdanningsklassifisering" --> n["nus:455204<br/>Bilfaget, lette kjøretøy, Vg3"]
  n -- "skos:broader" --> g["nus:4552<br/>Mekaniske fag"]
  n -- "skos:broadMatch" --> f["iscedf:0716<br/>motor vehicles, ships and aircraft"]
  n -- "skos:broadMatch" --> l["isced2011:354<br/>upper secondary, vocational"]
```

## What NUS is

NUS groups Norwegian education at all levels, from primary school to doctorate, with a six-digit code. The digits have
meaning, and the code can be read from the left:

| Digits | Level in NUS | Example | In the sandbox |
|---|---|---|---|
| 1 | Level | `4` Upper secondary education, final year | 2 |
| 2 | Field | `45` Natural sciences, vocational and technical subjects | 16 |
| 3 | Subject group | `455` Electronics, mechanics and machinery | 50 |
| 4 | Education group | `4552` Mechanics | 89 |
| 6 | Single education | `455204` Bilfaget, lette kjøretøy, Vg3 (motor vehicle subject, light vehicles) | 436 |

The sandbox only has the part of NUS that the programme areas use: 436 single educations and the 157 groups above
them. Of the levels there are therefore only two:

| Level | Means | Programme areas |
|---|---|---|
| `3` | Upper secondary, basic education (Vg1 and Vg2) | 147 |
| `4` | Upper secondary, final education (Vg3) | 344 |

## How it is stored in the sandbox

NUS is a SKOS concept scheme, `udir:Nus`:

```turtle
nus:455204 a skos:Concept ;
    skos:inScheme udir:Nus ;
    skos:notation "455204" ;
    skos:prefLabel "Bilfaget, lette kjøretøy, Vg3"@nb ;
    skos:broader nus:4552 ;
    skos:broadMatch iscedf:0716 , isced2011:354 .
```

| Property | Content |
|---|---|
| `skos:notation` | The NUS code |
| `skos:prefLabel` | The name in Bokmål, as SSB has it |
| `skos:broader` | The group above |
| `skos:broadMatch` | The field of education in ISCED-F 2013 and the level in ISCED 2011 |

**The addresses are the sandbox's own**, `http://psi.udir.no/ontologi/nus/` plus the code, because SSB has no fixed
addresses for the codes. The source is SSB's KLASS, classification 36. Which NUS version the sandbox uses is given on
the concept scheme:

```sparql
SELECT ?versjon WHERE { udir:Nus owl:versionInfo ?versjon }
```

**The way up from a programme area:**

```sparql
SELECT ?kode ?navn WHERE {
  d:TPBMK3---- udir:utdanningsklassifisering/skos:broader* ?g .
  ?g skos:notation ?kode ; skos:prefLabel ?navn .
} ORDER BY ?kode
```

## The link from the programme areas

`udir:utdanningsklassifisering` goes from a programme area to the single education in NUS. **491 of 497**
programme areas have a link.

> There is no official table from programme area to NUS. The link is the sandbox's proposal.

| Method | Number | Means |
|---|---|---|
| `ssb-navn` | 421 | The programme area has the same name and year level as the NUS code, for example «Bilfaget, lette kjøretøy» at Vg3 and NUS 455204 «Bilfaget, lette kjøretøy, Vg3» |
| `som-vanlig-utgave` | 29 | Variants for Steiner schools, Montessori schools and the German School. They get the same code as the ordinary version of the programme area. |
| `forslag` | 20 | The name is not quite the same, but the link is considered certain |
| `manuell` | 21 | The name did not match. Assessed by a human. |
| `ingen` | 6 | Without a link, for example placeholders from Reform 94 |

The method is given in the source, [nus.csv](https://github.com/aremjolsnes/grep-jena-fuseki/blob/main/ontologi/koblinger/nus.csv),
and is not included in the graph.

Three things to know:

- **New and old scheme.** If the education exists in NUS in both the new and the old scheme, expired programme areas get
  the code for the old scheme and published ones the code for the new.
- **Older names.** If NUS has not got the new name, the code is for an older version: «Sykkelmekanikerfaget» is
  linked to NUS 455240 «Sykkelreparatør, VK II».
- **Several programme areas can have the same code.** Six programme areas are linked to «Studiespesialisering, Vg1» (general studies, Vg1).

**Programme areas without a link:**

```sparql
SELECT ?kode ?tittel WHERE {
  ?p a u:Programomraade ; u:kode ?kode ; u:tittel ?tittel .
  FILTER(LANG(?tittel) = "default")
  FILTER NOT EXISTS { ?p udir:utdanningsklassifisering ?n }
} ORDER BY ?kode
```

**NUS codes shared by several programme areas:**

```sparql
SELECT ?nus ?utdanning (COUNT(?p) AS ?antall) WHERE {
  ?p udir:utdanningsklassifisering ?n .
  ?n skos:notation ?nus ; skos:prefLabel ?utdanning .
} GROUP BY ?nus ?utdanning HAVING(COUNT(?p) > 1) ORDER BY DESC(?antall)
```

**A whole education programme**, with the NUS code for each programme area that applies today:

```sparql
SELECT ?kode ?programomraade ?nus ?utdanning WHERE {
  ?p u:utdanningsprogram-referanse d:TP ; u:status st:publisert ;
     u:kode ?kode ; u:tittel ?programomraade ; udir:utdanningsklassifisering ?n .
  FILTER(LANG(?programomraade) = "default")
  ?n skos:notation ?nus ; skos:prefLabel ?utdanning .
} ORDER BY ?nus
```

`d:TP` is Technology and industrial production (Teknologi- og industrifag). Sorted by the NUS code, Vg1 and Vg2 come first (level 3) and Vg3 after
(level 4).

## ISCED-F 2013: the field of education

ISCED-F is UNESCO's classification of *fields of education and training*. It has three levels:

| Level | Digits | Example | In the sandbox |
|---|---|---|---|
| Broad field | 2 | `07` engineering, manufacturing and construction | 11 |
| Narrow field | 3 | `071` engineering and engineering trades | 33 |
| Detailed field | 4 | `0716` motor vehicles, ships and aircraft | 81 |

The addresses and the Norwegian names are ESCO's, because ESCO publishes ISCED-F as part of its classification:
`iscedf:0716` is `http://data.europa.eu/esco/isced-f/0716`. The levels are connected with `skos:broader`.

The NUS codes point to the detailed field with `skos:broadMatch`, according to SSB's correspondence table. The relation
is «broader» because the field covers more than the single education. 429 of the 436 codes have such a link, to
44 different fields.

**Programme areas per broad field:**

```sparql
SELECT ?kode ?fagfelt (COUNT(DISTINCT ?p) AS ?antall) WHERE {
  ?p udir:utdanningsklassifisering/skos:broadMatch/skos:broader* ?b .
  FILTER(REGEX(STR(?b), "isced-f/[0-9]{2}$"))
  ?b skos:prefLabel ?fagfelt .
  BIND(STRAFTER(STR(?b), STR(iscedf:)) AS ?kode)
} GROUP BY ?kode ?fagfelt ORDER BY DESC(?antall)
```

The path goes from the programme area to the NUS code, across to ISCED-F and up to the broad field. The filter selects
the addresses with two digits.

**All the programme areas in one field**, across education programmes:

```sparql
SELECT ?kode ?tittel ?detaljert WHERE {
  ?p udir:utdanningsklassifisering/skos:broadMatch ?f ; u:kode ?kode ; u:tittel ?tittel ;
     u:status st:publisert .
  ?f skos:broader* iscedf:071 ; skos:prefLabel ?detaljert .
  FILTER(LANG(?tittel) = "default")
} ORDER BY ?detaljert ?kode
```

## ISCED 2011: the level

ISCED 2011 classifies levels of education. The NUS codes point to the level of completed education (*attainment*),
also with `skos:broadMatch` and according to SSB's correspondence table. Five levels are in use:

| Code | Means | Programme areas |
|---|---|---|
| `244` | Completed lower secondary, with access to upper secondary | 109 |
| `343` | Upper secondary, general, without direct access to higher education | 1 |
| `344` | Upper secondary, general, with access to higher education | 35 |
| `353` | Upper secondary, vocational, without direct access to higher education | 1 |
| `354` | Upper secondary, vocational, with access to higher education | 338 |

The first digit is the level (2 is lower secondary, 3 is upper secondary), the second digit is the orientation (4 is general,
5 is vocational), and the third says whether the level is completed and what it gives access to. Of the 119 NUS codes for Vg1
and Vg2, 84 point to 244, and most of the others to 354.

**The addresses are the sandbox's own** (`isced2011:`), in the concept scheme `udir:Isced2011`. The EU has addresses for
ISCED 2011, but they did not work when the link was made. The names are in English.

**Programme areas per ISCED level:**

```sparql
SELECT ?isced ?nivaa (COUNT(DISTINCT ?p) AS ?antall) WHERE {
  ?p udir:utdanningsklassifisering/skos:broadMatch ?n .
  ?n skos:inScheme udir:Isced2011 ; skos:notation ?isced ; skos:prefLabel ?nivaa .
} GROUP BY ?isced ?nivaa ORDER BY ?isced
```

**NUS codes missing ISCED.** Seven codes are not in SSB's correspondence tables:

```sparql
SELECT ?kode ?navn WHERE {
  ?n skos:inScheme udir:Nus ; skos:notation ?kode ; skos:prefLabel ?navn .
  FILTER(STRLEN(?kode) = 6)
  FILTER NOT EXISTS { ?n skos:broadMatch ?x }
} ORDER BY ?kode
```

Because field and level are both `skos:broadMatch`, you must tell them apart when you want only one of them. Use
`skos:inScheme udir:Isced2011` for the level, and the address for the field:

```sparql
SELECT ?kode ?tittel ?nus ?fagfelt ?nivaa WHERE {
  ?p u:kode ?kode ; u:tittel ?tittel ; udir:utdanningsklassifisering ?n .
  FILTER(LANG(?tittel) = "default" && STRSTARTS(?tittel, "Bilfaget"))
  ?n skos:notation ?nus .
  OPTIONAL { ?n skos:broadMatch ?f . FILTER(STRSTARTS(STR(?f), STR(iscedf:))) ?f skos:prefLabel ?fagfelt }
  OPTIONAL { ?n skos:broadMatch ?l . ?l skos:inScheme udir:Isced2011 ; skos:notation ?nivaa }
} ORDER BY ?kode
```

## From education to knowledge

ESCO organises its knowledge skills under the same ISCED-F fields. This gives a way from
the education to the knowledge in the field, without going via the occupation:

```mermaid
flowchart LR
  po["Programme area"] --> nus["NUS code"] -- "skos:broadMatch" --> f["ISCED-F field"]
  k["ESCO knowledge"] -- "skos:broader" --> f
```

```sparql
SELECT DISTINCT ?fagfelt ?kunnskap WHERE {
  d:TPBMK3---- udir:utdanningsklassifisering/skos:broadMatch ?f .
  FILTER(STRSTARTS(STR(?f), STR(iscedf:)))
  ?f skos:prefLabel ?fagfelt .
  ?k a esco:Skill ; skos:broader ?f ; skos:prefLabel ?kunnskap .
} ORDER BY ?kunnskap LIMIT 50
```

This is a coarser link than the occupation route. The field «motor vehicles, ships and aircraft» covers knowledge about
cars, ships and aircraft alike. Use it as an extension, for example for programme areas without an occupation link.

## Occupation and education together

A Vg3 programme area usually has both links:

```sparql
SELECT ?kode ?nus ?utdanning ?styrk ?yrke WHERE {
  ?p u:kode ?kode ; u:status st:publisert ;
     udir:utdanningsklassifisering ?n ; udir:yrkesklassifisering ?k .
  ?n skos:notation ?nus ; skos:prefLabel ?utdanning .
  ?k skos:notation ?styrk ; skos:prefLabel ?yrke .
} ORDER BY ?nus LIMIT 50
```

This gives a link between SSB's two classifications via Grep: which occupations (STYRK-08) the various
vocational educations (NUS) lead to.

## Maintenance

`nus.ttl` is made by `scripts/lag-nus-ttl.py` from `nus.csv` and SSB's KLASS, with the NUS version that applies when
the script is run. Every night it is checked whether SSB has removed a code that is in use, and whether Grep has got
programme areas that are not in `nus.csv`. Both are reported as deviations.
