# The ontology: inference (R1–R5)

An ontology says, for example, that all LK20 curricula are curricula. For `?s a udir:Laereplan` to give hits,
someone has to draw the conclusion. Usually a reasoner does that while the query runs. The sandbox does it in
advance: every night five rules calculate the conclusions and store them as ordinary triples in `urn:graph:utledet`.

This page explains what each rule does, and what is deliberately not inferred. You do not need to know the rules to
use the result. See [Using the ontology in queries](sporringer.en.md) for that.

## Overview

```mermaid
flowchart LR
  grep["urn:graph:grep<br/>the Grep data"] --> regler{{"R1–R5"}}
  norm["urn:graph:normalisert<br/>validity and periods"] --> regler
  onto["urn:graph:ontologi<br/>classes, properties, markers"] --> regler
  regler --> utl["urn:graph:utledet<br/>about 270,000 triples"]
```

| Rule | Reads in the ontology | Gives | Triples |
|---|---|---|---|
| [R1](#r1-types-via-subclasses) | `rdfs:subClassOf` | The types with a capital initial and the superordinate concepts | 85,700 |
| [R2](#r2-properties-via-subproperties) | `rdfs:subPropertyOf` | Dublin Core, schema.org and `skos:broader` | 144,400 |
| [R3](#r3-revision) | `udir:gjelderRevisjon` | `udir:revisjon` on each resource | 39,900 |
| [R4](#r4-skos-concepts) | `udir:begrepssystem` | SKOS concepts from the code lists | 600 |
| [R5](#r5-languages) | (none, uses the language code) | `skos:exactMatch` to the EU language table | 10 |

The rules are SPARQL Update files in
[sparql/utledning/](https://github.com/aremjolsnes/grep-jena-fuseki/tree/main/sparql/utledning) and are run in
alphabetical order. The graph is emptied first, so what is inferred is always calculated from the night's data and
ontology.

What is in the graph now, per property:

```sparql
SELECT ?egenskap (COUNT(*) AS ?antall) WHERE {
  GRAPH <urn:graph:utledet> { ?s ?egenskap ?o }
} GROUP BY ?egenskap ORDER BY DESC(?antall)
```

## R1: Types via subclasses

> If a resource has the type C, and C is a subclass of D, the resource also gets the type D.

The rule follows `rdfs:subClassOf` through all steps. It gives two things:

- **The classes with a capital initial.** The type link says that `u:kompetansemaal_lk20` is a subclass of
  `u:Kompetansemaal_lk20`. Each LK20 competence aim therefore also gets the type with a capital initial.
- **The superordinate concepts.** `u:Kompetansemaal_lk20` is a subclass of `udir:Kompetansemaal`, so the aim gets that type
  too.

```mermaid
flowchart LR
  km["d:KM8644"] -- "a (in the data)" --> t1["u:kompetansemaal_lk20"]
  t1 -- "subClassOf" --> t2["u:Kompetansemaal_lk20"]
  t2 -- "subClassOf" --> t3["udir:Kompetansemaal"]
  km -. "a (R1)" .-> t2
  km -. "a (R1)" .-> t3
```

The core of the rule:

```sparql
# ikke test
INSERT { GRAPH <urn:graph:utledet> { ?s a ?d } }
WHERE {
  GRAPH <urn:graph:grep>     { ?s a ?c }
  GRAPH <urn:graph:ontologi> { ?c rdfs:subClassOf+ ?d }
}
```

The rule reads types from both the Grep data and the normalised data, and does not write types that are already
there. A new `rdfs:subClassOf` in the ontology gives new types the next night, without the rule changing.

## R2: Properties via subproperties

> If a resource has the property P with a value, and P is a subproperty of Q, the resource also gets Q with the same value.

The ontology has eight subproperties, all to known vocabularies:

| Property | Is a | Triples |
|---|---|---|
| `udir:gyldigFra` | `schema:validFrom` | 44,608 |
| `udir:gyldigTil` | `schema:validThrough` | 44,608 |
| `u:tilhoerer-laereplan` | `dcterms:isPartOf` | 44,171 |
| `u:erstatter` | `dcterms:replaces` | 4,411 |
| `u:erstattes-av` | `dcterms:isReplacedBy` | 4,411 |
| `u:fastsatt-spraak` | `dcterms:language` | 1,112 |
| `u:fastsatt-dato` | `dcterms:dateAccepted` | 1,034 |
| `u:fagkategori` | `skos:broader` | 51 |

Three choices are worth knowing:

- **`u:fastsatt-dato` is `dcterms:dateAccepted`**, the date the curriculum was adopted, and not `dcterms:issued`.
- **`u:tilgjengelige-spraak` is not linked.** It covers all the languages the curriculum is available in, including the
  one it was adopted in, and is something other than `dcterms:language`.
- **Only validity is linked to schema.org.** Teaching and examination have their own periods. If they also became
  `schema:validFrom`, schema.org could not distinguish between the three.

Title, code, description and last changed have no Dublin Core version yet. That would give about 250,000
triples, and waits until someone needs them.

## R3: Revision

> If a resource is of a class marked with a revision, the resource gets `udir:revisjon` to that revision.

The marker is `udir:gjelderRevisjon` and is on the class in `udir.ttl`:

```turtle
u:Kompetansemaal_lk20 udir:gjelderRevisjon udir:LK20 .
```

The rule then gives each LK20 competence aim `udir:revisjon udir:LK20`. Five classes are marked with LK06 and eight with
LK20. See [Reform and revision](klasser-og-egenskaper.en.md#reform-and-revision). Classes that apply to both
revisions are not marked, and their resources get no revision.

Number of resources per revision:

```sparql
SELECT ?revisjon (COUNT(?s) AS ?antall) WHERE {
  ?s udir:revisjon ?r .
  ?r skos:notation ?revisjon .
} GROUP BY ?revisjon
```

## R4: SKOS concepts

> If a resource is of a class marked with a concept scheme, the resource becomes a SKOS concept in that scheme.

The marker is `udir:begrepssystem`:

```turtle
u:Fagtype udir:begrepssystem udir:Fagtyper .
```

The rule has five steps:

| Step | Gives | From |
|---|---|---|
| 1 | `a skos:Concept` and `skos:inScheme` | the class and the marker |
| 2 | `skos:prefLabel` | `u:tittel`, with the language code converted (`nob` → `nb`, `nno` → `nn`, `eng` → `en`, `sme` → `se`) |
| 3 | `skos:notation` | `u:kode` |
| 4 | `skos:narrower` | the opposite direction of `skos:broader` from R2 |
| 5 | `skos:topConceptOf` and `skos:hasTopConcept` | concepts without a broader concept in the same scheme |

The rule must run after R2, because the hierarchy between subject category and subject area comes from there. New values in Grep
become concepts automatically. The result is described under [Concept schemes (SKOS)](begrepssystemer.en.md).

## R5: Languages

> A language in Grep gets `skos:exactMatch` to the same language in the EU language table.

Grep and the EU use the same ISO 639 codes, Grep in lower case and the EU in upper case. The rule makes the address from
the code: `d:nob` gives `<http://publications.europa.eu/resource/authority/language/NOB>`. All ten languages in
Grep exist in the EU table.

## What is not inferred

The rules are few on purpose. This has been left out:

| Not inferred | Note |
|---|---|
| Types from domain and range | A resource does not get a type because it has a certain property. Domain and range are adjusted to the data and used for checks. |
| Transitive `erstatter` (replaces) | Only the direct links are stored. If A replaces B, and B replaces C, it does not say that A replaces C. If you want the whole chain, write `u:erstatter+` in the query. |
| `owl:sameAs` | Not used. Links out of Grep are SKOS relations such as `skos:exactMatch`, and they do not merge the resources. |
| `owl:disjointWith`, `owl:IrreflexiveProperty` and `owl:inverseOf` | They are documentation. Grep already has both directions for the inverse properties, so there is nothing to infer. You can [ask for violations](sporringer.en.md#checking-the-data-against-the-ontology). |

The sandbox is therefore not an OWL reasoner, and you cannot count on conclusions that are not in the table
at the top.

## How to see whether something is inferred

What is inferred is in its own graph, so it is easy to tell apart from the data. Everything inferred about one resource:

```sparql
SELECT ?egenskap ?verdi WHERE {
  GRAPH <urn:graph:utledet> { d:NOR01-08 ?egenskap ?verdi }
}
```

If you want answers without inference, wrap the query in `GRAPH <urn:graph:grep> { … }`. This applies in particular to
queries that count or list *all* types or properties, where what is inferred would otherwise be included in the numbers.

## Quality assurance

After the rules, the load runs a smoke test. It fails if inferred types, superordinate concepts,
revision for LK06 and LK20, concepts in the five concept schemes, the link to the EU language table or the five Dublin
Core properties are missing, or if a resource has got both revisions. See
[Operations and setup](../../README.en.md#nightly-loading).
