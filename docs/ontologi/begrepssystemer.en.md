# The ontology: concept schemes (SKOS)

Grep has several small code lists: subject types, teaching levels, subject categories, subject areas, languages and language
levels. In Grep they are ordinary resources with a title and a code. In the sandbox they are also **SKOS concepts**, organised
in five concept schemes.

[SKOS](https://www.w3.org/TR/skos-reference/) is the W3C standard for code lists, classifications and thesauri.
It gives fixed names to what such lists have in common: the concept, the name, the code and the place in the hierarchy. Tools
that know SKOS can then read the Grep code lists without knowing Grep. The linked classifications (STYRK-08, NUS,
ESCO) are also SKOS, so the same query pattern works everywhere.

## The five concept schemes

| Concept scheme | Grep class | Concepts | Used by |
|---|---|---|---|
| `udir:Fagtyper` | `u:Fagtype` | 10: common core subjects, optional subjects, common programme subjects … | `u:fagtype` on subject codes, teaching subjects and curricula |
| `udir:Opplaeringsnivaaer` | `u:Opplaeringsnivaa` | 3: primary and lower secondary school, upper secondary education, preparatory education for adults | `u:opplaeringsnivaa` |
| `udir:Fagkategorier` | `u:Fagkategori`, `u:Fagomraade` | 59: 8 subject categories with 51 subject areas below them | `u:fagomraade-referanser` on teaching subjects |
| `udir:Spraak` | `u:Spraak` | 10: Bokmål, Nynorsk, English, three Sámi languages, German, French, Italian and Spanish | `u:fastsatt-spraak` and `u:tilgjengelige-spraak` on curricula |
| `udir:Spraaknivaaer` | `u:Spraaknivaa` | 3: level I, II and III in foreign languages | `u:spraaknivaa` on subject codes |

**The concept schemes, with the number of concepts:**

```sparql
SELECT ?system ?navn (COUNT(?begrep) AS ?antall) WHERE {
  GRAPH <urn:graph:ontologi> { ?system a skos:ConceptScheme ; skos:prefLabel ?navn FILTER(LANG(?navn) = "nb") }
  ?begrep skos:inScheme ?system .
} GROUP BY ?system ?navn ORDER BY ?navn
```

`GRAPH` includes only Grep's own concept schemes. Without it, STYRK-08, NUS and ISCED 2011 are included too.

## What a concept has

The concepts are **the Grep resources themselves**. `d:fagtype_valgfag` is both a subject type in Grep and a concept in
`udir:Fagtyper`. No copies with new addresses have been made.

| SKOS property | Content | Comes from |
|---|---|---|
| `a skos:Concept` | The resource is a concept | the class |
| `skos:inScheme` | The concept scheme | the marker `udir:begrepssystem` on the class |
| `skos:prefLabel` | The name, in each language Grep has | `u:tittel` |
| `skos:notation` | The code | `u:kode` |
| `skos:broader` / `skos:narrower` | Broader and narrower concept | `u:fagkategori` on the subject area |
| `skos:topConceptOf` | The concept is at the top of the scheme | inferred |

Everything is made by rule R4, see [Inference](utledning.en.md#r4-skos-concepts). If a new subject type appears in Grep, it is
a concept the next night.

**The language codes have been converted.** Grep tags titles with `nob`, `nno`, `eng` and `sme`. The SKOS names have the usual
codes `nb`, `nn`, `en` and `se`, as other vocabularies use them. The title with the language `default` is not included,
because it is a copy of one of the others.

**Everything about one concept:**

```sparql
SELECT ?egenskap ?verdi WHERE {
  GRAPH <urn:graph:utledet> { d:fagtype_valgfag ?egenskap ?verdi }
}
```

**All the concepts in a scheme**, with the code and the name in Bokmål and Nynorsk:

```sparql
SELECT ?kode ?bokmaal ?nynorsk WHERE {
  ?b skos:inScheme udir:Fagtyper ; skos:notation ?kode .
  OPTIONAL { ?b skos:prefLabel ?bokmaal FILTER(LANG(?bokmaal) = "nb") }
  OPTIONAL { ?b skos:prefLabel ?nynorsk FILTER(LANG(?nynorsk) = "nn") }
} ORDER BY ?kode
```

Replace `udir:Fagtyper` with one of the other schemes.

## Subject categories and subject areas

This is the only scheme with two levels. The subject categories are top concepts, and each subject area has one
subject category above it:

```mermaid
flowchart TB
  ks(["udir:Fagkategorier"])
  ks --> a["Aesthetic subjects"]
  ks --> b["Science subjects"]
  ks --> c["… (8 in total)"]
  a --> a1["Dance"]
  a --> a2["Music"]
  a --> a3["…"]
```

**The whole hierarchy:**

```sparql
SELECT ?kategori ?omraade WHERE {
  ?k skos:topConceptOf udir:Fagkategorier ; skos:prefLabel ?kategori ; skos:narrower ?o .
  ?o skos:prefLabel ?omraade .
  FILTER(LANG(?kategori) = "nb" && LANG(?omraade) = "nb")
} ORDER BY ?kategori ?omraade
```

The hierarchy comes from the Grep property `u:fagkategori`, which the ontology says is a `skos:broader`. Only
subject areas have it, all 51.

**Teaching subjects per subject category.** The teaching subjects point to subject areas. If you go one step up with
`skos:broader`, you get the category:

```sparql
SELECT ?kategori (COUNT(DISTINCT ?fag) AS ?antall) WHERE {
  ?fag a u:Opplaeringsfag ; u:fagomraade-referanser/skos:broader ?k .
  ?k skos:prefLabel ?kategori FILTER(LANG(?kategori) = "nb")
} GROUP BY ?kategori ORDER BY DESC(?antall)
```

## Subject types and teaching levels

Subject type and teaching level are two separate schemes without a hierarchy. A subject type is not a narrower concept of a
teaching level. That optional subjects are used in primary and lower secondary school is stated in the Grep data as
`u:opplaeringsnivaa` on the subject type, and it has not been turned into SKOS.

**Subject codes per subject type:**

```sparql
SELECT ?fagtype (COUNT(?fk) AS ?antall) WHERE {
  ?fk a u:Fagkode ; u:fagtype ?t .
  ?t skos:prefLabel ?fagtype FILTER(LANG(?fagtype) = "nb")
} GROUP BY ?fagtype ORDER BY DESC(?antall)
```

**Which subject types belong to which level?**

```sparql
SELECT ?nivaa ?fagtype WHERE {
  ?t skos:inScheme udir:Fagtyper ; skos:prefLabel ?fagtype ; u:opplaeringsnivaa ?n .
  ?n skos:prefLabel ?nivaa .
  FILTER(LANG(?fagtype) = "nb" && LANG(?nivaa) = "nb")
} ORDER BY ?nivaa ?fagtype
```

## Languages and the EU language table

The languages in Grep are the same as in the
[EU language table](http://publications.europa.eu/resource/authority/language), which is based on ISO 639. Each language
therefore has `skos:exactMatch` to the EU table (rule R5):

```sparql
SELECT ?kode ?navn ?eu WHERE {
  ?s skos:inScheme udir:Spraak ; skos:notation ?kode ; skos:prefLabel ?navn ; skos:exactMatch ?eu .
  FILTER(LANG(?navn) = "nb")
} ORDER BY ?kode
```

`skos:exactMatch` means that the two concepts can be used interchangeably. It is the strongest of the links in SKOS,
see [the relations](../koblinger/oversikt.en.md#the-relations) under Linked knowledge graphs. The EU table itself is not
in the sandbox. The addresses are there, so that Grep can be combined with other data that uses the EU standard,
for example datasets on data.norge.no and data.europa.eu.

**Curricula per language of adoption**, queried with the EU address and Dublin Core:

```sparql
SELECT ?spraak (COUNT(?lp) AS ?antall) WHERE {
  ?lp a udir:Laereplan ; dcterms:language ?s .
  ?s skos:exactMatch ?eu ; skos:prefLabel ?spraak .
  FILTER(LANG(?spraak) = "nb")
} GROUP BY ?spraak ORDER BY DESC(?antall)
```

**Curricula that are available in Northern Sámi:**

```sparql
SELECT ?kode WHERE {
  ?lp u:tilgjengelige-spraak/skos:exactMatch <http://publications.europa.eu/resource/authority/language/SME> ;
      u:kode ?kode .
} ORDER BY ?kode
```

## Language levels and CEFR

Level I, II and III in foreign languages correspond to the levels A1, A2 and B1 in the Common European Framework of
Reference for Languages (CEFR). Grep has the CEFR level as text in `u:cefr`:

```sparql
SELECT ?kode ?navn ?cefr WHERE {
  ?n skos:inScheme udir:Spraaknivaaer ; skos:notation ?kode ; skos:prefLabel ?navn ; u:cefr ?cefr .
  FILTER(LANG(?navn) = "nb")
} ORDER BY ?kode
```

The CEFR levels are not linked any further. CEFR has no official vocabulary with fixed addresses yet, and
the sandbox does not make its own concepts for something that belongs to the Council of Europe. The link can be added when an
official vocabulary exists.

## Why not all the code lists?

Grep has more code lists than these, for example examination forms, draw systems and expressions of assessment. They have
not been turned into SKOS yet. The `udir:` layer is built step by step, and each step is clarified with the subject
specialist. A new code list only requires a new concept scheme and one marker in `ontologi/udir.ttl`:

```turtle
udir:Eksamensformer a skos:ConceptScheme ; skos:prefLabel "Eksamensformer"@nb .
u:Eksamensform udir:begrepssystem udir:Eksamensformer .
```

Rule R4 does the rest the next night.
