# ESCO: occupations and skills

**ESCO** (European Skills, Competences, Qualifications and Occupations) is the European Commission's classification of
occupations and skills. It describes each occupation with a name and a definition, and says which skills and which
knowledge the occupation requires. ESCO is used, among other things, in Europass and in the European job portal EURES, and is
translated into Norwegian.

STYRK-08 says which *group* an occupation belongs to. ESCO goes one level deeper: under the group motor vehicle mechanics
there are ten occupations, from tyre fitter to service workshop manager, each with its own skills. It is ESCO that makes it
possible to compare a curriculum with what working life asks for.

The sandbox has an **extract** of ESCO v1.2.1, in Bokmål. The names in the queries below are therefore Norwegian. See the
[overview](oversikt.en.md) for the whole picture.

## How it fits together

```mermaid
flowchart LR
  po["Programme area"] -- "udir:yrkesklassifisering" --> styrk["STYRK-08<br/>7231 Bilmekanikere"]
  styrk -- "skos:exactMatch" --> isco["ISCO-08<br/>C7231"]
  yrke["ESCO occupation<br/>7231.7 dekkmontør (tyre fitter)"] -- "skos:broader" --> isco
  f["ESCO skill<br/>balansere dekk (balance tyres)"] -- "esco:isEssentialSkillFor" --> yrke
  f -- "skos:broader" --> g["Skill group<br/>måling av fysiske egenskaper"]
```

## The occupations

The sandbox has all the ESCO occupations under the ISCO groups the programme areas are linked to: 727 occupations under 105
groups. The occupations have ESCO's own addresses.

```turtle
<http://data.europa.eu/esco/occupation/…> a skos:Concept, esco:Occupation ;
    skos:inScheme <http://data.europa.eu/esco/concept-scheme/occupations> ;
    skos:notation "7231.8" ;
    skos:prefLabel "servicetekniker, bil"@nb ;
    skos:definition "Serviceteknikere, bil utfører grunnleggende oppgaver, for eksempel å skifte olje …"@nb ;
    skos:broader <http://data.europa.eu/esco/isco/C7231> ;
    dcterms:source <https://esco.ec.europa.eu> .
```

| Property | Content |
|---|---|
| `skos:notation` | The ESCO code: the ISCO code, a full stop and a serial number |
| `skos:prefLabel` | The name in Bokmål |
| `skos:definition` | The description of the occupation, in Bokmål |
| `skos:broader` | The ISCO group, or the occupation above |

**The occupations have levels of their own.** Most are directly under an ISCO group (`7411.1` electrician). Some are
specialisations of another occupation (`7411.1.1` building electrician, «installasjonselektriker»), and then `skos:broader` points to the occupation
above. So use `skos:broader+` when you want all the occupations under a group.

**The ESCO occupations of a programme area:**

```sparql
SELECT ?kode ?yrke ?beskrivelse WHERE {
  d:TPBMK3---- udir:yrkesklassifisering/skos:exactMatch ?isco .
  ?y skos:broader+ ?isco ; a esco:Occupation ;
     skos:notation ?kode ; skos:prefLabel ?yrke ; skos:definition ?beskrivelse .
} ORDER BY ?kode
```

**Search for an occupation by name:**

```sparql
SELECT ?kode ?yrke WHERE {
  ?y a esco:Occupation ; skos:notation ?kode ; skos:prefLabel ?yrke .
  FILTER(CONTAINS(LCASE(?yrke), "elektriker"))
} ORDER BY ?kode
```

The full-text index in the sandbox only covers the titles in Grep, so `CONTAINS` is used here.

**Which programme areas lead to an ESCO occupation?** The other way, from the occupation to the education:

```sparql
SELECT ?kode ?programomraade WHERE {
  ?y skos:prefLabel "installasjonselektriker"@nb ; skos:broader+ ?isco .
  ?p udir:yrkesklassifisering/skos:exactMatch ?isco ; u:kode ?kode ; u:tittel ?programomraade ;
     u:status st:publisert .
  FILTER(LANG(?programomraade) = "default")
} ORDER BY ?kode
```

The link goes via the group. The answer is therefore the programme areas that lead to the *occupational group* the occupation belongs to, and
not necessarily to exactly this occupation.

Two things are missing:

- **ISCO 7549** (other craft and related workers) has no ESCO occupations. The programme areas linked to it, including
  florist, therefore have no occupations and no occupational skills.
- **One occupation**, wind turbine technician, has no skills in ESCO v1.2.1.

## The skills

ESCO uses «skill» about two things, and distinguishes them with `esco:skillType`:

| Type | Means | Example | Number |
|---|---|---|---|
| skill | something you can do | *balance tyres* | 5,082 |
| knowledge | something you know | *hybrid vehicle architecture* | 1,520 |

In addition, `esco:skillReuseLevel` says how widely the skill is used:

| Reuse level | Means | Number |
|---|---|---|
| occupation-specific | used in one or a few occupations | 935 |
| sector-specific | used within one sector | 3,540 |
| cross-sector | used in several sectors | 2,007 |
| transversal | used in almost all occupations, for example *resolve conflicts* | 120 |

The sandbox has 6,606 skills: all those linked to the 727 occupations, and all 120 transversal ones, including those
not linked to any occupation. The language skills are not included. Four skills about digital competence have
neither a type nor a reuse level in ESCO and are therefore missing from the tables above.

```turtle
<http://data.europa.eu/esco/skill/…> a skos:Concept, esco:Skill ;
    skos:prefLabel "balansere dekk"@nb ;
    skos:definition "Måle statisk og dynamisk balanse i dekk ved hjelp av følere …"@nb ;
    skos:broader <http://data.europa.eu/esco/skill/…> ;          # ferdighetsgruppen
    esco:skillType <http://data.europa.eu/esco/skill-type/skill> ;
    esco:skillReuseLevel <http://data.europa.eu/esco/skill-reuse-level/sector-specific> ;
    esco:isEssentialSkillFor <http://data.europa.eu/esco/occupation/…> .
```

| Property | Content |
|---|---|
| `skos:prefLabel` | The name in Bokmål |
| `skos:altLabel` | Other names for the same skill |
| `skos:definition` | The description |
| `esco:skillType` | Skill or knowledge |
| `esco:skillReuseLevel` | The reuse level |
| `skos:broader` | The skill group, a broader skill or a field of education in ISCED-F |
| `esco:isEssentialSkillFor` | Occupations where the skill is essential |
| `esco:isOptionalSkillFor` | Occupations where the skill is optional |

The types and levels are separate resources with Norwegian names, so you can show them with `skos:prefLabel`.

**Number of skills per type and reuse level:**

```sparql
SELECT ?type ?gjenbruk (COUNT(?f) AS ?antall) WHERE {
  ?f a esco:Skill ; esco:skillType/skos:prefLabel ?type ; esco:skillReuseLevel/skos:prefLabel ?gjenbruk .
} GROUP BY ?type ?gjenbruk ORDER BY ?type DESC(?antall)
```

## From skill to occupation

The link goes **from the skill to the occupation**, as ESCO has it:

| Relation | Means | Number |
|---|---|---|
| `esco:isEssentialSkillFor` | the occupation requires the skill | 13,848 |
| `esco:isOptionalSkillFor` | the skill may be relevant, depending on employer and specialisation | 12,802 |

An occupation has on average 19 essential skills. Therefore start the query from the skill, or write
the triple with the skill first.

**The skills of one occupation** (here vehicle maintenance attendant, «servicetekniker, bil»), with the type and whether they are essential:

```sparql
SELECT ?krav ?type ?ferdighet WHERE {
  ?y skos:prefLabel "servicetekniker, bil"@nb .
  ?f ?r ?y ; skos:prefLabel ?ferdighet ; esco:skillType/skos:prefLabel ?type .
  VALUES (?r ?krav) { (esco:isEssentialSkillFor "essensiell") (esco:isOptionalSkillFor "valgfri") }
} ORDER BY ?krav ?type ?ferdighet
```

**The skills most occupations require:**

```sparql
SELECT ?ferdighet (COUNT(DISTINCT ?y) AS ?yrker) WHERE {
  ?f esco:isEssentialSkillFor ?y ; skos:prefLabel ?ferdighet .
} GROUP BY ?ferdighet ORDER BY DESC(?yrker) LIMIT 15
```

The numbers apply to the occupations in the sandbox, that is the occupations vocational training leads to, and not the whole of ESCO.

**What do two occupations have in common?**

```sparql
SELECT ?ferdighet WHERE {
  ?a skos:prefLabel "servicetekniker, bil"@nb .
  ?b skos:prefLabel "kjøretøytekniker"@nb .
  ?f esco:isEssentialSkillFor ?a , ?b ; skos:prefLabel ?ferdighet .
} ORDER BY ?ferdighet
```

**The skill profile of a programme area.** The essential skills for the occupations the programme area leads to,
with how many of the occupations require them:

```sparql
SELECT ?ferdighet ?type (COUNT(DISTINCT ?y) AS ?yrker) WHERE {
  d:TPBMK3---- udir:yrkesklassifisering/skos:exactMatch ?isco .
  ?y skos:broader+ ?isco .
  ?f esco:isEssentialSkillFor ?y ; skos:prefLabel ?ferdighet ; esco:skillType/skos:prefLabel ?type .
} GROUP BY ?ferdighet ?type ORDER BY DESC(?yrker) ?ferdighet
```

## The skill hierarchy

The skills are organised in groups with `skos:broader`, at several levels. At the top there are three groups: *skills*,
*knowledge* and *transversal skills and competences*. The groups are `skos:Concept`, but not `esco:Skill`.

**The way up from a skill:**

```sparql
SELECT DISTINCT ?gruppe WHERE {
  ?f skos:prefLabel "balansere dekk"@nb ; skos:broader+ ?g .
  ?g skos:prefLabel ?gruppe .
}
```

**The transversal skills**, grouped:

```sparql
SELECT ?gruppe ?ferdighet WHERE {
  ?f a esco:Skill ; skos:prefLabel ?ferdighet ; skos:broader ?g ;
     esco:skillReuseLevel <http://data.europa.eu/esco/skill-reuse-level/transversal> .
  ?g skos:prefLabel ?gruppe .
} ORDER BY ?gruppe ?ferdighet
```

The transversal skills are similar to what the curriculum framework calls basic skills and interdisciplinary
topics: communicating, working with numbers, taking care of health and the environment, exercising citizenship. They are therefore candidates
for all competence aims, see [Competence aims and ESCO skills](km-esco.en.md).

**Knowledge and fields of education.** The knowledge skills are organised under the fields of education in ISCED-F 2013, the same fields
that the NUS codes point to. Number of knowledge skills per field of education:

```sparql
SELECT ?fagfelt (COUNT(?f) AS ?antall) WHERE {
  ?f a esco:Skill ; skos:broader ?i .
  FILTER(STRSTARTS(STR(?i), STR(iscedf:)))
  ?i skos:prefLabel ?fagfelt .
} GROUP BY ?fagfelt ORDER BY DESC(?antall)
```

This gives a way from the education to the knowledge in the field, without going via the occupation. See
[Education: NUS and ISCED](nus.en.md#from-education-to-knowledge).

## What is not included

| Not included | Note |
|---|---|
| Occupations outside vocational training | Only the occupations under the ISCO groups the programme areas are linked to |
| Skills that do not belong to these occupations | Except the transversal ones, which are all included |
| The language skills | Removed from the transversal ones |
| Languages other than Bokmål | ESCO tags Norwegian with `no`. It is Bokmål, and the sandbox tags it `nb`. |
| Other names for the occupations (`skos:altLabel`) | Only the skills have them |
| The qualifications in ESCO | Not loaded |
| Names of the ISCO groups | Use the name of the STYRK group, see [STYRK-08](styrk.en.md#isco-08-the-bridge-to-europe) |

## Maintenance

ESCO has no open SPARQL endpoint. The occupations are fetched from the ESCO API with `scripts/lag-esco-ttl.py`.
The skills are fetched from the downloaded classification with `scripts/lag-esco-ferdigheter-ttl.py`. Both
are run by hand, and the result is in `ontologi/koblinger/esco-yrker.ttl` and `esco-ferdigheter.ttl`.

The skills file has one triple per line and is sorted, so that the changes between two ESCO versions can
be read straight from the history in the repository. The nightly job reports a deviation when ESCO has published a newer
version than the one the sandbox uses.

## Terms of use

> **This service uses the ESCO classification of the European Commission.** The sandbox has a *modified* version of
> ESCO: only an extract (the occupations under the ISCO groups the programme areas are linked to, and their skills), and the
> language code has been changed from `no` to `nb`. The links from Grep to ESCO are the sandbox's own and not part of ESCO.
> The European Commission does not guarantee that ESCO, or the translations in ESCO, are correct, up to date or complete. Terms:
> [ESCO, Download](https://esco.ec.europa.eu/en/use-esco/download) (Commission Decision 2011/833/EU on
> reuse).
