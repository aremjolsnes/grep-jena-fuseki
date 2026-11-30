# The ontology: classes and properties

The ontology has 50 classes and 172 properties. This page gives the overview and explains how to read them.
The numbers are from November 2026. The queries give the numbers as they are today.

See [What the ontology is](oversikt.en.md) for the background, and
[Using the ontology in queries](sporringer.en.md) for recipes.

## The classes

44 classes come from the Grep ontology (`u:`), and six from the `udir:` layer. All the Grep classes have resources in
the data.

**All the classes, with names and number of resources:**

```sparql
SELECT ?klasse ?navn (COUNT(DISTINCT ?s) AS ?antall) WHERE {
  GRAPH <urn:graph:ontologi> {
    ?klasse a owl:Class ; rdfs:label ?navn .
    FILTER(isIRI(?klasse) && LANG(?navn) = "nb")
  }
  OPTIONAL { ?s a ?klasse }
} GROUP BY ?klasse ?navn ORDER BY DESC(?antall)
```

`isIRI` removes the anonymous classes inside domains and ranges (see «Domain and range» below). Change `"nb"` to
`"en"` to get the English names.

### The curriculum and its content

| Class | What | Number |
|---|---|---|
| `u:Laereplan` | Curriculum in LK06 | 594 |
| `u:Laereplan_lk20` | Curriculum in LK20 | 518 |
| `u:Kompetansemaalsett` | Competence aim set in LK06: the aims for a year level or a programme subject | 1,320 |
| `u:Kompetansemaalsett_lk20` | Competence aim set in LK20 | 1,203 |
| `u:Kompetansemaal` | Competence aim in LK06 | 17,021 |
| `u:Kompetansemaal_lk20` | Competence aim in LK20 | 15,264 |
| `u:Hovedomraade` | Main subject area: the division of the content of an LK06 curriculum | 1,485 |
| `u:Programfag` | Programme subject: the division in LK06 curricula that have programme subjects instead of main subject areas | 454 |
| `u:Kjerneelement_lk20` | Core element: the most important content of the subject (LK20) | 1,901 |
| `u:Tverrfaglig_tema_lk20` | The three interdisciplinary topics (LK20) | 3 |
| `u:Grunnleggende_ferdighet_lk20` | The five basic skills (LK20) | 5 |
| `u:Verb_lk20` | Verbs in the competence aims, with Udir's explanation (LK20) | 94 |
| `u:Ordforklaring_lk20` | Glossary entity: explanation of a word in a curriculum (LK20) | 29 |
| `u:Laereplanstruktur` | Whether the curriculum is ordinary or module-structured | 2 |

### Subjects and subject codes

| Class | What | Number |
|---|---|---|
| `u:Fagkode` | Subject code: identifier of a subject or part of a subject, what appears on diplomas and certificates of competence | 6,626 |
| `u:Opplaeringsfag` | Teaching subject: the subject in which teaching is given, the link between subject code and curriculum | 2,323 |
| `u:Fagtype` | Common core subjects, optional subjects, common programme subjects … | 10 |
| `u:Fagkategori` | Subject category, for example aesthetic subjects | 8 |
| `u:Fagomraade` | Subject area under a subject category, for example dance | 51 |
| `u:Merkelapp` | Tag on subject codes, curricula, teaching subjects and programme areas | 21 |
| `u:Tidligere_navn` | Previous name of an education programme, a programme area or a note, with the period the name applied | 15 |

### The structure of the educational offer

| Class | What | Number |
|---|---|---|
| `u:Utdanningsprogram` | Education programme in upper secondary education | 18 |
| `u:Utdanningsprogramtype` | General studies or vocational | 2 |
| `u:Programomraade` | Programme area: a fixed package of subjects with a given number of hours per year, taken under an education programme, for example Vg3 motor vehicle subject, light vehicles | 498 |
| `u:Programomraadetype` | School, company or special route | 3 |
| `u:Loepstype` | The type of training route a programme area can have (today only cross-area specialization) | 1 |
| `u:Sluttkompetanse` | Higher education entrance qualification, vocational qualification, trade certificate or journeyman's certificate | 4 |
| `u:Opplaeringssted` | School or company | 2 |
| `u:Opplaeringsnivaa` | Primary and lower secondary school, upper secondary education, preparatory education for adults | 3 |
| `u:Aarstrinn` | Year level: level that indicates progression in the 13-year course of education | 18 |
| `u:Semester` | Semester, for example autumn 2021 | 49 |

### Assessment and documentation

| Class | What | Number |
|---|---|---|
| `u:Eksamensordning` | The examination arrangement for pupils and external candidates | 29 |
| `u:Eksamensform` | Written, oral, practical, trade certificate examination, journeyman's examination … | 8 |
| `u:Oppgave` | Whether the examination is set centrally or locally | 2 |
| `u:Sensur` | Whether the marking is central or local | 2 |
| `u:Trekkordning` | Draw system: compulsory examination, examination subject drawn by lot, special examination only or no examination | 4 |
| `u:Vurderingsuttrykk` | Numerical grade, pass/fail, participated … | 8 |
| `u:Karakter` | Valid grade expressions in documentation, for example «FEM» (five) and «BESTÅTT» (passed) | 20 |
| `u:Merknad` | Subject remarks and diploma remarks | 108 |
| `u:Merknadstype` | Subject remark or diploma remark | 2 |
| `u:Dokumenttype` | Diploma or certificate of competence | 2 |

### Shared

| Class | What | Number |
|---|---|---|
| `u:Spraak` | The languages the Grep content is available in | 10 |
| `u:Spraaknivaa` | Level I, II and III in foreign languages | 3 |
| `u:Status` | Published, expired, in progress, for revision and invalid | 5 |

The status values in the data point to REST API addresses and not to the resources of the type `u:Status`. See «Peculiarities
of the data» in the [user guide](../bruk.en.md#peculiarities-of-the-data).

### The classes in the udir: layer

| Class | What | Number |
|---|---|---|
| `udir:Laereplan` | Curriculum regardless of revision | 1,112 |
| `udir:Kompetansemaal` | Competence aim regardless of revision | 32,285 |
| `udir:Kompetansemaalsett` | Competence aim set regardless of revision | 2,523 |
| `udir:Reform` | An education reform | 1 |
| `udir:Revisjon` | A revision of a reform, with its own curriculum framework | 2 |
| `udir:Gyldighet` | The validity period of one link between two resources | 36,258 |

## How the main classes are connected

The diagram shows the most important relations in LK20. The arrows are properties in `u:`.

```mermaid
flowchart LR
  fk["Subject code"] -- "opplaeringsfag" --> of["Teaching subject"]
  of -- "laereplan-referanse" --> lp["Curriculum"]
  of -- "tilhoerende-kompetansemaalsett" --> kms["Competence aim set"]
  of -- "programomraader-referanse" --> po["Programme area"]
  po -- "utdanningsprogram-referanse" --> up["Education programme"]
  lp -- "kompetansemaalsett" --> kms
  lp -- "kjerneelementer" --> ke["Core element"]
  kms -- "kompetansemaal" --> km["Competence aim"]
  km -- "tilknyttede-kjerneelementer" --> ke
  km -- "tilknyttede-verb" --> verb["Verb"]
  km -- "tilhoerer-laereplan" --> lp
```

The subject code is the entry point for most people who come from a school administration system. From there the way
goes via the teaching subject to the curriculum and the competence aim set, and on to the aims. Many of the relations
exist in both directions, for example `u:kompetansemaal` from the set to the aim and `u:tilhoerer-kompetansemaalsett`
back.

The links from subject code to teaching subject and from teaching subject to curriculum and competence aim set have
validity periods. If you want what applied on a given date, go via `udir:gyldighet`. See
«Curriculum excerpt for AI» in the [user guide](../bruk.en.md#curriculum-excerpt-for-ai).

## Superordinate concepts

Curriculum, competence aim and competence aim set exist in one version for LK06 and one for LK20. It is the same
concept in different versions, and the `udir:` layer therefore has a superordinate concept for each:

```mermaid
flowchart BT
  a["u:Laereplan<br/>(LK06)"] --> o["udir:Laereplan"]
  b["u:Laereplan_lk20"] --> o
  c["u:Kompetansemaal<br/>(LK06)"] --> p["udir:Kompetansemaal"]
  d["u:Kompetansemaal_lk20"] --> p
  e["u:Kompetansemaalsett<br/>(LK06)"] --> q["udir:Kompetansemaalsett"]
  f["u:Kompetansemaalsett_lk20"] --> q
```

The arrows are `rdfs:subClassOf`. Each curriculum therefore has three types in the sandbox: the type from the data
(`u:laereplan_lk20`), the class (`u:Laereplan_lk20`) and the superordinate concept (`udir:Laereplan`).

**Main subject area and core element have no superordinate concept.** They have a similar place in the curriculum, but
are different concepts, and a link between them would be an editorial task. The ontology says this explicitly:
`u:Hovedomraade owl:disjointWith u:Kjerneelement_lk20`, and the two point to each other with `rdfs:seeAlso`.

## Reform and revision

```mermaid
flowchart LR
  lk06["udir:LK06<br/>order 1"] -- "udir:reform" --> kl06["udir:KL06<br/>the Knowledge Promotion"]
  lk20["udir:LK20<br/>the curriculum renewal<br/>order 2"] -- "udir:reform" --> kl06
```

The Knowledge Promotion (Kunnskapsløftet) is the reform. LK06 and LK20 are its revisions. The Sámi curriculum
frameworks are variants within each revision and not separate revisions.

Each class that belongs to one revision is marked with `udir:gjelderRevisjon`:

| Revision | Classes |
|---|---|
| `udir:LK06` | `u:Laereplan`, `u:Kompetansemaal`, `u:Kompetansemaalsett`, `u:Hovedomraade`, `u:Programfag` |
| `udir:LK20` | `u:Laereplan_lk20`, `u:Kompetansemaal_lk20`, `u:Kompetansemaalsett_lk20`, `u:Kjerneelement_lk20`, `u:Tverrfaglig_tema_lk20`, `u:Grunnleggende_ferdighet_lk20`, `u:Ordforklaring_lk20`, `u:Verb_lk20` |

Each resource of these classes gets `udir:revisjon` (rule R3). Subject codes, teaching subjects, programme areas and
other resources that apply to both revisions have no revision.

## The properties

| Kind | Number | The value is |
|---|---|---|
| Object property (`owl:ObjectProperty`) | 89 | another resource |
| Datatype property (`owl:DatatypeProperty`) | 83 | text, a number, a date or yes/no |

**All the properties, with names, explanations and how much they are used:**

```sparql
SELECT ?egenskap ?navn ?forklaring (COUNT(?s) AS ?brukt) WHERE {
  GRAPH <urn:graph:ontologi> {
    ?egenskap a ?slag ; rdfs:label ?navn .
    VALUES ?slag { owl:ObjectProperty owl:DatatypeProperty }
    FILTER(LANG(?navn) = "nb")
    OPTIONAL { ?egenskap rdfs:comment ?forklaring FILTER(LANG(?forklaring) = "nb") }
  }
  OPTIONAL { ?s ?egenskap ?o }
} GROUP BY ?egenskap ?navn ?forklaring ORDER BY DESC(?brukt)
```

### General properties

These are used on almost all types and have no domain:

| Property | Content |
|---|---|
| `u:kode` | The code, for example `NOR01-08` or `KM8644` |
| `u:tittel` | The title in several languages. For a competence aim, the title is the text of the aim itself. |
| `u:kortform` | Short title of at most 30 characters |
| `u:beskrivelse` | Description, often as HTML: the text in a core element or main subject area, the explanation of a verb |
| `u:status` | Published or expired |
| `u:sist-endret` | When the record was last changed in Grep |
| `u:gyldig-fra`, `u:gyldig-til` | Editorial validity dates |
| `u:rekkefoelge` | The place in an order |
| `u:id`, `u:uri`, `u:url-data`, `u:grep-type` | Identifiers: Grep's internal id, the PSI address, the address in the REST API and the type |

The `udir:` properties for validity, periods and titles (`udir:gyldighet`, `udir:gyldigFra`, `udir:eksamenFra`,
`udir:bokmaalTittel` …) have no domain either, because they are used on many types.

### Domain and range

The other properties have a **domain** (`rdfs:domain`): what kind of resource the property is used on. 166 of 172 have
a **range** (`rdfs:range`): what kind of value it has.

```turtle
u:benyttes-sammen-med rdfs:domain u:Fagkode ;   # står på en fagkode
                      rdfs:range  u:Fagkode .   # og peker på en annen fagkode
```

When several classes are possible, they are given in a **union**, an anonymous class that means «one of these»:

```turtle
u:bygger-paa rdfs:range [ a owl:Class ;
    owl:unionOf ( u:Kompetansemaal_lk20 u:Kompetansemaalsett_lk20 ) ] .
```

The union is an RDF list, and you go through it with the path `owl:unionOf/rdf:rest*/rdf:first`. If you add a
question mark, the same pattern covers both a single class and a union:

```sparql
SELECT ?egenskap ?navn WHERE {
  GRAPH <urn:graph:ontologi> {
    ?egenskap rdfs:domain ?d ; rdfs:label ?navn .
    ?d (owl:unionOf/rdf:rest*/rdf:first)? u:Kompetansemaal_lk20 .
    FILTER(LANG(?navn) = "nb")
  }
} ORDER BY ?egenskap
```

These are the properties an LK20 competence aim can have, in addition to the general ones.

Three things to know when you read domain and range:

- **They follow the data.** The domain and range say which classes the property is actually used on and points to. See
  [How it is built](oversikt.en.md#how-it-is-built).
- **The unions do not belong together in pairs.** `u:erstatter` (replaces) has both the domain and the range «subject code, teaching subject,
  curriculum, programme area or education programme». That does not mean a subject code can replace a programme area.
  In the data, a subject code replaces a subject code, and a teaching subject a teaching subject. The only crossover is
  LK20 curricula that can replace LK06 curricula.
- **Nothing is inferred from them.** That `u:benyttes-sammen-med` (used together with) has the domain `u:Fagkode` does not make a resource with
  that property a subject code in the sandbox. The types come from the data and from the subclasses. Domain and
  range are documentation and something you can check the data against.

### Properties with extra markers

- **Irreflexive** (`owl:IrreflexiveProperty`, 9 properties): a resource cannot have the relation to itself.
  This applies to `u:erstatter`, `u:erstattes-av`, `u:bygger-paa`, `u:bygger-paa-fag`, `u:bygger-paa-programomraade`,
  `u:benyttes-sammen-med`, `u:gjenbruk-av`, `u:loepstype-kryssloep` and
  `u:fortsetter-opplaering-i-samme-kompetansemaalsett-som`.
- **Functional** (`owl:FunctionalProperty`, 6 properties in `udir:`): at most one value. This applies to
  `udir:reform`, `udir:rekkefoelge`, `udir:relasjon`, `udir:objekt`, `udir:startdato` and `udir:sluttdato`.
- **Subproperties** (`rdfs:subPropertyOf`, 8 properties): the property is a specialisation of a property in a
  known vocabulary. See [R2 under Inference](utledning.en.md#r2-properties-via-subproperties).
- **Inverse properties** (`owl:inverseOf`, 4 pairs): the same link seen from each end. Grep has both
  directions in the data, so you can choose the one that suits the query. The marker is on both properties in the pair.

  | Property | Inverse property |
  |---|---|
  | `u:erstatter` | `u:erstattes-av` |
  | `u:kompetansemaal` (from set to aim) | `u:tilhoerer-kompetansemaalsett` |
  | `u:fagkode-referanser` (from teaching subject to subject code) | `u:opplaeringsfag` (from subject code to teaching subject) |
  | `u:etter-fag` (from competence aim set to teaching subject) | `u:tilhoerende-kompetansemaalsett` |

  Other pairs are similar, but not inverse. `u:kjerneelementer`, `u:kompetansemaalsett` and `u:ordforklaringer`
  point from the curriculum, and everything they point to has `u:tilhoerer-laereplan` back. But `u:tilhoerer-laereplan` is
  also used on competence aims, which the curriculum does not point to directly. In the same way, `u:merkelapper` is the inverse of
  `u:tilknyttede-fag`, `u:tilknyttede-laereplaner` and `u:tilknyttede-programomraader` together, but not of each
  one.

None of the markers are enforced. Queries that find violations of irreflexivity and of inverse properties are
under [Using the ontology in queries](sporringer.en.md#checking-the-data-against-the-ontology).

### Names that are both a type and a property

Many lower-case names are both. The position in the triple then decides what is meant:

```sparql
SELECT ?sett ?maal WHERE {
  ?sett a u:kompetansemaalsett_lk20 ;      # type: står etter «a»
        u:tilhoerer-laereplan d:NOR01-08 ;
        u:kompetansemaal ?maal .           # egenskap: står mellom to ressurser
} LIMIT 10
```

That is the reason why the classes in the ontology have a capital initial. See
[The type link](oversikt.en.md#the-type-link-capital-and-lower-case-initial).

## Names and languages

All classes and properties have a name (`rdfs:label`) and an explanation (`rdfs:comment`).

| Layer | Languages |
|---|---|
| The Grep ontology (`u:`) | Bokmål (`nb`) and English (`en`) |
| The `udir:` layer | Bokmål (`nb`), Nynorsk (`nn`) and English (`en`) |

The names of the classes and properties in the Grep ontology are written based on the data and Udir's own language in Grep.
If you find a typo or a mistranslation, it is corrected directly in `ontologi/grep.ttl`.
