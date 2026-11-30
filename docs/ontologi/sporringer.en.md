# The ontology: using it in queries

The ontology is data in the same endpoint as the Grep data. You can therefore use it in two ways: **query it**
to find out what exists and what it means, and **query with it**, so that the queries against the data become
shorter, readable and independent of revision.

The examples assume the prefixes in the [user guide](../bruk.en.md#prefixes). The SPARQL workbench adds them
itself when Sandkassen (the sandbox) is selected.

| Recipe | Uses |
|---|---|
| [Looking up what something means](#looking-up-what-something-means) | names and explanations |
| [Finding the right property](#finding-the-right-property) | search in names and explanations, domain and range |
| [Readable names in the answer](#readable-names-in-the-answer) | `rdfs:label` added to types and properties |
| [Querying across the revisions](#querying-across-the-revisions) | the superordinate concepts and `udir:revisjon` |
| [Using known vocabularies](#using-known-vocabularies) | Dublin Core, schema.org and SKOS |
| [Checking the data against the ontology](#checking-the-data-against-the-ontology) | domain, range and markers |
| [Writing queries that also work at Udir](#writing-queries-that-also-work-at-udir) | the lower-case types |

## Where the ontology is in the query

Queries without `GRAPH` see all the graphs together. The ontology, the data and what is inferred are then in the same graph, and you
can mix them freely. Use `GRAPH` when you want to say where something should be fetched from:

| Want | Write |
|---|---|
| Only the definitions (classes, properties, names) | `GRAPH <urn:graph:ontologi> { … }` |
| Only the Grep data, as it is at Udir | `GRAPH <urn:graph:grep> { … }` |
| Only what is inferred from the ontology | `GRAPH <urn:graph:utledet> { … }` |
| Everything together | no `GRAPH` |

You can see where a triple comes from by asking for the graph. Here are the types of one competence aim:

```sparql
SELECT ?graf ?type WHERE {
  GRAPH ?graf { d:KM8644 a ?type }
} ORDER BY ?graf
```

The lower-case type is in `urn:graph:grep`. The class and the superordinate concept are in `urn:graph:utledet`.

## Looking up what something means

Everything the ontology says about a class or property:

```sparql
SELECT ?egenskap ?verdi WHERE {
  GRAPH <urn:graph:ontologi> { u:bygger-paa ?egenskap ?verdi }
}
```

The answer gives the type, the names, the explanations, the domain and the range. The range is shown as an anonymous node when
it is a union. `DESCRIBE` includes the content of the union:

```sparql
DESCRIBE u:bygger-paa
```

Only the name and explanation in Bokmål, for several at once (change `"nb"` to `"en"` for English):

```sparql
SELECT ?term ?navn ?forklaring WHERE {
  VALUES ?term { u:Opplaeringsfag u:Kompetansemaalsett_lk20 u:tilknyttede-kjerneelementer udir:Gyldighet }
  GRAPH <urn:graph:ontologi> {
    ?term rdfs:label ?navn ; rdfs:comment ?forklaring .
    FILTER(LANG(?navn) = "nb" && LANG(?forklaring) = "nb")
  }
}
```

## Finding the right property

Grep has 172 properties, and the names cannot always be guessed. Three ways to find the one you need:

**Search in names and explanations.** Everything about external candidates (privatister):

```sparql
SELECT ?term ?navn ?forklaring WHERE {
  GRAPH <urn:graph:ontologi> {
    ?term rdfs:label ?navn ; rdfs:comment ?forklaring .
    FILTER(LANG(?navn) = "nb" && LANG(?forklaring) = "nb")
    FILTER(CONTAINS(LCASE(CONCAT(?navn, " ", ?forklaring)), "privatist"))
  }
} ORDER BY ?term
```

**Ask what a class can have.** The properties of a subject code, with what they point to:

```sparql
SELECT ?egenskap ?navn ?rekkevidde WHERE {
  GRAPH <urn:graph:ontologi> {
    ?egenskap rdfs:domain ?d .
    ?d (owl:unionOf/rdf:rest*/rdf:first)? u:Fagkode .
    OPTIONAL { ?egenskap rdfs:label ?navn FILTER(LANG(?navn) = "nb") }
    OPTIONAL {
      ?egenskap rdfs:range ?r .
      ?r (owl:unionOf/rdf:rest*/rdf:first)? ?rekkevidde .
      FILTER(isIRI(?rekkevidde))
    }
  }
} ORDER BY ?egenskap ?rekkevidde
```

The path `(owl:unionOf/rdf:rest*/rdf:first)?` matches both a single class and the classes in a union. The general
properties (`u:tittel`, `u:kode` …) have no domain and are not included.

**Ask what points to a class.** What refers to a core element?

```sparql
SELECT ?fra ?egenskap WHERE {
  GRAPH <urn:graph:ontologi> {
    ?egenskap rdfs:range ?r ; rdfs:domain ?d .
    ?r (owl:unionOf/rdf:rest*/rdf:first)? u:Kjerneelement_lk20 .
    ?d (owl:unionOf/rdf:rest*/rdf:first)? ?fra .
    FILTER(isIRI(?fra))
  }
} ORDER BY ?fra ?egenskap
```

**See what the data actually does.** The ontology says what is possible. The data says what is used. The properties
that connect teaching subjects and LK20 curricula, with names from the ontology:

```sparql
SELECT ?egenskap ?navn (COUNT(*) AS ?antall) WHERE {
  GRAPH <urn:graph:grep> {
    ?a a u:opplaeringsfag ; ?egenskap ?b .
    ?b a u:laereplan_lk20 .
  }
  OPTIONAL { GRAPH <urn:graph:ontologi> { ?egenskap rdfs:label ?navn FILTER(LANG(?navn) = "nb") } }
} GROUP BY ?egenskap ?navn ORDER BY DESC(?antall)
```

Swap the two types to find the way between other classes.

## Readable names in the answer

Add `rdfs:label` from the ontology, and the answer shows names and not addresses.

**The types in the data, with names:**

```sparql
SELECT ?navn (COUNT(?s) AS ?antall) WHERE {
  GRAPH <urn:graph:grep> { ?s a ?type }
  GRAPH <urn:graph:ontologi> {
    ?klasse owl:equivalentClass ?type ; rdfs:label ?navn .
    FILTER(LANG(?navn) = "nb")
  }
} GROUP BY ?navn ORDER BY DESC(?antall)
```

The type in the data has a lower-case initial and no name. The name is on the class, and `owl:equivalentClass` is
the bridge between them.

**A resource, explained.** Everything Grep has about the curriculum for Norwegian, with the names of the properties:

```sparql
SELECT ?navn ?verdi WHERE {
  GRAPH <urn:graph:grep> { d:NOR01-08 ?egenskap ?verdi }
  GRAPH <urn:graph:ontologi> { ?egenskap rdfs:label ?navn FILTER(LANG(?navn) = "nb") }
  FILTER(!isLiteral(?verdi) || LANG(?verdi) IN ("", "default"))
} ORDER BY ?navn
```

The last filter includes resources, values without a language and texts in the language of adoption, and skips
the translations. Change `"nb"` to `"en"` for English names.

## Querying across the revisions

Without the ontology you have to mention both versions of a type every time:

```sparql
SELECT (COUNT(?lp) AS ?antall) WHERE {
  VALUES ?type { u:laereplan u:laereplan_lk20 }
  ?lp a ?type
}
```

With the superordinate concept, one is enough:

```sparql
SELECT (COUNT(?lp) AS ?antall) WHERE { ?lp a udir:Laereplan }
```

The superordinate concepts are `udir:Laereplan`, `udir:Kompetansemaal` and `udir:Kompetansemaalsett`. See
[Superordinate concepts](klasser-og-egenskaper.en.md#superordinate-concepts).

**Distinguishing by revision.** `udir:revisjon` says which revision a resource belongs to. Published curricula per
revision:

```sparql
SELECT ?revisjon (COUNT(?lp) AS ?antall) WHERE {
  ?lp a udir:Laereplan ; udir:revisjon ?r ; u:status st:publisert .
  ?r rdfs:label ?revisjon FILTER(LANG(?revisjon) = "nb")
} GROUP BY ?revisjon
```

**Everything that belongs to a revision**, regardless of class:

```sparql
SELECT ?navn (COUNT(?s) AS ?antall) WHERE {
  ?s udir:revisjon udir:LK20 ; a ?klasse .
  GRAPH <urn:graph:ontologi> {
    ?klasse udir:gjelderRevisjon udir:LK20 ; rdfs:label ?navn .
    FILTER(LANG(?navn) = "nb")
  }
} GROUP BY ?navn ORDER BY DESC(?antall)
```

**Search in both revisions at once.** Competence aims about source criticism (kildekritikk), with the revision they belong to:

```sparql
SELECT ?revisjon ?kode ?tekst WHERE {
  (?km ?score) text:query (udir:bokmaalTittel "kildekritikk" 20) .
  ?km a udir:Kompetansemaal ; udir:revisjon/skos:notation ?revisjon ;
      u:kode ?kode ; udir:bokmaalTittel ?tekst .
} ORDER BY ?revisjon ?kode
```

**Following the class hierarchy yourself.** The inference is done in advance, but you can also walk the hierarchy when
the query runs. All classes and types under a superordinate concept:

```sparql
SELECT ?klasse WHERE {
  GRAPH <urn:graph:ontologi> { ?klasse rdfs:subClassOf+ udir:Kompetansemaal }
}
```

## Using known vocabularies

Some Grep properties are subproperties of properties in vocabularies that many tools know. The values then exist
under both names:

| Grep | Known vocabulary |
|---|---|
| `u:erstatter` / `u:erstattes-av` | `dcterms:replaces` / `dcterms:isReplacedBy` |
| `u:tilhoerer-laereplan` | `dcterms:isPartOf` |
| `u:fastsatt-dato` | `dcterms:dateAccepted` |
| `u:fastsatt-spraak` | `dcterms:language` |
| `udir:gyldigFra` / `udir:gyldigTil` | `schema:validFrom` / `schema:validThrough` |
| `u:fagkategori` | `skos:broader` |

The table is also in the ontology:

```sparql
SELECT ?egenskap ?kjent WHERE {
  GRAPH <urn:graph:ontologi> { ?egenskap rdfs:subPropertyOf ?kjent }
} ORDER BY ?kjent
```

A query written only with Dublin Core, without a single Grep name. It gives all the curricula that the curriculum for
Norwegian has replaced, the whole chain backwards:

```sparql
SELECT ?tidligere WHERE {
  d:NOR01-08 dcterms:replaces+ ?tidligere .
}
```

The chain crosses the revision boundary, from LK20 (NOR01-06) back to the first LK06 curriculum (NOR1-01).

The benefit is greatest when Grep is to be used together with other data, or by a tool that does not know Grep.
The code lists that have been turned into SKOS are under [Concept schemes](begrepssystemer.en.md).

## Checking the data against the ontology

The sandbox does not enforce the ontology. Nothing stops a triple that violates it. In return, you can
ask for the violations. The ontology then becomes a quality check of the data, and the data a check of
the ontology.

**Properties used in the data but missing in the ontology:**

```sparql
# forventer tomt
SELECT ?egenskap (COUNT(*) AS ?antall) WHERE {
  GRAPH <urn:graph:grep> { ?s ?egenskap ?o }
  FILTER(?egenskap != rdf:type && !CONTAINS(STR(?egenskap), "gyldighet-"))
  FILTER NOT EXISTS { GRAPH <urn:graph:ontologi> { ?egenskap a ?slag } }
} GROUP BY ?egenskap ORDER BY DESC(?antall)
```

The answer should be empty. If rows appear, Grep has started using a new property, and it should be added to
`ontologi/grep.ttl`. The filter removes the generated validity properties, see «Peculiarities of the data» in the
[user guide](../bruk.en.md#peculiarities-of-the-data).

**Properties in the ontology that are not used:**

```sparql
# forventer tomt
SELECT ?egenskap WHERE {
  GRAPH <urn:graph:ontologi> {
    ?egenskap a ?slag .
    VALUES ?slag { owl:ObjectProperty owl:DatatypeProperty }
  }
  FILTER NOT EXISTS { ?s ?egenskap ?o }
} ORDER BY ?egenskap
```

Here too the answer should be empty. A property that is no longer used is removed from the ontology.

**Values that violate the range.** For each object property with a range: are there values of another
type?

```sparql
# forventer tomt
SELECT ?egenskap ?typen (COUNT(*) AS ?antall) WHERE {
  GRAPH <urn:graph:ontologi> { ?egenskap a owl:ObjectProperty ; rdfs:range ?r }
  GRAPH <urn:graph:grep> { ?s ?egenskap ?o . ?o a ?typen }
  FILTER NOT EXISTS {
    GRAPH <urn:graph:ontologi> {
      ?typen rdfs:subClassOf ?klasse .
      ?r (owl:unionOf/rdf:rest*/rdf:first)? ?klasse .
    }
  }
} GROUP BY ?egenskap ?typen ORDER BY DESC(?antall)
```

The answer is empty, and that is how it should be: the range follows the data. If rows appear one day, Grep has
started using a property in a new way. Replace `rdfs:range` with `rdfs:domain`, and `?o a ?typen` with
`?s a ?typen`, to check the domain in the same way. The query takes 10–15 seconds.

**Resources that point to themselves** with a property marked as irreflexive:

```sparql
# forventer tomt
SELECT ?egenskap ?s WHERE {
  GRAPH <urn:graph:ontologi> { ?egenskap a owl:IrreflexiveProperty }
  ?s ?egenskap ?s .
}
```

**Links without a counterpart** for properties marked as inverse (`owl:inverseOf`):

```sparql
# forventer tomt
SELECT ?egenskap (COUNT(*) AS ?antall) WHERE {
  GRAPH <urn:graph:ontologi> { ?egenskap owl:inverseOf ?motsatt }
  GRAPH <urn:graph:grep> { ?s ?egenskap ?o }
  FILTER NOT EXISTS { GRAPH <urn:graph:grep> { ?o ?motsatt ?s } }
} GROUP BY ?egenskap
```

If rows appear, Grep has a link in only one direction. The query takes less than a second.

**Resources with two revisions.** No resource should belong to both LK06 and LK20:

```sparql
# forventer tomt
SELECT ?s WHERE {
  ?s udir:revisjon udir:LK06 , udir:LK20 .
}
```

The pattern is the same in all the checks: get the rule from the ontology, and look for data that breaks it. The
nightly load runs some of these checks itself and reports deviations, among them properties missing in the
ontology, types without a class and links without a counterpart. See
[Operations and setup](../../README.en.md#nightly-loading).

**Types in the data without a class in the ontology:**

```sparql
# forventer tomt
SELECT ?type (COUNT(?s) AS ?antall) WHERE {
  { SELECT DISTINCT ?type WHERE { GRAPH <urn:graph:grep> { ?x a ?type } } }
  FILTER NOT EXISTS { GRAPH <urn:graph:ontologi> { ?type rdfs:subClassOf ?klasse } }
  GRAPH <urn:graph:grep> { ?s a ?type }
} GROUP BY ?type
```

If rows appear, Grep has got a new type, for example a new curriculum type. It needs a class and a
type link in `ontologi/grep.ttl`, and perhaps a superordinate concept and a revision in `udir.ttl`.

## Writing queries that also work at Udir

The ontology, the `udir:` layer and what is inferred exist only in the sandbox. If a query is to run against Udir's
endpoint too, this applies:

| In the sandbox | At Udir |
|---|---|
| `?s a u:Kompetansemaal_lk20` (capital initial) | `?s a u:kompetansemaal_lk20` (lower case) |
| `?s a udir:Kompetansemaal` | `VALUES ?t { u:kompetansemaal u:kompetansemaal_lk20 } ?s a ?t` |
| `udir:revisjon` | choose the type with or without `_lk20` |
| `dcterms:isPartOf`, `dcterms:replaces` … | `u:tilhoerer-laereplan`, `u:erstatter` … |
| `rdfs:label` on classes and properties | does not exist |
| `udir:gyldighet`, `udir:bokmaalTittel` … | see «Peculiarities of the data» in the [user guide](../bruk.en.md#peculiarities-of-the-data) |

The lower-case types and the properties in `u:` work in both places. A query that only uses them, and
that does not count everything in the graph, gives the same answer in the sandbox and at Udir.
