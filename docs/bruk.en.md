# Grep data as a knowledge graph: SPARQL sandbox

This is an open SPARQL endpoint with the Grep data (curricula, competence aims, subjects, subject codes etc.) from
the Norwegian Directorate for Education and Training (Udir), with an ontology added. It is an **experimental
sandbox**, not an official Udir service.

> **For production use**, use Udir's official endpoint `https://sparql-data.udir.no/repositories/201906`
> or the REST API at `https://data.udir.no/kl06/v201906/`. The sandbox may change, be down or disappear 
> without notice.

```mermaid
flowchart LR
  udir["Udir: Grep<br/>(nightly dump)"] --> sk
  andre["SSB and the EU:<br/>STYRK-08, NUS,<br/>ESCO, ISCED"] --> sk
  sk[("The Grep sandbox<br/>data + ontology<br/>+ links")]
  sk --> wb["SPARQL workbench<br/>write and run queries"]
  sk --> lp["laereplan-prompt<br/>from subject code to AI prompt"]
  sk --> egne["Other clients<br/>curl, rdflib, YASGUI …"]
```

The data is in Norwegian, and so are the names of types, properties and variables in the queries. Titles are
available in several languages, including English for many resources (see «Examples»).

## This documentation

The documentation is kept in the repositories it belongs to, and the pages link to each other:

| Page | Content |
|---|---|
| **User guide** (this page) | How to query the sandbox: the data, the ontology, the normalised data, the links and examples |
| [The ontology](ontologi/oversikt.en.md) | **In depth:** what the ontology is, [classes and properties](ontologi/klasser-og-egenskaper.en.md), [how to use it in queries](ontologi/sporringer.en.md), [the inference rules](ontologi/utledning.en.md) and [the concept schemes](ontologi/begrepssystemer.en.md) |
| [Linked knowledge graphs](koblinger/oversikt.en.md) | **In depth:** [STYRK-08 and ISCO-08](koblinger/styrk.en.md), [ESCO](koblinger/esco.en.md), [competence aims and ESCO skills](koblinger/km-esco.en.md), [NUS and ISCED](koblinger/nus.en.md) and [Grep in CASE format](koblinger/case.en.md) |
| [Operations and setup](../README.en.md) | How the sandbox is set up: Fuseki on Fly.io, nightly loading, graphs, troubleshooting |
| [laereplan-prompt](https://github.com/aremjolsnes/laereplan-prompt) | **Application:** from subject code to AI prompt. Fetches the curriculum excerpt from the sandbox and combines it with assessment data. With a [demo script](https://github.com/aremjolsnes/laereplan-prompt/blob/main/docs/demomanus.md), an [exercise](https://github.com/aremjolsnes/laereplan-prompt/blob/main/docs/oeving.md) and a [cost estimate](https://github.com/aremjolsnes/laereplan-prompt/blob/main/docs/kostnad.md) |

All the pages, with a menu, can be read in the
[SPARQL workbench](https://sparql.mjolne.com/dokumentasjon?endepunkt=Sandkassen&lang=en).

## Getting started

| | |
|---|---|
| **SPARQL endpoint** | `https://grep-fuseki-v3.fly.dev/ds/query` |
| **Web interface** | [grep-fuseki-v3.fly.dev/#/dataset/ds/query](https://grep-fuseki-v3.fly.dev/#/dataset/ds/query) |
| **Access** | Open for reading. No login. |
| **Updates** | Every night from Udir's JSON-LD dump, at about 02:30 (03:30 summer time), Norwegian time. Only when there are changes. |

The first query after a period without use can take 5–10 seconds, because the service starts on demand.
The queries after that are fast.

From the command line:

```bash
curl -H "Accept: application/sparql-results+json" \
     --data-urlencode "query=SELECT * WHERE { ?s ?p ?o } LIMIT 5" \
     https://grep-fuseki-v3.fly.dev/ds/query
```

The endpoint follows the SPARQL 1.1 protocol, so all SPARQL clients work, for example rdflib, Apache Jena,
SPARQLWrapper and YASGUI. Use `Accept: text/csv` if you want CSV.

## Prefixes

```sparql
PREFIX u:    <http://psi.udir.no/ontologi/kl06/>   # egenskaper og typer i Grep
PREFIX d:    <http://psi.udir.no/kl06/>            # Grep-ressurser (læreplaner, kompetansemål, ...)
PREFIX udir: <http://psi.udir.no/ontologi/>        # begreper sandkassen foreslår for Udir, se «Normaliserte data»
PREFIX st:   <https://data.udir.no/kl06/v201906/status/status_>   # statusverdier, se «Egenheter»
PREFIX rdf:  <http://www.w3.org/1999/02/22-rdf-syntax-ns#>
PREFIX rdfs: <http://www.w3.org/2000/01/rdf-schema#>
PREFIX owl:  <http://www.w3.org/2002/07/owl#>
PREFIX xsd:  <http://www.w3.org/2001/XMLSchema#>
PREFIX text: <http://jena.apache.org/text#>        # fritekstsøk, se «Fritekstsøk»
PREFIX skos: <http://www.w3.org/2004/02/skos/core#>
PREFIX styrk: <http://psi.udir.no/ontologi/styrk08/>  # yrkesgrupper i STYRK-08 fra SSB, se «Koblinger»
PREFIX isco: <http://data.europa.eu/esco/isco/>     # ISCO-08-grupper i ESCO
PREFIX nus: <http://psi.udir.no/ontologi/nus/>      # utdanninger i NUS (SSB), se «Koblinger»
PREFIX iscedf: <http://data.europa.eu/esco/isced-f/>  # fagfelt i ISCED-F 2013 (ESCO)
PREFIX isced2011: <http://psi.udir.no/ontologi/isced2011/>  # nivå i ISCED 2011
PREFIX esco: <http://data.europa.eu/esco/model#>   # ESCO-modellen (yrker og ferdigheter)
PREFIX case: <https://purl.imsglobal.org/spec/case/v1p0/vocab#>   # CASE (1EdTech), see "Links"
PREFIX sssom: <https://w3id.org/sssom/>             # koblinger mellom vokabularer (SSSOM (uttales "sessom"))
PREFIX semapv: <https://w3id.org/semapv/vocab/>     # begrunnelser for koblinger (SSSOM)
PREFIX dcterms: <http://purl.org/dc/terms/>
PREFIX dcat: <http://www.w3.org/ns/dcat#>          # beskrivelse av datasettet, se «Hvor ferske er dataene?»
PREFIX void: <http://rdfs.org/ns/void#>
```

The examples below assume these prefixes.

## How the data is organised

The data is in six named graphs. **Queries without `GRAPH` see all of them together**, so most queries do not
need to care about the graphs.

| Graph | Content |
|---|---|
| `urn:graph:grep` | The Grep data from Udir (about 1.2 million triples). Dates and numbers have the correct data types, otherwise unchanged. |
| `urn:graph:ontologi` | The ontology: classes, properties and links to the types in the data |
| `urn:graph:normalisert` | Validity as separate resources, periods as dates and a title per written form of Norwegian (about 330,000 triples) |
| `urn:graph:utledet` | What is inferred from the ontology: types, revision, SKOS concepts and known vocabularies (about 270,000 triples) |
| `urn:graph:koblinger` | Links to other knowledge graphs: occupations in STYRK-08 (on to ESCO) and education in NUS (on to ISCED) (see «Links to other knowledge graphs») |
| `urn:graph:meta` | When the data was last updated |

This is how the graphs are built every night:

```mermaid
flowchart LR
  dump["Udir's dump"] --> grep["urn:graph:grep<br/>the Grep data"]
  grep -- "rules" --> norm["urn:graph:normalisert<br/>validity, periods, titles"]
  grep -- "rules" --> utl["urn:graph:utledet<br/>types from the ontology"]
  repo["Files in the repository"] --> onto["urn:graph:ontologi<br/>classes and properties"]
  onto --> utl
  repo --> kobl["urn:graph:koblinger<br/>STYRK, NUS, ESCO, ISCED"]
```

If you want *only* the Grep data, for example to compare with Udir's official endpoint, wrap the query in
`GRAPH <urn:graph:grep> { … }`. This applies in particular to queries that count or list *everything*
(all triples, all types, all properties). Without `GRAPH`, the ontology and the normalised and inferred data are
also included in the numbers. For example, each resource gets two types, `u:kompetansemaal` and `u:Kompetansemaal`.

**How fresh is the data?**

```sparql
SELECT ?endretHosUdir ?lastet ?endringsId WHERE {
  GRAPH <urn:graph:meta> {
    ?m <https://grep.udir.no/schema/lastet> ?lastet ;
       <https://grep.udir.no/schema/last-id> ?endringsId .
    OPTIONAL { ?m <https://grep.udir.no/schema/endret-hos-udir> ?endretHosUdir }
  }
}
```

- `endretHosUdir` (changed at Udir) is the time of the last change at Udir (`tidspunkt` in the
  [change log](https://data.udir.no/kl06/v201906/endringer)), in Norwegian time. It is missing if the
  change log was empty when the data was loaded.
- `lastet` (loaded) is when the sandbox was updated (UTC). The nightly job runs at about 02:30 Norwegian time, so
  `lastet` is normally a few hours after `endretHosUdir`, and sometimes more if a run failed.
- `endringsId` (change id) is the id of the newest change in the change log *when the sandbox was loaded*. Open
  the change log and compare with `endrings-id` in the top entry, which is the newest change
  *now*. If they are the same, the sandbox has all of Udir's changes. If `endringsId` starts with `sha256:`, the
  change log was empty when the data was loaded, and then you cannot compare in this way.

**Description of the dataset (DCAT and VoID).** The meta graph also describes the sandbox as a dataset according to
DCAT-AP-NO (as on data.norge.no) and VoID: title, description, publisher, licence (NLOD 2.0), source (Udir's Grep API),
SPARQL endpoint, vocabularies, when it was last updated (`dcterms:modified`) and the number of triples per graph:

```sparql
SELECT ?graf ?tripler WHERE {
  GRAPH <urn:graph:meta> {
    ?ds a dcat:Dataset ; void:subset ?del .
    ?del dcterms:title ?graf ; void:triples ?tripler .
  }
} ORDER BY DESC(?tripler)
```

You get the whole description with `DESCRIBE ?ds WHERE { GRAPH <urn:graph:meta> { ?ds a dcat:Dataset } }`. The sandbox
is a private experiment, so the publisher is Are Mjølsnes, not Udir. Udir is given as the source.

## Examples

**Which types exist, and how many of each?**

```sparql
SELECT ?type (COUNT(?s) AS ?antall) WHERE {
  GRAPH <urn:graph:grep> { ?s a ?type }
} GROUP BY ?type ORDER BY DESC(?antall)
```

The largest are `u:kompetansemaal` (LK06, about 17,000), `u:kompetansemaal_lk20` (about 15,000) and `u:fagkode`.

**The competence aims in a curriculum** (here the LK20 curriculum for Norwegian, NOR01-08):

```sparql
SELECT ?kode ?tittel WHERE {
  ?km a u:kompetansemaal_lk20 ;
      u:tilhoerer-laereplan d:NOR01-08 ;
      u:kode ?kode ;
      u:tittel ?tittel .
  FILTER(LANG(?tittel) = "default")
} ORDER BY ?kode
```

Titles are available in several languages: `default`, `nob`, `nno`, `eng`, `sme`, `sma` and `smj`.
`default` is the language the curriculum was adopted in.

**Which curriculum replaces which?**

```sparql
SELECT ?kode ?erstatter ?erstattesAv WHERE {
  ?lp u:kode ?kode .
  FILTER(?kode IN ("NOR1-05", "NOR01-06"))
  OPTIONAL { ?lp u:erstatter ?erstatter }
  OPTIONAL { ?lp u:erstattes-av ?erstattesAv }
}
```

The chain runs across the revisions: NOR1-04 → NOR1-05 (LK06) → NOR01-06 (LK20) → NOR01-07 → NOR01-08. «Replaces» is a
professional assessment. When a curriculum is split into several, or only a small part of the content is carried
forward, there is not necessarily a replaces link.

## The ontology

> This section is a short introduction. The ontology is documented in depth on separate pages:
> [what it is](ontologi/oversikt.en.md), [classes and properties](ontologi/klasser-og-egenskaper.en.md),
> [use in queries](ontologi/sporringer.en.md), [inference](ontologi/utledning.en.md) and
> [concept schemes](ontologi/begrepssystemer.en.md).

The Grep data itself has types and properties, but no ontology that describes them. The sandbox has a
Grep ontology (OWL) with 44 classes, for example `u:Laereplan`, `u:Laereplan_lk20`, `u:Kompetansemaal` and
`u:Kompetansemaal_lk20`, with Norwegian and English names and descriptions.

The classes in the ontology are written with a **capital initial**. The types in the data are written in
**lower case** (`u:kompetansemaal`). The reason is that many of the lower-case names are also used as properties. For
example, `u:kompetansemaalsett` is both a type and a property. The ontology links each class to the type in the
data with `owl:equivalentClass` and `rdfs:subClassOf`.

**Which classes exist?**

```sparql
SELECT ?klasse ?navn ?beskrivelse WHERE {
  GRAPH <urn:graph:ontologi> {
    ?klasse a owl:Class ; rdfs:label ?navn .
    FILTER(isIRI(?klasse) && LANG(?navn) = "nb")
    OPTIONAL { ?klasse rdfs:comment ?beskrivelse FILTER(LANG(?beskrivelse) = "nb") }
  }
} ORDER BY ?klasse
```

**Which properties does an LK20 curriculum have?**

```sparql
SELECT ?egenskap ?navn WHERE {
  GRAPH <urn:graph:ontologi> {
    ?egenskap rdfs:domain ?d .
    { FILTER(?d = u:Laereplan_lk20) }
    UNION
    { ?d owl:unionOf/rdf:rest*/rdf:first u:Laereplan_lk20 }
    OPTIONAL { ?egenskap rdfs:label ?navn FILTER(LANG(?navn) = "nb") }
  }
} ORDER BY ?egenskap
```

Domain and range in the ontology have been adjusted to how the data actually looks. General properties such as
`u:tittel`, `u:kode` and `u:status` are used on almost all types and therefore have no domain.

**Superordinate concepts across the revisions.** Curricula, competence aims and competence aim sets exist in one
version for LK06 and one for LK20. The sandbox has a superordinate concept for each of them, which covers both
versions:

| Superordinate concept | LK06 | LK20 |
|---|---|---|
| `udir:Laereplan` | `u:Laereplan` | `u:Laereplan_lk20` |
| `udir:Kompetansemaal` | `u:Kompetansemaal` | `u:Kompetansemaal_lk20` |
| `udir:Kompetansemaalsett` | `u:Kompetansemaalsett` | `u:Kompetansemaalsett_lk20` |

All curricula, regardless of revision:

```sparql
SELECT ?lp ?kode WHERE {
  ?lp a udir:Laereplan ; u:kode ?kode .
} ORDER BY ?kode
```

Main subject areas (LK06) and core elements (LK20) have a similar place in the curriculum, but are different
concepts. They therefore have no shared superordinate concept, and there is no link between them. Classes that
already apply to both revisions, for example `u:Fagkode` and `u:Opplaeringsfag`, have no superordinate concept
either.

**Reform and revision.** The Knowledge Promotion (`udir:KL06`) is the reform. LK06 (`udir:LK06`) and LK20, the
curriculum renewal (`udir:LK20`), are its revisions. Sámi curricula are variants within each revision. Resources
that belong to one revision have `udir:revisjon`:

| Revision | Classes |
|---|---|
| `udir:LK06` | curriculum, competence aim, competence aim set, main subject area and programme subject |
| `udir:LK20` | curriculum, competence aim, competence aim set, core element, interdisciplinary topic, basic skill, glossary entity and verb |

Subject codes, teaching subjects, programme areas and other resources that apply to both revisions have no revision.

Number of competence aims per revision:

```sparql
SELECT ?revisjon (COUNT(?km) AS ?antall) WHERE {
  ?km a udir:Kompetansemaal ; udir:revisjon ?r .
  ?r rdfs:label ?revisjon FILTER(LANG(?revisjon) = "nb")
} GROUP BY ?revisjon
```

**Concept schemes (SKOS).** Subject types, teaching levels, subject categories, subject areas, languages and
language levels are SKOS concepts (`skos:Concept`) in five concept schemes:

| Concept scheme | Concepts |
|---|---|
| `udir:Fagtyper` | common core subjects, optional subjects, common programme subjects … (10) |
| `udir:Opplaeringsnivaaer` | primary and lower secondary school, upper secondary education, preparatory education for adults (3) |
| `udir:Fagkategorier` | the subject categories (8), with the subject areas (51) below them (`skos:broader`/`skos:narrower`) |
| `udir:Spraak` | the languages in Grep (10), linked to the EU language table |
| `udir:Spraaknivaaer` | Level I, II and III in foreign languages (3) |

The concepts are the Grep resources themselves, for example `d:fagtype_valgfag` and `d:FKAT100`. They have
`skos:prefLabel` in Bokmål (`nb`), Nynorsk (`nn`) and, where Grep has it, English (`en`) and Northern Sámi (`se`),
and the code as `skos:notation`. Subject type and teaching level are separate concept schemes. That optional
subjects are used in primary and lower secondary school is stated in the Grep data as `u:opplaeringsnivaa` on the
subject type.

The subject areas in each subject category:

```sparql
PREFIX skos: <http://www.w3.org/2004/02/skos/core#>
SELECT ?kategori ?omraade WHERE {
  ?k skos:topConceptOf udir:Fagkategorier ; skos:prefLabel ?kategori ; skos:narrower ?o .
  ?o skos:prefLabel ?omraade .
  FILTER(LANG(?kategori) = "nb" && LANG(?omraade) = "nb")
} ORDER BY ?kategori ?omraade
```

**Languages and the EU language table.** Each language in Grep has `skos:exactMatch` to the same language in the
[EU language table](http://publications.europa.eu/resource/authority/language), which uses the same ISO 639 codes:
`d:nob` is `<http://publications.europa.eu/resource/authority/language/NOB>`. Grep can then be used together with
other data that follows the EU standard. Curricula that are available in Northern Sámi:

```sparql
PREFIX skos: <http://www.w3.org/2004/02/skos/core#>
SELECT ?lp ?kode WHERE {
  ?lp u:tilgjengelige-spraak/skos:exactMatch <http://publications.europa.eu/resource/authority/language/SME> ;
      u:kode ?kode .
} ORDER BY ?kode
```

The language levels correspond to the CEFR levels A1, A2 and B1, which are given as text in `u:cefr`. CEFR has no
official vocabulary with fixed addresses yet, so the sandbox does not link the levels any further.

**Dublin Core.** The relations in Grep are also available with Dublin Core names (`dcterms:`), so that tools that
know Dublin Core understand them directly:

| Grep | Dublin Core |
|---|---|
| `u:erstatter` / `u:erstattes-av` | `dcterms:replaces` / `dcterms:isReplacedBy` |
| `u:tilhoerer-laereplan` | `dcterms:isPartOf` |
| `u:fastsatt-dato` (the date the curriculum was adopted) | `dcterms:dateAccepted` |
| `u:fastsatt-spraak` (the language the curriculum was adopted in) | `dcterms:language` |

`u:tilgjengelige-spraak` has no Dublin Core version: it covers all the languages the curriculum is available in,
including the one it was adopted in. Title, code, description and last changed have none yet either. Use the
`u:` properties for them.

The chain of curricula that replace each other, with Dublin Core:

```sparql
PREFIX dcterms: <http://purl.org/dc/terms/>
SELECT ?fra ?til WHERE {
  ?a dcterms:isReplacedBy ?b .
  ?a u:kode ?fra . ?b u:kode ?til .
  FILTER(STRSTARTS(?fra, "NOR1"))
} ORDER BY ?fra
```

**Validity and schema.org.** All the `udir:` properties for validity and periods are described in the ontology,
with names and explanations in Bokmål, Nynorsk and English. `udir:gyldigFra` and `udir:gyldigTil` also exist as
`schema:validFrom` and `schema:validThrough`, which is the most common vocabulary for validity on the web.
Teaching and examination have no schema.org version, because schema.org would then not distinguish between the
three periods.

```sparql
PREFIX schema: <https://schema.org/>
SELECT ?fra ?til WHERE { d:AGR3001 schema:validFrom ?fra ; schema:validThrough ?til }
```

**Using the ontology in queries.** Every night the sandbox infers the types from the ontology (`urn:graph:utledet`),
so the classes with a capital initial and the superordinate concepts can be used directly:

```sparql
SELECT ?klasse (COUNT(?s) AS ?antall) WHERE {
  VALUES ?klasse { u:Kompetansemaal u:Kompetansemaal_lk20 }
  ?s a ?klasse
} GROUP BY ?klasse
```

The sandbox does not run a reasoner. The inference consists of its own SPARQL rules (`sparql/utledning/` in the
repository) that follow `rdfs:subClassOf` and `rdfs:subPropertyOf` in the ontology. Domain and range are
deliberately not used to infer types. At Udir, `?s a u:Kompetansemaal` gives no hits.

## Normalised data

Every night, after loading, the sandbox fixes weaknesses in the dump: validity as separate resources,
periods as dates, and dates and numbers with the correct data types. The rules are in SPARQL Update in
`sparql/normalisering/` in the repository.

**Validity as separate resources.** Each link with a from–to date gets a resource of the type `udir:Gyldighet` with
the properties `udir:relasjon`, `udir:objekt`, `udir:gyldigFra` and `udir:gyldigTil`. The resource is attached to the
subject with `udir:gyldighet`. The IRI is composed of the subject, the relation and the object, for example
`http://psi.udir.no/kl06/gyldighet/ADI2001/opplaeringsfag/ADI2Z01`, and is the same from night to night.
The dates are `xsd:date`, and both ends are always set (see «Periods» below about 1970-01-01 and 2100-12-31).

```sparql
SELECT ?fag ?fra ?til WHERE {
  d:ADI2001 udir:gyldighet ?g .
  ?g udir:relasjon u:opplaeringsfag ;
     udir:objekt ?fag ;
     udir:gyldigFra ?fra ;
     udir:gyldigTil ?til .
}
```

All links that were valid on a given date:

```sparql
SELECT ?s ?relasjon ?objekt WHERE {
  ?s udir:gyldighet ?g .
  ?g udir:relasjon ?relasjon ; udir:objekt ?objekt ;
     udir:gyldigFra ?fra ; udir:gyldigTil ?til .
  FILTER(?fra <= "2020-08-01"^^xsd:date && ?til >= "2020-08-01"^^xsd:date)
} LIMIT 100
```

A link can have several validity periods. Period number 2 and onwards get the number after the IRI, for example
`…/gyldighet/DTDGH2----/bygger-paa-programomraade/TPTIP1----/2` (valid from 2023-08-01, after the first
period ended 2022-07-31). In the dump, such properties are called `u:gyldighet-2-…`.

**Periods: validity, teaching and examination.** Grep expresses time both with editorial dates
(`u:gyldig-fra`/`u:gyldig-til`) and with semesters (`d:semester_hoest_2021`). The sandbox turns both into dates
(`xsd:date`), so that the same comparison works everywhere:

| Property | Where | Source |
|---|---|---|
| `udir:gyldigFra` / `udir:gyldigTil` | subject codes, curricula, notes etc. | `u:gyldig-fra` / `u:gyldig-til` (set editorially) |
| `udir:gyldigFra` / `udir:gyldigTil` | programme areas, education programmes | `u:foerste-semester` / `u:siste-semester` |
| `udir:undervisningFra` / `udir:undervisningTil` | subject codes with teaching | `u:naar-gis-det-undervisning-…-semester` |
| `udir:eksamenFra` / `udir:eksamenTil` | subject codes with examinations | `u:naar-kan-man-ta-eksamen-…-semester` |
| `udir:startdato` / `udir:sluttdato` | semesters | spring 01.01–31.07, autumn 01.08–31.12 |

- The from date is the first and the to date the **last** day of the period. Times of day in the Grep data are removed.
- **1970-01-01 and 2100-12-31** mean that Grep has not set a date at that end («from the start» or
  «until further notice»). These are the sandbox's own values, not Udir's.
- **Teaching and examination are separate periods.** A subject code can have both, only one of them or neither. If it
  has no examination, it has no `udir:eksamenFra`. So always ask: teaching or examination? The validity dates
  are set editorially and may differ slightly from the semesters.
- **Status is something else.** `st:publisert` means that the record is in use in Grep, not that it applies today. A
  subject code is often published after the last teaching semester, as long as the examination can be taken.

Subject codes taught today:

```sparql
SELECT ?fk ?fra ?til WHERE {
  BIND(xsd:date(SUBSTR(STR(NOW()), 1, 10)) AS ?idag)
  ?fk udir:undervisningFra ?fra ; udir:undervisningTil ?til .
  FILTER(?fra <= ?idag && ?til >= ?idag)
} ORDER BY ?fk
```

Replace `undervisning` (teaching) with `eksamen` (examination) or `gyldig` (validity) for the other periods. `?idag`
(today) is made without a time zone on purpose: the Grep dates have no time zone, and a direct comparison with
`NOW()` can then give the wrong answer around midnight.

Could the examination in AGR3001 be taken in the spring of 2026?

```sparql
SELECT ?fra ?til ?kanTaEksamen WHERE {
  d:semester_vaar_2026 udir:startdato ?start ; udir:sluttdato ?slutt .
  d:AGR3001 udir:eksamenFra ?fra ; udir:eksamenTil ?til .
  BIND(?fra <= ?slutt && ?til >= ?start AS ?kanTaEksamen)
}
```

**Title in Bokmål and Nynorsk.** `u:tittel` with the language `default` is the title in the language the
curriculum was adopted in. It can be Nynorsk, and for 19 LK20 curricula Northern Sámi. This also applies to the
competence aims and core elements in them. The curricula and everything that belongs to them therefore have one
title per written form of Norwegian, with a fixed order of fallbacks:

| Property | 1st choice | 2nd choice | 3rd choice |
|---|---|---|---|
| `udir:bokmaalTittel` | Bokmål | Nynorsk | the language of adoption |
| `udir:nynorskTittel` | Nynorsk | Bokmål | the language of adoption |

The value is tagged with the language it is actually in (`nb`, `nn`, `se` …), so `LANG()` shows whether a fallback
has been used. The competence aims in a Sámi curriculum, in Bokmål:

```sparql
SELECT ?kode ?tittel WHERE {
  ?km u:tilhoerer-laereplan d:DDU02-03 ; u:kode ?kode ; udir:bokmaalTittel ?tittel .
} ORDER BY ?kode
```

**Dates and numbers with the correct data types.** These properties have been converted from text directly in
`urn:graph:grep`:

| Data type | Properties |
|---|---|
| `xsd:dateTime` | `u:sist-endret`, `u:gyldig-fra`, `u:gyldig-til`, `u:fastsatt-dato`, `u:siste-eksamen` |
| `xsd:integer` | `u:aarstimer`, `u:aarstimer-doeve-og-tunghoerte`, `u:aarstimer-formgivningsfag`, `u:aarstimer-samisk`, `u:omfang-totalt`, `u:omfang-vitnemaal`, `u:omfang-til-naa` |
| `xsd:decimal` | `u:opplaeringstid`, `u:verdiskapingstid` (decimal comma in the dump, «1,00» becomes 1.00) |

Date functions and comparisons work directly:

```sparql
SELECT ?s ?endret WHERE {
  ?s u:sist-endret ?endret .
  FILTER(?endret >= "2026-01-01T00:00:00"^^xsd:dateTime)
} ORDER BY DESC(?endret) LIMIT 20
```

**This works differently from Udir.** If you compare with a text string, for example
`FILTER(?d >= "2026-01-01")`, you get no hits here. Use a typed value as above, or `STR(?d)`.

## Links to other knowledge graphs

> This section is a short introduction. The links are documented in depth on separate pages:
> [overview](koblinger/oversikt.en.md), [STYRK-08 and ISCO-08](koblinger/styrk.en.md), [ESCO](koblinger/esco.en.md),
> [competence aims and ESCO skills](koblinger/km-esco.en.md), [NUS and ISCED](koblinger/nus.en.md) and
> [Grep in CASE format](koblinger/case.en.md).

**Occupations (STYRK-08 and ESCO).** The Vg3 programme areas that have a professional title (`u:yrkestittel`) are
linked to their occupational group in Statistics Norway's (SSB) occupational classification STYRK-08 with
`udir:yrkesklassifisering`. STYRK-08 is based on ISCO-08, and each group has `skos:exactMatch` to the same ISCO
group in ESCO, the EU classification of occupations and skills. From there you find the ESCO occupations and their
skills.

- **301 of 310 programme areas** have a link, including expired ones, so that those who took the education earlier
  are included. 194 links come directly from SSB's occupation catalogue (Yrkeskatalogen). The others have been
  assessed manually.
- Links never go to STYRK major group 1 (managers) or 2 (professionals), which require higher education.
- STYRK-08 is a concept scheme (`udir:Styrk08`) with all 582 groups at four levels and `skos:broader`
  between them. SSB has no fixed URIs for the codes, so the sandbox makes its own (`styrk:7231`).
- The source is [ontologi/koblinger/styrk.csv](https://github.com/aremjolsnes/grep-jena-fuseki/blob/main/ontologi/koblinger/styrk.csv).
  For each link it states whether it comes from SSB (`ssb-yrkeskatalog`) or has been assessed manually.

**Which occupational groups do the motor vehicle subjects educate for?** (professional titles that start with «Bil»)

```sparql
SELECT ?kode ?yrke ?styrk ?gruppe ?isco WHERE {
  ?p u:yrkestittel ?yrke ; u:kode ?kode ; udir:yrkesklassifisering ?k .
  FILTER(lang(?yrke) = "default" && STRSTARTS(?yrke, "Bil"))
  ?k skos:notation ?styrk ; skos:prefLabel ?gruppe ; skos:exactMatch ?isco .
} ORDER BY ?kode
```

**How many programme areas educate for each major group?**

```sparql
SELECT ?hovedgruppe ?navn (COUNT(DISTINCT ?p) AS ?antall) WHERE {
  ?p udir:yrkesklassifisering ?k .
  ?k skos:broader+ ?h .
  ?h skos:topConceptOf udir:Styrk08 ; skos:notation ?hovedgruppe ; skos:prefLabel ?navn .
} GROUP BY ?hovedgruppe ?navn ORDER BY ?hovedgruppe
```

**The ESCO occupations.** Below the ISCO groups are ESCO's occupations. The sandbox includes all the ESCO occupations
under the groups the programme areas are linked to, including the sub-occupations: around 700 occupations, each
with a Norwegian name, a Norwegian description (`skos:definition`), an ESCO code and `skos:broader` to the ISCO group
or the occupation above. The URIs are ESCO's own. ESCO has no public SPARQL endpoint, so the occupations are fetched
from the ESCO API with `scripts/lag-esco-ttl.py`.

**The ESCO skills.** The skills of the ESCO occupations are also included: around 6,500 skills and 26,000 links from
the ESCO version given in `ontologi/koblinger/esco-ferdigheter.ttl`. In addition, all 120 transversal skills are
included (reuse level *transversal*, for example *resolve conflicts* and *exercise rights and responsibilities*),
including those not linked to any occupation. The language skills are not included.
- The links go from skill to occupation, as ESCO has them: `esco:isEssentialSkillFor` (essential) and
  `esco:isOptionalSkillFor` (optional).
- Each skill has `skos:prefLabel`, `skos:altLabel` and `skos:definition` in Norwegian.
- `esco:skillType` says whether it is a skill/competence or knowledge. `esco:skillReuseLevel` says whether it is
  transversal, cross-sector, sector-specific or occupation-specific.
- The skill groups above the skills are in `skos:broader`. Knowledge skills also point to fields of education in
  ISCED-F 2013, the same ones the NUS codes point to.
- The skills are downloaded from ESCO (one file per version) and extracted with `scripts/lag-esco-ferdigheter-ttl.py`. The
  nightly job reports a deviation when ESCO has a newer version.

Links between competence aims and ESCO skills currently exist for three curricula (see «Competence aims and
ESCO skills» below).

> **This service uses the ESCO classification of the European Commission.** The sandbox has a *modified* version of
> ESCO: only an extract (the occupations under the ISCO groups the programme areas are linked to, and their skills),
> and the language code has been changed from `no` to `nb`. The links from Grep to
> ESCO are the sandbox's own and not part of ESCO. The European Commission does not guarantee that ESCO, or the translations in
> ESCO, are correct, up to date or complete. Terms: [ESCO, Download](https://esco.ec.europa.eu/en/use-esco/download)
> (Commission Decision 2011/833/EU on reuse).

**Which ESCO occupations does the motor vehicle subject, heavy vehicles (Bilfaget, tunge kjøretøy) educate for?**

```sparql
SELECT ?kode ?yrke ?beskrivelse WHERE {
  d:TPBTK3---- udir:yrkesklassifisering/skos:exactMatch ?isco .
  ?y skos:broader+ ?isco ; skos:notation ?kode ; skos:prefLabel ?yrke ; skos:definition ?beskrivelse .
} ORDER BY ?kode
```

**Which skills are essential for a vehicle maintenance attendant (servicetekniker, bil), and how many other occupations share them?**

```sparql
PREFIX esco: <http://data.europa.eu/esco/model#>
SELECT ?ferdighet ?type (COUNT(DISTINCT ?annet) AS ?andreYrker) WHERE {
  ?y skos:prefLabel "servicetekniker, bil"@nb .
  ?f esco:isEssentialSkillFor ?y ; skos:prefLabel ?ferdighet ; esco:skillType/skos:prefLabel ?type .
  OPTIONAL { ?f esco:isEssentialSkillFor|esco:isOptionalSkillFor ?annet FILTER(?annet != ?y) }
} GROUP BY ?ferdighet ?type ORDER BY DESC(?andreYrker)
```

**Skills in the same field of education (ISCED-F) as the education of a programme area:**

```sparql
PREFIX esco: <http://data.europa.eu/esco/model#>
SELECT DISTINCT ?fagfelt ?ferdighet WHERE {
  d:TPBTK3---- udir:utdanningsklassifisering/skos:broadMatch ?iscedf .
  FILTER(STRSTARTS(STR(?iscedf), STR(iscedf:)))
  ?iscedf skos:prefLabel ?fagfelt .
  ?f a esco:Skill ; skos:broader ?iscedf ; skos:prefLabel ?ferdighet .
} ORDER BY ?ferdighet LIMIT 50
```

**Competence aims and ESCO skills.** The competence aims in Vg3 curricula are linked to the ESCO skills of the
occupations the programme area educates for, and to ESCO's transversal skills. There is no official link between
curricula and ESCO. These links are the sandbox's own and not part of ESCO. A language model proposes the links
(`scripts/foreslaa-km-esco.py`). All 223 current Vg3 curricula with a STYRK link have links, 23,940 in total,
and they are of two kinds:
- **Assessed by a human (454):** the pilots BMK03-03 (120 links), HEA03-03 (115) and ELE03-04 (106), BKF03-02
  (63) and a random sample of 50.
- **Automatic and not assessed (23,486):** the rest. In a trial, all 403 proposals that a human assessed were
  accepted. Afterwards, a random sample of 50 automatic links, from 50 different curricula, was assessed, and
  all 50 were correct. This means that at least 93% of the automatic links are correct (95% confidence interval).
  The sandbox therefore includes the automatic links and corrects them afterwards instead.

ESCO has no occupations for florist (ISCO 7549). BLD03-03 and BLD05-01 are therefore only linked to the
transversal skills, and most of these links are `skos:relatedMatch`.

Both kinds have direct SKOS triples. Whether a human has assessed the link is stated in the SSSOM node
(`sssom:reviewer_label`; see the query below).

The relation is read from the competence aim:

| Relation | Means | Example |
|---|---|---|
| `skos:closeMatch` | about the same | KM8647 (low-voltage systems) ↔ *repair vehicle electrical systems* |
| `skos:narrowMatch` | the skill is part of the aim | KM8640 (wheel equipment) ↔ *balance tyres* |
| `skos:broadMatch` | the skill is broader than the aim | KM10083 (brakes) ↔ *carry out repair of vehicles* |
| `skos:relatedMatch` | related, but not part of the aim | KM8644 (drivetrains) ↔ *hybrid vehicle architecture* |

The links are described with [SSSOM](https://mapping-commons.github.io/sssom/), a standard for links between
vocabularies. Each link has its own node (`sssom:Mapping`) with the justification, author, reviewer and which
mapping set it belongs to. All the links also exist as direct SKOS triples. The source is
`ontologi/koblinger/km-esco/*.sssom.tsv`. Proposals that a human has rejected are in `*.avvist.tsv` and are not
loaded.

**Only links that a human has assessed:**

```sparql
SELECT ?km ?relasjon ?ferdighet ?kontrollor WHERE {
  ?m a sssom:Mapping ; sssom:subject_id ?km ; sssom:predicate_id ?r ; sssom:object_id ?f ;
     sssom:reviewer_label ?kontrollor .
  ?f skos:prefLabel ?ferdighet .
  BIND(STRAFTER(STR(?r), "#") AS ?relasjon)
} ORDER BY ?km LIMIT 100
```

**The skills of a competence aim:**

```sparql
SELECT ?relasjon ?ferdighet ?type WHERE {
  d:KM8644 ?r ?f .
  ?f a esco:Skill ; skos:prefLabel ?ferdighet ; esco:skillType/skos:prefLabel ?type .
  VALUES ?r { skos:closeMatch skos:narrowMatch skos:broadMatch skos:relatedMatch }
  BIND(STRAFTER(STR(?r), "#") AS ?relasjon)
} ORDER BY ?relasjon ?ferdighet
```

**Gap 1: competence aims without an ESCO skill.** Which aims in the curriculum did we find no ESCO skill for?
For BMK03-03 the answer is empty: after the transversal ESCO skills were included as candidates, all
22 competence aims have at least one skill. Change the curriculum code to see the gaps in other curricula.

```sparql
# forventer tomt
SELECT ?kode ?tekst WHERE {
  d:BMK03-03 u:kompetansemaalsett/u:kompetansemaal ?km .
  ?km u:kode ?kode ; udir:bokmaalTittel ?tekst .
  FILTER NOT EXISTS {
    ?km skos:closeMatch|skos:narrowMatch|skos:broadMatch|skos:relatedMatch ?f . ?f a esco:Skill
  }
}
```

**Gap 2: essential ESCO skills without a competence aim.** Which skills are essential for the occupations the
programme area educates for, but not linked to any competence aim in the curriculum?

```sparql
SELECT ?ferdighet (COUNT(DISTINCT ?y) AS ?antallYrker) WHERE {
  d:TPBMK3---- udir:yrkesklassifisering/skos:exactMatch ?isco .
  ?y skos:broader+ ?isco .
  ?f esco:isEssentialSkillFor ?y ; skos:prefLabel ?ferdighet .
  FILTER NOT EXISTS {
    d:BMK03-03 u:kompetansemaalsett/u:kompetansemaal ?km .
    ?km skos:closeMatch|skos:narrowMatch|skos:broadMatch|skos:relatedMatch ?f
  }
} GROUP BY ?ferdighet ORDER BY DESC(?antallYrker) ?ferdighet
```

A gap means «not found among the candidates». The candidates are the skills of the ESCO occupations under the ISCO
group of the programme area, plus ESCO's 120 transversal skills (except language). A skill that neither belongs to
the occupations nor is transversal can therefore be missing. An example is *work ergonomically* for the health worker
subject, which was added by hand.

**Education (NUS and ISCED).** All the programme areas, including Vg1 and Vg2, are linked to their education in
Statistics Norway's (SSB) Norwegian Standard Classification of Education NUS with `udir:utdanningsklassifisering`.
There is no official table from programme area to NUS, so the link is the sandbox's experimental proposal. The NUS
code has `skos:broadMatch` on to the field of education in ISCED-F 2013 (which ESCO publishes) and the level in
ISCED 2011, according to SSB's own correspondence tables. These are the classifications used in European education
statistics and in Europass.

- **492 of 498 programme areas** have a link. 421 have the same name and year level as the NUS code, for example
  «Bilfaget, lette kjøretøy» at Vg3 and NUS 455204 «Bilfaget, lette kjøretøy, Vg3».
- If the code exists in both the new and the old scheme, expired programme areas get the old scheme and published ones the new.
- Variants for Steiner schools, Montessori schools and the German School have the same code as the ordinary version
  of the programme area.
- 21 links where the name did not match have been assessed by a human (the method «manuell»). If NUS has not got the new
  name, the code is for an older version, for example «Sykkelmekanikerfaget» and NUS 455240 «Sykkelreparatør, VK II».
- The first digit of the NUS code is the level: 3 is upper secondary basic education (Vg1 and Vg2), and 4 is upper
  secondary final education (Vg3).
- The source is [ontologi/koblinger/nus.csv](https://github.com/aremjolsnes/grep-jena-fuseki/blob/main/ontologi/koblinger/nus.csv).
  The method is given for each link. The NUS version is given in `owl:versionInfo` on `udir:Nus`.
- Every night it is checked whether SSB has removed a code we use, or whether Grep has got programme areas that have
  not been assessed. Both are reported as deviations.

**Education, field of education and level for the programme areas in the motor vehicle subject:**

```sparql
SELECT ?kode ?tittel ?nus ?utdanning ?fagfelt ?nivaa WHERE {
  ?p u:kode ?kode ; u:tittel ?tittel ; udir:utdanningsklassifisering ?n .
  FILTER(lang(?tittel) = "default" && STRSTARTS(?tittel, "Bilfaget"))
  ?n skos:notation ?nus ; skos:prefLabel ?utdanning .
  OPTIONAL { ?n skos:broadMatch ?fagfelt FILTER(STRSTARTS(STR(?fagfelt), STR(iscedf:))) }
  OPTIONAL { ?n skos:broadMatch/skos:prefLabel ?nivaa FILTER(lang(?nivaa) = "en") }
} ORDER BY ?kode
```

**Both occupation and education for one programme area:**

```sparql
SELECT ?utdanning ?yrke ?isco WHERE {
  d:TPBTK3---- udir:utdanningsklassifisering/skos:prefLabel ?utdanning ;
               udir:yrkesklassifisering ?k .
  ?k skos:prefLabel ?yrke ; skos:exactMatch ?isco .
}
```

## Full-text search

The sandbox has a full-text index (Lucene via jena-text) of the titles. For competence aims, the title is the
text of the aim itself. The search is much faster than `FILTER(CONTAINS(…))` and also finds other inflected forms of
the word:

| Search in | Property | Analysis |
|---|---|---|
| Bokmål | `udir:bokmaalTittel` (default) | Norwegian stemming: «modellering» also finds «Modeller» |
| Nynorsk | `udir:nynorskTittel` | Norwegian stemming |
| All languages | `u:tittel` | Word by word, without stemming |

`udir:bokmaalTittel` and `udir:nynorskTittel` exist for curricula and everything that belongs to them (see «Title in
Bokmål and Nynorsk»), but not for subject codes and teaching subjects. You find those with `u:tittel`.

**LK20 competence aims in mathematics about statistics, best hits first:**

```sparql
SELECT ?km ?tekst ?score WHERE {
  (?km ?score) text:query (udir:bokmaalTittel "statistikk") .
  ?km a u:kompetansemaal_lk20 ;
      u:tilhoerer-laereplan d:MAT01-06 ;
      udir:bokmaalTittel ?tekst .
} ORDER BY DESC(?score)
```

**Search syntax** (Lucene): `"kritisk tenking"` searches for the phrase, `modell*` for words that start with «modell»,
and `kildekritikk OR kildebruk` for one of the words. A number after the search limits the number of hits, for example
`(udir:bokmaalTittel "statistikk" 50)`. Without a number, the search gives up to 10,000 hits.

The index is updated when the data is loaded every night. It exists only in the sandbox, not at Udir.

## Curriculum excerpt for AI

A solution that uses AI on assessment data needs «the relevant part of the curriculum» in the prompt, and preferably
no more. The query below gives a small and complete excerpt for **one subject code on one date** (LK20):

- the curriculum that applied on the date, with the relevance of the subject and the assessment scheme (overall
  achievement, examination for pupils and final assessment);
- the curriculum's text about what the basic skills and the interdisciplinary topics mean in the subject, but only
  those that the competence aims at the year level point to;
- the competence aim set for the year level, with formative assessment and overall achievement assessment;
- the competence aims, each with
  - the core elements, the basic skills and the interdisciplinary topics the aim belongs to;
  - the verbs in the aim, with Udir's explanation of the verb;
  - the explanation of the aim («didactic support»), where Grep has it;
  - the aims from earlier year levels that the aim builds on (`u:bygger-paa`);
- the core elements, with descriptions.

```mermaid
flowchart LR
  inn(["Subject code<br/>+ date"]) --> of["Teaching subject"]
  of --> lp["Curriculum<br/>that applied on the date"]
  of --> kms["Competence aim set<br/>for the year level"]
  kms --> km["Competence aims"]
  lp --> lpt["Relevance of the subject,<br/>assessment scheme"]
  km --> ke["Core elements"]
  km --> gf["Basic skills<br/>and interdisciplinary topics"]
  km --> verb["Verbs, with explanations"]
  km --> fork["Explanation of the aim"]
  km --> bp["Aims it builds on<br/>from earlier year levels"]
```

> **Application:** [laereplan-prompt](https://github.com/aremjolsnes/laereplan-prompt) uses this query to
> build a ready-made prompt from the curriculum excerpt and assessment data, and can send it to a language model.

Each link in the chain subject code → teaching subject → curriculum and competence aim set is chosen based on the
validity on the date (`udir:gyldighet`, see «Normalised data»). You then get the version that applied when the
assessment was given. For example, MAT0015 gives the curriculum MAT01-05 for 2025-01-01 and MAT01-06 for today. The
texts are in Bokmål, with `default` as the fallback.

The excerpt works equally well for primary and lower secondary school (each year level has its own subject code, for
example MAT0004 for year 4), common core subjects in upper secondary and programme subjects such as Mathematics R1/R2,
Physics 1 and Chemistry 1. Overall achievement assessment exists only where the subject has an overall achievement
grade (year 10 and upper secondary).

The answer is a graph. Ask for `text/turtle` or `application/ld+json`, and the answer can be put straight into a prompt.
For MAT0015 it is about 31 kB as Turtle, and the query usually takes less than four seconds. The query is
also in
[docs/eksempler/laereplanutsnitt.rq](https://github.com/aremjolsnes/grep-jena-fuseki/blob/main/docs/eksempler/laereplanutsnitt.rq).

Change the subject code and date in `VALUES`. With `UNDEF`, today's date is used. Subject codes without an LK20
curriculum on the date give an empty answer. This applies, among others, to private school codes, unspecified
programme subjects (UPF) and expired subject codes such as MAT0010.

Worth knowing:

- **Verbs.** Global verbs (`u:globalt-verb true`) apply to all curricula. A curriculum can have its own, local
  verbs (`u:globalt-verb false`, `u:tilhoerer-laereplan`). If the curriculum has a local verb with the same name as a
  global one, the local one overrides it, even when the competence aim points to the global one. The excerpt then
  gives the local verb with its explanation. In natural science (NAT01-05) this applies, for example, to *beskrive*
  (describe), *presentere* (present) and *utforske* (explore).
- **`u:bygger-paa`** (builds on) is registered for some subjects and not for others. Mathematics year 10, 1T, social
  studies, English and history have it. Mathematics R1 and S1, Physics 1 and Chemistry 1 do not, even though later
  aims build on them (R2 builds on R1).
- **The explanation** («didactic support», `u:forklaring`) exists for about 400 competence aims in 77 curricula,
  most of them in mathematics years 1–10 (MAT01-06) and natural science.

```sparql
PREFIX u:    <http://psi.udir.no/ontologi/kl06/>
PREFIX d:    <http://psi.udir.no/kl06/>
PREFIX udir: <http://psi.udir.no/ontologi/>
PREFIX xsd:  <http://www.w3.org/2001/XMLSchema#>

CONSTRUCT {
  ?fk   a u:fagkode ; u:kode ?fkKode ; u:tittel ?fkTittel ; u:opplaeringsfag ?of .
  ?of   a u:opplaeringsfag ; u:kode ?ofKode ; u:tittel ?ofTittel ;
        u:laereplan-referanse ?lp ; u:tilhoerende-kompetansemaalsett ?kms .
  ?lp   a u:laereplan ; u:kode ?lpKode ; u:tittel ?lpTittel ; u:gyldig-fra ?lpFra ;
        u:fagets-relevans ?relevans ; u:kjerneelementer ?ke ;
        u:vurderingsordning-standpunkt ?vStandpunkt ; u:vurderingsordning-eksamen-elev ?vEksamen ;
        u:vurderingsordning-sluttvurdering ?vSlutt ;
        u:grunnleggende-ferdigheter-muntlig ?gf1 ; u:grunnleggende-ferdigheter-skrive ?gf2 ;
        u:grunnleggende-ferdigheter-lese ?gf3 ; u:grunnleggende-ferdigheter-regne ?gf4 ;
        u:grunnleggende-ferdigheter-digitale ?gf5 ;
        u:tverrfaglige-temaer-folkehelse-og-livsmestring ?tt1 ;
        u:tverrfaglige-temaer-demokrati-og-medborgerskap ?tt2 ;
        u:tverrfaglige-temaer-baerekraftig-utvikling ?tt3 .
  ?ke   a u:kjerneelement ; u:kode ?keKode ; u:tittel ?keTittel ; u:beskrivelse ?keBeskrivelse .
  ?kms  a u:kompetansemaalsett ; u:kode ?kmsKode ; u:tittel ?kmsTittel ;
        u:underveisvurdering ?underveis ; u:standpunktvurdering ?standpunkt ;
        u:kompetansemaal ?km .
  ?km   a u:kompetansemaal ; u:kode ?kmKode ; u:tittel ?kmTittel ; u:rekkefoelge ?kmNr ;
        u:forklaring ?kmForklaring ;
        u:tilknyttede-kjerneelementer ?kmKe ; u:bygger-paa ?forrige ;
        u:tilknyttede-grunnleggende-ferdigheter ?gf ; u:tilknyttede-tverrfaglige-temaer ?tt ;
        u:tilknyttede-verb ?verb .
  ?forrige a u:kompetansemaal ; u:kode ?forrigeKode ; u:tittel ?forrigeTittel .
  ?gf   a u:grunnleggende_ferdighet ; u:kode ?gfKode ; u:tittel ?gfTittel .
  ?tt   a u:tverrfaglig_tema ; u:kode ?ttKode ; u:tittel ?ttTittel .
  ?verb a u:verb ; u:kode ?verbKode ; u:tittel ?verbTittel ; u:beskrivelse ?verbBeskrivelse .
}
WHERE {
  VALUES (?fk ?datoInn) { (d:MAT0015 UNDEF) }
  BIND(COALESCE(?datoInn, xsd:date(SUBSTR(STR(NOW()), 1, 10))) AS ?dato)

  # Fagkode → opplæringsfag, gyldig på datoen
  ?fk u:kode ?fkKode .
  ?fk udir:gyldighet [ udir:relasjon u:opplaeringsfag ; udir:objekt ?of ;
                       udir:gyldigFra ?f1 ; udir:gyldigTil ?t1 ] .
  FILTER(?f1 <= ?dato && ?dato <= ?t1)
  ?of u:kode ?ofKode .

  # Opplæringsfag → læreplan og kompetansemålsett, gyldig på datoen
  ?of udir:gyldighet [ udir:relasjon u:laereplan-referanse ; udir:objekt ?lp ;
                       udir:gyldigFra ?f2 ; udir:gyldigTil ?t2 ] .
  FILTER(?f2 <= ?dato && ?dato <= ?t2)
  ?of udir:gyldighet [ udir:relasjon u:tilhoerende-kompetansemaalsett ; udir:objekt ?kms ;
                       udir:gyldigFra ?f3 ; udir:gyldigTil ?t3 ] .
  FILTER(?f3 <= ?dato && ?dato <= ?t3)
  ?kms u:tilhoerer-laereplan ?lp .
  ?lp a u:laereplan_lk20 ; u:kode ?lpKode .   # Bare LK20
  ?kms u:kode ?kmsKode .

  # Titler og tekster. udir:bokmaalTittel (N5) finnes bare for læreplanen og det som hører til den,
  # ikke for fagkode og opplæringsfag. Der brukes u:tittel på bokmål, med default som reserve.
  OPTIONAL { ?fk  u:tittel ?fkN . FILTER(lang(?fkN) = "nob") }
  OPTIONAL { ?fk  u:tittel ?fkD . FILTER(lang(?fkD) = "default") }
  OPTIONAL { ?of  u:tittel ?ofN . FILTER(lang(?ofN) = "nob") }
  OPTIONAL { ?of  u:tittel ?ofD . FILTER(lang(?ofD) = "default") }
  OPTIONAL { ?lp  udir:bokmaalTittel ?lpTittel }
  OPTIONAL { ?lp  u:gyldig-fra ?lpFra }
  OPTIONAL { ?kms udir:bokmaalTittel ?kmsTittel }
  OPTIONAL { ?lp  u:fagets-relevans ?rN . FILTER(lang(?rN) = "nob") }
  OPTIONAL { ?lp  u:fagets-relevans ?rD . FILTER(lang(?rD) = "default") }
  OPTIONAL { ?kms u:underveisvurdering ?uN . FILTER(lang(?uN) = "nob") }
  OPTIONAL { ?kms u:underveisvurdering ?uD . FILTER(lang(?uD) = "default") }
  OPTIONAL { ?kms u:standpunktvurdering ?sN . FILTER(lang(?sN) = "nob") }
  OPTIONAL { ?kms u:standpunktvurdering ?sD . FILTER(lang(?sD) = "default") }
  BIND(STR(COALESCE(?fkN, ?fkD)) AS ?fkTittel)
  BIND(STR(COALESCE(?ofN, ?ofD)) AS ?ofTittel)
  BIND(STR(COALESCE(?rN, ?rD)) AS ?relevans)
  BIND(STR(COALESCE(?uN, ?uD)) AS ?underveis)
  BIND(STR(COALESCE(?sN, ?sD)) AS ?standpunkt)

  # Vurderingsordningen for faget (standpunkt, eksamen for elever, sluttvurdering)
  OPTIONAL { ?lp u:vurderingsordning-standpunkt ?vsN . FILTER(lang(?vsN) = "nob") }
  OPTIONAL { ?lp u:vurderingsordning-standpunkt ?vsD . FILTER(lang(?vsD) = "default") }
  OPTIONAL { ?lp u:vurderingsordning-eksamen-elev ?veN . FILTER(lang(?veN) = "nob") }
  OPTIONAL { ?lp u:vurderingsordning-eksamen-elev ?veD . FILTER(lang(?veD) = "default") }
  OPTIONAL { ?lp u:vurderingsordning-sluttvurdering ?vlN . FILTER(lang(?vlN) = "nob") }
  OPTIONAL { ?lp u:vurderingsordning-sluttvurdering ?vlD . FILTER(lang(?vlD) = "default") }
  BIND(STR(COALESCE(?vsN, ?vsD)) AS ?vStandpunkt)
  BIND(STR(COALESCE(?veN, ?veD)) AS ?vEksamen)
  BIND(STR(COALESCE(?vlN, ?vlD)) AS ?vSlutt)

  # Læreplanens tekst om hva de grunnleggende ferdighetene (GF1–GF5) og de tverrfaglige temaene (TT1–TT3)
  # betyr i faget. Bare de som minst ett kompetansemål på trinnet peker på, tas med.
  OPTIONAL { ?lp u:grunnleggende-ferdigheter-muntlig ?g1N . FILTER(lang(?g1N) = "nob") }
  OPTIONAL { ?lp u:grunnleggende-ferdigheter-muntlig ?g1D . FILTER(lang(?g1D) = "default") }
  OPTIONAL { ?lp u:grunnleggende-ferdigheter-skrive ?g2N . FILTER(lang(?g2N) = "nob") }
  OPTIONAL { ?lp u:grunnleggende-ferdigheter-skrive ?g2D . FILTER(lang(?g2D) = "default") }
  OPTIONAL { ?lp u:grunnleggende-ferdigheter-lese ?g3N . FILTER(lang(?g3N) = "nob") }
  OPTIONAL { ?lp u:grunnleggende-ferdigheter-lese ?g3D . FILTER(lang(?g3D) = "default") }
  OPTIONAL { ?lp u:grunnleggende-ferdigheter-regne ?g4N . FILTER(lang(?g4N) = "nob") }
  OPTIONAL { ?lp u:grunnleggende-ferdigheter-regne ?g4D . FILTER(lang(?g4D) = "default") }
  OPTIONAL { ?lp u:grunnleggende-ferdigheter-digitale ?g5N . FILTER(lang(?g5N) = "nob") }
  OPTIONAL { ?lp u:grunnleggende-ferdigheter-digitale ?g5D . FILTER(lang(?g5D) = "default") }
  OPTIONAL { ?lp u:tverrfaglige-temaer-folkehelse-og-livsmestring ?t1N . FILTER(lang(?t1N) = "nob") }
  OPTIONAL { ?lp u:tverrfaglige-temaer-folkehelse-og-livsmestring ?t1D . FILTER(lang(?t1D) = "default") }
  OPTIONAL { ?lp u:tverrfaglige-temaer-demokrati-og-medborgerskap ?t2N . FILTER(lang(?t2N) = "nob") }
  OPTIONAL { ?lp u:tverrfaglige-temaer-demokrati-og-medborgerskap ?t2D . FILTER(lang(?t2D) = "default") }
  OPTIONAL { ?lp u:tverrfaglige-temaer-baerekraftig-utvikling ?t3N . FILTER(lang(?t3N) = "nob") }
  OPTIONAL { ?lp u:tverrfaglige-temaer-baerekraftig-utvikling ?t3D . FILTER(lang(?t3D) = "default") }
  BIND(IF(EXISTS { ?kms u:kompetansemaal/u:tilknyttede-grunnleggende-ferdigheter d:GF1 }, STR(COALESCE(?g1N, ?g1D)), ?ingen) AS ?gf1)
  BIND(IF(EXISTS { ?kms u:kompetansemaal/u:tilknyttede-grunnleggende-ferdigheter d:GF2 }, STR(COALESCE(?g2N, ?g2D)), ?ingen) AS ?gf2)
  BIND(IF(EXISTS { ?kms u:kompetansemaal/u:tilknyttede-grunnleggende-ferdigheter d:GF3 }, STR(COALESCE(?g3N, ?g3D)), ?ingen) AS ?gf3)
  BIND(IF(EXISTS { ?kms u:kompetansemaal/u:tilknyttede-grunnleggende-ferdigheter d:GF4 }, STR(COALESCE(?g4N, ?g4D)), ?ingen) AS ?gf4)
  BIND(IF(EXISTS { ?kms u:kompetansemaal/u:tilknyttede-grunnleggende-ferdigheter d:GF5 }, STR(COALESCE(?g5N, ?g5D)), ?ingen) AS ?gf5)
  BIND(IF(EXISTS { ?kms u:kompetansemaal/u:tilknyttede-tverrfaglige-temaer d:TT1 }, STR(COALESCE(?t1N, ?t1D)), ?ingen) AS ?tt1)
  BIND(IF(EXISTS { ?kms u:kompetansemaal/u:tilknyttede-tverrfaglige-temaer d:TT2 }, STR(COALESCE(?t2N, ?t2D)), ?ingen) AS ?tt2)
  BIND(IF(EXISTS { ?kms u:kompetansemaal/u:tilknyttede-tverrfaglige-temaer d:TT3 }, STR(COALESCE(?t3N, ?t3D)), ?ingen) AS ?tt3)

  # Kjerneelementene i læreplanen.
  # OPTIONAL og ikke UNION: Jena evaluerer OPTIONAL med ?lp og ?kms allerede bundet, mens en UNION-gren
  # evalueres for seg (nedenfra og opp) og kan gi et kryssprodukt over hele databasen.
  OPTIONAL {
    ?lp u:kjerneelementer ?ke .
    ?ke u:kode ?keKode .
    OPTIONAL { ?ke udir:bokmaalTittel ?keTittel }
    OPTIONAL { ?ke u:beskrivelse ?bN . FILTER(lang(?bN) = "nob") }
    OPTIONAL { ?ke u:beskrivelse ?bD . FILTER(lang(?bD) = "default") }
    BIND(STR(COALESCE(?bN, ?bD)) AS ?keBeskrivelse)
  }

  # Kompetansemålene i settet. Et kompetansemålsett har alltid mål, så ?km bindes uten OPTIONAL, og alt
  # som hører til målet, er enkle OPTIONAL-blokker på toppnivå med ?km bundet. (En OPTIONAL rundt hele
  # målet, med BIND eller FILTER inni, fikk Jena til å evaluere blokken for alle mål i databasen.)
  ?kms u:kompetansemaal ?km .
  ?km u:kode ?kmKode .
  OPTIONAL { ?km udir:bokmaalTittel ?kmTittel }
  OPTIONAL { ?km u:rekkefoelge ?kmNr }
  OPTIONAL { ?km u:tilknyttede-kjerneelementer ?kmKe }

  # Forklaring av målet («didaktisk støtte»)
  OPTIONAL { ?km u:forklaring ?fN . FILTER(lang(?fN) = "nob") }
  OPTIONAL { ?km u:forklaring ?fD . FILTER(lang(?fD) = "default") }
  BIND(STR(COALESCE(?fN, ?fD)) AS ?kmForklaring)

  # Målene fra tidligere trinn som dette målet bygger på
  OPTIONAL { ?km u:bygger-paa ?forrige . ?forrige u:kode ?forrigeKode ; udir:bokmaalTittel ?forrigeTittel }

  # Grunnleggende ferdigheter og tverrfaglige temaer (tekstene står på læreplanen, se over)
  OPTIONAL { ?km u:tilknyttede-grunnleggende-ferdigheter ?gf .
             ?gf u:kode ?gfKode ; u:tittel ?gfTittel . FILTER(lang(?gfTittel) = "nob") }
  OPTIONAL { ?km u:tilknyttede-tverrfaglige-temaer ?tt .
             ?tt u:kode ?ttKode ; u:tittel ?ttTittel . FILTER(lang(?ttTittel) = "nob") }

  # Verbene i målet, med Udirs forklaring av verbet.
  # Globale verb (u:globalt-verb true) gjelder for alle læreplaner. Har læreplanen et eget, lokalt verb
  # med samme navn, overstyrer det det globale, også når kompetansemålet peker på det globale.
  # Egenskapene hentes på hvert av de to verbene før vi velger, i samme blokk som binder verbet. Et
  # oppslag i en egen OPTIONAL på en variabel som kan være ubundet, matcher ellers alle verb (eller alt i
  # databasen som har kode, tittel og beskrivelse).
  # Det lokale verbet slås opp i samme blokk, med læreplanen fra målets egen u:tilhoerer-laereplan, slik at
  # alt blokken bruker, er bundet i blokken.
  OPTIONAL { ?km u:tilknyttede-verb ?verbPekt ; u:tilhoerer-laereplan ?kmLp .
             ?verbPekt a u:verb_lk20 ; u:kode ?vpKode ; u:tittel ?vpT . FILTER(lang(?vpT) = "nob")
             OPTIONAL { ?verbPekt u:beskrivelse ?vpB . FILTER(lang(?vpB) = "nob") }
             # Samme navn = samme bokmålstittel (join på ?vpT, ikke FILTER, så Jena kan bruke indeksene).
             OPTIONAL { ?verbLokalt u:tittel ?vpT ; u:tilhoerer-laereplan ?kmLp ; u:globalt-verb false ;
                                    u:status <https://data.udir.no/kl06/v201906/status/status_publisert> ;
                                    u:kode ?vlKode .
                        OPTIONAL { ?verbLokalt u:beskrivelse ?vlB . FILTER(lang(?vlB) = "nob") } } }
  BIND(COALESCE(?verbLokalt, ?verbPekt) AS ?verb)
  BIND(IF(BOUND(?verbLokalt), ?vlKode, ?vpKode) AS ?verbKode)
  BIND(STR(?vpT) AS ?verbTittel)
  BIND(STR(IF(BOUND(?verbLokalt), ?vlB, ?vpB)) AS ?verbBeskrivelse)
}
```

## Peculiarities of the data

This applies to the Grep data in general, not just the sandbox.

- **Status** points to REST API addresses and not to PSI resources. Use the prefix `st:`:
  ```sparql
  SELECT ?status (COUNT(*) AS ?antall) WHERE {
    ?lp a u:laereplan_lk20 ; u:status ?status
  } GROUP BY ?status
  ```
  The status is `st:publisert` (published) or `st:utgaatt` (expired). Status says whether the record is in use in
  Grep, not whether it applies today. For that, use the periods under «Normalised data».
- **Validity on links** (from–to date for a relation) is in blank nodes behind generated properties with
  names such as `u:gyldighet-opplaeringsfag-ADI2Z01`. See the Grep wiki: [Blank nodes for validity information in
  reference objects](https://github.com/Utdanningsdirektoratet/Grep_SPARQL/wiki/engBlanke-noder-for-gyldighetsinformasjon-i-referanseobjekter).
  ```sparql
  SELECT ?fag ?gyldigTil WHERE {
    d:ADI2001 u:opplaeringsfag ?fag ; ?g ?b .
    ?b u:gyldig-til ?gyldigTil .
    FILTER(STRSTARTS(STR(?g), CONCAT(STR(u:), "gyldighet-opplaeringsfag-")))
  }
  ```
  When listing all properties, almost 13,000 of these appear. Filter them out with
  `FILTER(!CONTAINS(STR(?p), "gyldighet-"))`. Simpler: use `udir:gyldighet` (see «Normalised data»).
- **Dates and numbers** (`u:sist-endret`, `u:gyldig-fra`, `u:aarstimer`, …) are text strings in the dump and at Udir.
  Here they have been converted to the correct data types (see «Normalised data»).

## More about Grep and SPARQL

- [Collection of SPARQL queries (the Grep wiki)](https://github.com/Utdanningsdirektoratet/Grep_SPARQL/wiki/engSamling-av-SPARQL-sp%C3%B8rringer).
  Most of them also work here, with the same answers. Exception: queries that count or list everything in the graph
  give different numbers, because the ontology and the normalised and inferred data are included in the union here.
  Use `GRAPH <urn:graph:grep>` to get only the data. The query that forces `@sme` to `@nob` (xb10g54U) is rejected by
  the Fuseki version in the sandbox (5.3) because it binds the same variable twice. Udir's endpoint (Fuseki 6.2)
  accepts it.
- [The Grep_SPARQL wiki](https://github.com/Utdanningsdirektoratet/Grep_SPARQL/wiki/engHome)
