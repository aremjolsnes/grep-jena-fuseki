# The ontology: what it is

The Grep data says *what exists*: this curriculum, this competence aim, this subject code. The ontology says
*what kind of things they are*, and how they are connected: what a curriculum is, which properties it can have,
and what the properties point to. The data and the ontology are in the same endpoint, and both can be queried with SPARQL.

This page explains what the ontology consists of and where it comes from. The other pages go into depth:

| Page | Content |
|---|---|
| **What it is** (this page) | The two parts of the ontology, the names, where it comes from and how it is built |
| [Classes and properties](klasser-og-egenskaper.en.md) | The 50 classes and 172 properties, and how to read domain and range |
| [Using the ontology in queries](sporringer.en.md) | Recipes: look up, get readable names, query across revisions, check the data |
| [Inference (R1–R5)](utledning.en.md) | The rules that every night turn the ontology into triples you can query |
| [Concept schemes (SKOS)](begrepssystemer.en.md) | Subject types, teaching levels, subject categories, languages and language levels as SKOS concepts |

The links out of Grep, to STYRK-08, ESCO, NUS and ISCED, are described under
[Linked knowledge graphs](../koblinger/oversikt.en.md).

## Two parts

The ontology is in the graph `urn:graph:ontologi` and is made up of two files:

```mermaid
flowchart TB
  data["The types in the data<br/>u:kompetansemaal_lk20, u:fagkode …<br/>(lower case)"]
  grep["The Grep ontology<br/>grep.ttl<br/>44 classes, 154 properties"]
  udir["The udir: layer<br/>udir.ttl<br/>6 classes, 18 properties<br/>superordinate concepts, revision, SKOS,<br/>Dublin Core, validity"]
  data -- "is the same as" --> grep
  grep -- "subclass of" --> udir
```

| Part | File | Namespace | Content |
|---|---|---|---|
| The Grep ontology | `ontologi/grep.ttl` | `u:` | The classes and properties in Grep as they are used in the data, and the link between the class and the type in the data |
| The `udir:` layer | `ontologi/udir.ttl` | `udir:` | The sandbox's proposal for concepts that do not belong to one revision |

In total there are 2,147 triples: 50 classes, 89 object properties, 83 datatype properties and 5 concept schemes.

The namespaces are `u:` = `http://psi.udir.no/ontologi/kl06/` and `udir:` = `http://psi.udir.no/ontologi/`.
The Grep resources themselves are in `d:` = `http://psi.udir.no/kl06/`.

## The Grep ontology

The Grep ontology describes the types and properties in Grep as OWL. Each class and property has a name
(`rdfs:label`) and an explanation (`rdfs:comment`) in Bokmål and English, and the properties have domain and range.

An example, as it is written in the file:

```turtle
u:benyttes-paa-aarstrinn a owl:ObjectProperty ;
    rdfs:label "taught in year levels"@en, "benyttes på årstrinn"@nb ;
    rdfs:comment "Egenskap for kompetansemålsett for å angi hvilke(t) årstrinn det benyttes på"@nb ;
    rdfs:domain [ a owl:Class ;
            owl:unionOf ( u:Kompetansemaalsett u:Kompetansemaalsett_lk20 ) ] ;
    rdfs:range u:Aarstrinn .
```

It reads like this: `u:benyttes-paa-aarstrinn` is a relation from a competence aim set (LK06 or LK20) to a
year level.

### How it is built

The ontology describes the Grep data as it is. The starting point was an experimental draft from the Grep team at
Udir, «OWL for Grep (utkast)» (draft) from May 2024. `ontologi/grep.ttl` is the ontology as it applies today, and it
is maintained by hand. It is the sandbox's **proposal**, made step by step in dialogue with the subject specialist
responsible for Grep, and not something Udir has adopted. The principles:

- **The ontology and the data have the same properties.** Each `u:` property in the data is in the ontology, and each
  property in the ontology is used in the data. The addresses are the same, for example `u:laereplanstruktur`. The only
  exception is the generated `u:gyldighet-…` properties, which the sandbox turns into `udir:Gyldighet` (see «Peculiarities
  of the data» in the [user guide](../bruk.en.md#peculiarities-of-the-data)).
- **Several possible classes are given as a union.** If a property has two `rdfs:domain`, it means in RDFS and OWL that
  the resource is *both*. The ontology therefore uses `owl:unionOf` («one of these») when a property can be used on
  several classes.
- **General properties have no domain.** `u:tittel`, `u:kode`, `u:beskrivelse`, `u:status` and a few others
  are used on more than ten types. A domain then says nothing.
- **The property type and the range follow the data.** `u:uri` is an object property because the values are resources.
  `u:bygger-paa` has the range «competence aim or competence aim set» because it points to both.
- **The data types are the correct ones, not those in the dump.** Dates are `xsd:dateTime`, hours are `xsd:integer` and
  teaching time is `xsd:decimal`. In the dump they are text, and the sandbox converts them every night according to the
  range in the ontology (see «Normalised data» in the [user guide](../bruk.en.md#normalised-data)).
- **The names and explanations must be correct.** Typos and mistranslations are corrected in the file when they are
  discovered.

A change in the data, for example a new property or a new type in Grep, means that the ontology must be updated. The
nightly load checks this and reports it in the issue «Avvik i Grep-dataene» (deviations in the Grep data) in the
repository. It reports properties missing in the ontology, types not linked to a class, and links without a
counterpart for properties marked as inverse. The queries are under
[Using the ontology in queries](sporringer.en.md#checking-the-data-against-the-ontology).

## The type link: capital and lower-case initial

The classes in the ontology have a **capital** initial (`u:Kompetansemaal_lk20`). The types in the data are in
**lower case** (`u:kompetansemaal_lk20`). These are two different addresses.

The reason is that many of the lower-case names are also properties. `u:kompetansemaalsett` is both the type
of a competence aim set and the property that points from a curriculum to the sets. In OWL the same address cannot be
both a class and a property without tools stumbling, and the ontology therefore has separate addresses for the classes.

`grep.ttl` links the 44 pairs, right after each class:

```turtle
u:Kompetansemaal_lk20 owl:equivalentClass u:kompetansemaal_lk20 ;
    rdfs:subClassOf u:kompetansemaal_lk20 .
u:kompetansemaal_lk20 rdfs:subClassOf u:Kompetansemaal_lk20 .
```

`owl:equivalentClass` says that the two are the same class. `rdfs:subClassOf` both ways says the same in a way
that simple RDFS tools also understand. The link only applies to the use as a type. The use as a property is unaffected.

In practice you can use whichever you like in the sandbox:

```sparql
SELECT ?type (COUNT(?s) AS ?antall) WHERE {
  VALUES ?type { u:kompetansemaal_lk20 u:Kompetansemaal_lk20 }
  ?s a ?type
} GROUP BY ?type
```

Both give 15,264. At Udir, only the lower-case one gives hits.

## The udir: layer

The Grep ontology describes Grep as it is, revision by revision. The `udir:` layer adds concepts that cut
across. It is the sandbox's **proposal**, made step by step in dialogue with the subject specialist responsible for
Grep, and not something Udir has adopted.

| What | Example | Read more |
|---|---|---|
| Superordinate concepts across LK06 and LK20 | `udir:Laereplan`, `udir:Kompetansemaal`, `udir:Kompetansemaalsett` | [Classes and properties](klasser-og-egenskaper.en.md#superordinate-concepts) |
| Reform and revision | `udir:KL06`, `udir:LK06`, `udir:LK20`, `udir:revisjon` | [Classes and properties](klasser-og-egenskaper.en.md#reform-and-revision) |
| SKOS concept schemes | `udir:Fagtyper`, `udir:Fagkategorier`, `udir:Spraak` | [Concept schemes](begrepssystemer.en.md) |
| Known vocabularies | `u:erstatter` is a `dcterms:replaces` | [Inference](utledning.en.md#r2-properties-via-subproperties) |
| Validity and periods | `udir:Gyldighet`, `udir:gyldigFra`, `udir:eksamenTil` | [The user guide](../bruk.en.md#normalised-data) |
| Title per written form of Norwegian | `udir:bokmaalTittel`, `udir:nynorskTittel` | [The user guide](../bruk.en.md#normalised-data) |
| Links out of Grep | `udir:yrkesklassifisering`, `udir:utdanningsklassifisering` | [Linked knowledge graphs](../koblinger/oversikt.en.md) |

The rule is that `udir:` is only used where it adds something. Classes that already apply to both revisions, such as
`u:Fagkode` and `u:Opplaeringsfag`, get no `udir:` version.

## The ontology works without a reasoner

An ontology usually only gives new answers when a *reasoner* reads it and draws conclusions. The sandbox runs
no reasoner. Instead, the conclusions are calculated in advance every night, with five SPARQL rules, and stored as
ordinary triples in `urn:graph:utledet` (about 270,000 triples).

This means three things:

- **The queries are ordinary queries.** `?s a udir:Laereplan` looks up triples that exist, and is as fast
  as other lookups.
- **Only what the rules cover is inferred.** The rules follow `rdfs:subClassOf` and `rdfs:subPropertyOf`, and some
  markers of their own in the `udir:` layer. Domain, range, `owl:disjointWith`, `owl:IrreflexiveProperty` and `owl:inverseOf`
  are in the ontology as documentation, and nothing is inferred from them.
- **It only applies here.** Udir's endpoint does not have the ontology, and `?s a u:Kompetansemaal` gives no hits
  there.

The rules are explained under [Inference (R1–R5)](utledning.en.md).

## Where it is, and how it is changed

| | |
|---|---|
| **Graph** | `urn:graph:ontologi` |
| **Source** | [ontologi/](https://github.com/aremjolsnes/grep-jena-fuseki/tree/main/ontologi) in the repository |
| **Loaded** | At every load, and when a file under `ontologi/` changes in the repository |
| **Download** | The query below, or the files in the repository |

The whole ontology as Turtle:

```sparql
CONSTRUCT { ?s ?p ?o } WHERE { GRAPH <urn:graph:ontologi> { ?s ?p ?o } }
```

A change in the ontology is a change in a file in the repository. After the load, the inference rules are run again,
so a new `rdfs:subClassOf` gives new types in `urn:graph:utledet` without the rules having to change.
