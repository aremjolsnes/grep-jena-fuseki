# Competence aims and ESCO skills

A competence aim says what the apprentice should be able to do. An ESCO skill says what an occupation requires. If you link the two,
you can ask about things neither source answers on its own: which of the occupation's skills the curriculum covers, which
it does not cover, and which competence aims have no counterpart in ESCO.

The sandbox has such links for **all 223 current Vg3 curricula** that have an occupation link: 23,940
links from 5,367 competence aims to 3,567 ESCO skills.

> **This is an experiment.** There is no official link between Norwegian curricula and ESCO. The links
> have been proposed by a language model, and most of them have not been assessed by a human. They are the sandbox's own, and not
> part of ESCO or Grep.

Read [ESCO: occupations and skills](esco.en.md) first if ESCO is new to you.

## The relations

The links use the SKOS relations for links between vocabularies. The relation is read **from the competence aim**:

| Relation | Means | Example | Number |
|---|---|---|---|
| `skos:closeMatch` | the aim and the skill are about the same | KM8647 (low-voltage systems) ↔ *repair vehicle electrical systems* | 207 |
| `skos:narrowMatch` | the skill is narrower: part of the aim | KM8640 (wheel equipment) ↔ *balance tyres* | 9,721 |
| `skos:broadMatch` | the skill is broader than the aim | KM10083 (brakes) ↔ *carry out repair of vehicles* | 427 |
| `skos:relatedMatch` | related, but not part of the aim | KM8644 (drivetrains) ↔ *hybrid vehicle architecture* | 13,585 |

Competence aims are usually broader than ESCO skills. That is why `narrowMatch` is the most common of the three that
say the skill is actually part of the aim, and `closeMatch` is rare.

**Choose the relation according to the question.** If you ask what the curriculum *covers*, use `closeMatch` and `narrowMatch`,
and perhaps `broadMatch`. `relatedMatch` is more than half of the links and only says that the two have something to do with
each other. If you include it, you get many hits that do not mean the skill is learnt.

```sparql
SELECT ?relasjon ?ferdighet ?type WHERE {
  d:KM8640 ?r ?f .
  ?f a esco:Skill ; skos:prefLabel ?ferdighet ; esco:skillType/skos:prefLabel ?type .
  VALUES ?r { skos:closeMatch skos:narrowMatch skos:broadMatch skos:relatedMatch }
  BIND(STRAFTER(STR(?r), "#") AS ?relasjon)
} ORDER BY ?relasjon ?ferdighet
```

KM8640 is about wheel equipment: changing tyres, balancing wheels and checking the tyre pressure warning.

## How the links were made

```mermaid
flowchart LR
  po["Programme area"] --> yrker["The ESCO occupations<br/>of the programme area"]
  yrker --> kand["Candidates:<br/>the skills of the occupations<br/>+ 120 transversal"]
  lp["The curriculum<br/>the competence aims"] --> modell{{"Language model<br/>proposes links"}}
  kand --> modell
  modell --> sssom["SSSOM file<br/>per curriculum"]
  sssom --> graf["The graph:<br/>SKOS triples and<br/>sssom:Mapping"]
  sssom -. "some" .-> menneske["Assessed by<br/>a human"]
```

1. **The candidates are limited.** For each curriculum, the candidates are the skills of the ESCO occupations under the ISCO group
   the programme area is linked to, plus ESCO's 120 transversal skills (except language). So the model does
   not choose freely among all the skills in ESCO.
2. **A language model proposes links**, one call per curriculum, with a relation and a short justification. The
   approved links from the pilots are used as examples (`scripts/foreslaa-km-esco.py`).
3. **The proposals are stored as SSSOM**, one file per curriculum in
   [ontologi/koblinger/km-esco/](https://github.com/aremjolsnes/grep-jena-fuseki/tree/main/ontologi/koblinger/km-esco).
4. **Some have been assessed by a human.** Proposals that are rejected are moved to a separate file and are not loaded.
5. **All the proposals are loaded**, including those that have not been assessed.

### How much is quality-assured?

| Kind | Number | What |
|---|---|---|
| Assessed by a human | 454 | The pilots BMK03-03 (120), HEA03-03 (115) and ELE03-04 (106), BKF03-02 (63) and a random sample of 50 |
| Automatic, not assessed | 23,486 | The rest |

In the pilots, all the proposals a human assessed were accepted. Afterwards, a random sample of 50
automatic links from 50 different curricula was assessed, and all 50 were correct. This means that at least 93% of the
automatic links are correct (95% confidence interval). The sandbox therefore includes the automatic
links and corrects them afterwards instead.

What the sample tells you is whether a link that *exists* is correct. It does not tell you whether links are *missing*.

## SSSOM: the link as a resource of its own

A SKOS triple says that two concepts belong together. It does not say who said so, why, or whether anyone
has checked it. For that, the sandbox uses [SSSOM](https://mapping-commons.github.io/sssom/) (Simple
Standard for Sharing Ontological Mappings), a standard for describing links between vocabularies.

Each link therefore exists twice:

```turtle
# 1. Den direkte trippelen, som er lett å spørre på
d:KM8640 skos:narrowMatch <http://data.europa.eu/esco/skill/36576c3d-…> .

# 2. Koblingen som egen ressurs, med opplysninger om koblingen
<http://psi.udir.no/kl06/kobling/km-esco/BMK03-03/KM8640/36576c3d-…> a sssom:Mapping ;
    sssom:mapping_set <http://psi.udir.no/kl06/kobling/km-esco/BMK03-03> ;
    sssom:subject_id d:KM8640 ;
    sssom:predicate_id skos:narrowMatch ;
    sssom:object_id <http://data.europa.eu/esco/skill/36576c3d-…> ;
    sssom:mapping_justification semapv:ManualMappingCuration ;
    sssom:author_label "Claude (språkmodell, forslag)" ;
    sssom:reviewer_label "Are Mjølsnes" ;
    sssom:mapping_tool "Claude (Anthropic)" .
```

| Property | Content |
|---|---|
| `sssom:subject_id` | The competence aim |
| `sssom:predicate_id` | The relation (`skos:narrowMatch` …) |
| `sssom:object_id` | The ESCO skill |
| `sssom:mapping_set` | The mapping set, one per curriculum |
| `sssom:author_label` | Who proposed the link |
| `sssom:reviewer_label` | Who has assessed it. **Missing on the automatic ones.** |
| `sssom:mapping_tool` | The tool, with the model name for the automatic ones |
| `sssom:comment` | The justification. For the automatic ones it starts with «Automatisk forslag» (automatic proposal). |
| `sssom:mapping_justification` | How the link came about |

`sssom:mapping_justification` is `semapv:ManualMappingCuration` on all the links, including the automatic ones. It
can therefore not be used to tell them apart. Use `sssom:reviewer_label`.

**The mapping set** (`sssom:MappingSet`) describes the links for one curriculum: title, licence (NLOD 2.0), date
and which ESCO version they were made against.

```sparql
SELECT ?egenskap ?verdi WHERE {
  <http://psi.udir.no/kl06/kobling/km-esco/BMK03-03> ?egenskap ?verdi .
}
```

## Queries

**The links of a competence aim, with justification:**

```sparql
SELECT ?relasjon ?ferdighet ?vurdertAv ?begrunnelse WHERE {
  ?m a sssom:Mapping ; sssom:subject_id d:KM10083 ; sssom:predicate_id ?r ; sssom:object_id ?f .
  ?f skos:prefLabel ?ferdighet .
  OPTIONAL { ?m sssom:reviewer_label ?vurdertAv }
  OPTIONAL { ?m sssom:comment ?begrunnelse }
  BIND(STRAFTER(STR(?r), "#") AS ?relasjon)
} ORDER BY ?relasjon ?ferdighet
```

**Only links a human has assessed:**

```sparql
SELECT ?km ?relasjon ?ferdighet ?vurdertAv WHERE {
  ?m a sssom:Mapping ; sssom:subject_id ?km ; sssom:predicate_id ?r ; sssom:object_id ?f ;
     sssom:reviewer_label ?vurdertAv .
  ?f skos:prefLabel ?ferdighet .
  BIND(STRAFTER(STR(?r), "#") AS ?relasjon)
} ORDER BY ?km LIMIT 100
```

**Status per curriculum:** how many links, and how many have been assessed.

```sparql
SELECT ?laereplan (COUNT(?m) AS ?koblinger) (COUNT(?v) AS ?vurdert) WHERE {
  ?m a sssom:Mapping ; sssom:mapping_set ?sett .
  OPTIONAL { ?m sssom:reviewer_label ?v }
  BIND(STRAFTER(STR(?sett), "km-esco/") AS ?laereplan)
} GROUP BY ?laereplan ORDER BY DESC(?vurdert) ?laereplan
```

**The whole curriculum:** the competence aims with the skills they cover, without the related ones.

```sparql
SELECT ?kode ?relasjon ?ferdighet WHERE {
  d:BMK03-03 u:kompetansemaalsett/u:kompetansemaal ?km .
  ?km u:kode ?kode ; ?r ?f .
  ?f a esco:Skill ; skos:prefLabel ?ferdighet .
  VALUES ?r { skos:closeMatch skos:narrowMatch }
  BIND(STRAFTER(STR(?r), "#") AS ?relasjon)
} ORDER BY ?kode ?ferdighet
```

## Gaps: one exists without the other

The most interesting thing is often what is *not* linked.

**Gap 1: competence aims without an ESCO skill.** What should the apprentice be able to do that ESCO has no word for?

```sparql
SELECT ?kode ?tekst WHERE {
  d:ROM03-02 u:kompetansemaalsett/u:kompetansemaal ?km .
  ?km u:kode ?kode ; udir:bokmaalTittel ?tekst .
  FILTER NOT EXISTS {
    ?km skos:closeMatch|skos:narrowMatch|skos:broadMatch|skos:relatedMatch ?f . ?f a esco:Skill
  }
}
```

The example is the curriculum in space technology (ROM03-02). Change the curriculum code to see others. In the 223 curricula,
216 competence aims have no link. These are often specialised work tasks that the ESCO occupations do not describe, for
example soldering leaded windows or building tracks on bridges. Many curricula have no such gaps.

**Gap 2: essential skills without a competence aim.** What do the occupations require that the curriculum does not mention?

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

The programme area and the curriculum must be given together in the query, here `d:TPBMK3----` and `d:BMK03-03`.

**Coverage per occupation.** The same question as numbers: how many of the essential skills of each occupation have a
competence aim in the curriculum?

```sparql
SELECT ?yrke (COUNT(DISTINCT ?f) AS ?essensielle) (COUNT(DISTINCT ?dekket) AS ?iLaereplanen) WHERE {
  d:TPBMK3---- udir:yrkesklassifisering/skos:exactMatch ?isco .
  ?y skos:broader+ ?isco ; skos:prefLabel ?yrke .
  ?f esco:isEssentialSkillFor ?y .
  OPTIONAL {
    d:BMK03-03 u:kompetansemaalsett/u:kompetansemaal ?km .
    ?km skos:closeMatch|skos:narrowMatch|skos:broadMatch|skos:relatedMatch ?f .
    BIND(?f AS ?dekket)
  }
} GROUP BY ?yrke ORDER BY DESC(?iLaereplanen)
```

### How to read a gap

A gap means «not found among the candidates», and not necessarily that something is missing in the curriculum.

- **The occupational group is broader than the subject.** Under ISCO 7231 there are both tyre fitters and service workshop managers.
  The curriculum for the motor vehicle subject, light vehicles, is not meant to cover everything a workshop manager must know.
- **The curriculum is written at a different level.** A competence aim can cover a skill without mentioning it.
- **The candidates are limited.** A skill that neither belongs to the occupations nor is transversal is never
  assessed. *Work ergonomically* for the health worker subject was added by hand for that reason.
- **Not all occupations have ESCO occupations.** ESCO has no occupations under ISCO 7549, where florists, among others,
  belong. BLD03-03 and BLD05-01 are therefore only linked to the transversal skills.

## Across the curricula

**The skills most curricula cover:**

```sparql
SELECT ?ferdighet (COUNT(DISTINCT ?lp) AS ?laereplaner) WHERE {
  ?km skos:closeMatch|skos:narrowMatch ?f ; u:tilhoerer-laereplan ?lp .
  ?f a esco:Skill ; skos:prefLabel ?ferdighet .
} GROUP BY ?ferdighet ORDER BY DESC(?laereplaner) LIMIT 15
```

At the top are transversal skills such as *plan* and *comply with regulations*. About 7,200 of the links go
to the transversal skills.

**What do two curricula have in common?** Skills that both light and heavy vehicles cover:

```sparql
SELECT DISTINCT ?ferdighet WHERE {
  ?a u:tilhoerer-laereplan d:BMK03-03 ; skos:closeMatch|skos:narrowMatch ?f .
  ?b u:tilhoerer-laereplan d:BTK03-02 ; skos:closeMatch|skos:narrowMatch ?f .
  ?f skos:prefLabel ?ferdighet ; esco:skillReuseLevel ?nivaa .
  FILTER(?nivaa != <http://data.europa.eu/esco/skill-reuse-level/transversal>)
} ORDER BY ?ferdighet
```

The filter removes the transversal skills, which almost all curricula share.

**From an ESCO occupation to the competence aims.** Which competence aims in the curriculum support one particular occupation (here tyre fitter)?

```sparql
SELECT ?kode (COUNT(DISTINCT ?f) AS ?ferdigheter) WHERE {
  ?y skos:prefLabel "dekkmontør"@nb .
  ?f esco:isEssentialSkillFor ?y .
  d:BMK03-03 u:kompetansemaalsett/u:kompetansemaal ?km .
  ?km skos:closeMatch|skos:narrowMatch|skos:broadMatch ?f ; u:kode ?kode .
} GROUP BY ?kode ORDER BY DESC(?ferdigheter)
```

## Maintenance

The source is the SSSOM files (`*.sssom.tsv`). `scripts/lag-km-esco-ttl.py` makes `ontologi/koblinger/km-esco.ttl` from
them, and it is loaded into `urn:graph:koblinger`. A correction is made in the SSSOM file:

| Want to | Do |
|---|---|
| Correct a relation | Change `predicate_id` in the row |
| Approve a link | Put your name in `reviewer_label` |
| Reject a link | Move the row to `<curriculum>.avvist.tsv`. That file is not loaded. |
| Add a link | Add a row |

If many links are to be assessed, `scripts/foreslaa-km-esco.py` makes a worklist for Excel, and
`scripts/godkjenn-km-esco.py` writes the assessments back into the SSSOM files.

The links were made against ESCO v1.2.1. If a new ESCO version comes, links to skills that have been removed
or merged must be reviewed again.
