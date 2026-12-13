# Grep i CASE-format

Læringsplattformer og edtech-verktøy utveksler læreplaner med standarden **CASE** (Competencies and Academic
Standards Exchange) fra 1EdTech, tidligere IMS Global. Et verktøy som støtter CASE, kan lese et rammeverk uten å
kjenne Grep. Sandkassen gjør derfor om LK20-læreplanene til CASE 1.1, med kompetansemålene, kjerneelementene og
koblingene til ESCO.

CASE er ikke en kunnskapsgraf som Grep kobles til, slik som STYRK-08 og ESCO. Det er et utvekslingsformat:
Grep-dataene presenteres *i* CASE. Se [oversikten](oversikt.md) for de andre koblingene.

## Hva CASE er

Et CASE-rammeverk utveksles som en **pakke** (CFPackage) i JSON. Pakken har fire deler:

| Del | Hva det er | I Grep |
|---|---|---|
| `CFDocument` | Rammeverket: tittel, utgiver, språk, status, lisens | Læreplanen |
| `CFItems` | Elementene, med en type i `CFItemType` | Kompetansemålsett, kompetansemål og kjerneelementer |
| `CFAssociations` | Koblingene mellom to noder, med en type | Hierarkiet, kjerneelementene, «bygger på», «erstattes av», ESCO |
| `CFDefinitions` | Kodelistene pakken bruker | De tre elementtypene |

Alle objekter skal ha `identifier` (en UUID), `uri` og `lastChangeDateTime`. Koblingstypene er faste:
`isChildOf`, `isRelatedTo`, `precedes`, `replacedBy`, `exactMatchOf` og noen til, pluss egne med `ext:`-prefiks.

API-et er en samling `GET`-kall under `/ims/case/v1p1/`, for eksempel `CFPackages/{id}` og `CFItems/{id}`.

## Slik ligger det i sandkassen

Det er tre deler:

- **`scripts/lag-case.py`** leser fra Sandkassen og lager én pakke per læreplan, som JSON-filer. Den nattlige
  jobben kjører skriptet etter innlastingen og legger filene i grenen `case-pakker`.
- **CASE-API-et** på `https://sparql.mjolne.com/ims/case/v1p1/` serverer filene (se [API-et](#api-et)).
- **`ontologi/case.ttl`** beskriver kartleggingen, slik at den kan leses og spørres i grafen. Filen lastes inn i
  `urn:graph:ontologi` sammen med resten av ontologien.

Pakkene er ikke tripler i grafen. De lages av grafen. Kartleggingen i `case.ttl` er merknader
(`owl:AnnotationProperty`), ikke ekvivalenser: en læreplan *er* ikke et CFDocument, den *gjøres om til* et.
Merknadene gir derfor ingen slutninger.

| Egenskap | Fra | Til |
|---|---|---|
| `udir:caseKlasse` | Grep-klasse | CASE-klassen den gjøres om til |
| `udir:caseElementtype` | Grep-klasse | Verdien i `CFItemType` |
| `udir:caseFelt` | Grep-egenskap | CASE-feltet den fyller |
| `udir:caseKobling` | Grep-egenskap | Koblingstypen den blir |

Prefikset `case:` er `https://purl.imsglobal.org/spec/case/v1p0/vocab#`, CASE 1.0-vokabularet. Vi har ikke
funnet et publisert RDF-vokabular for 1.1. Navnene på feltene er stort sett de samme.

## Kartleggingen

| Grep | CASE |
|---|---|
| Læreplan (`u:laereplan_lk20`) | Én pakke med ett `CFDocument`. Alle statuser er med. |
| Kompetansemålsett | `CFItem`, type «Competence aim set», `isChildOf` læreplanen |
| Kjerneelement | `CFItem`, type «Core element», `isChildOf` læreplanen. Beskrivelsen står i `notes`, uten HTML. |
| Kompetansemål | `CFItem`, type «Competence aim», `isChildOf` kompetansemålsettet |
| `u:uri` | `identifier` lages av den. PSI-en står i `officialSourceURL` (`CFDocument`) og i en `exactMatchOf`-kobling (`CFItem`). Se under. |
| `u:kode` | `humanCodingScheme`. `CFDocument` har ikke feltet, så læreplankoden står i `notes`. |
| `u:tittel` | `fullStatement` (`CFItem`) og `title` (`CFDocument`), i fastsatt språk |
| `u:sist-endret` | `lastChangeDateTime`. Grep oppgir ikke tidssone, men tidene er UTC, så skriptet legger til `Z`. |
| `u:rekkefoelge` | `sequenceNumber` på `isChildOf`-koblingen |
| `u:etter-aarstrinn` | `educationLevel`, med CEDS-koden for trinnet (se [Avgjørelser](#avgjørelser)) |
| `u:fastsatt-spraak` | `language` (nob, nno, sme …) |
| `u:status` | `adoptionStatus`: publisert gir «Adopted», utgått gir «Deprecated» |
| `u:gyldig-fra`, `u:gyldig-til` | `statusStartDate`, `statusEndDate` |
| Lisens | `licenseURI` til NLOD 2.0 |

**Identifikasjon.** PSI-en i `u:uri` er identiteten, for eksempel `http://psi.udir.no/kl06/KM1638`. CASE krever en
UUID i `identifier`, så den lages av PSI-en med UUID v5 i URL-navnerommet. Den samme PSI-en gir alltid den samme
UUID-en, og hvem som helst kan regne den ut på nytt:

```python
import uuid
uuid.uuid5(uuid.NAMESPACE_URL, "http://psi.udir.no/kl06/KM1638")   # 94edf953-7269-59a1-a15e-0ed2f5cf343c
```

Greps egen `u:id` brukes ikke. Den passer ikke CASE-mønsteret for LK06 (`uuid:…`), og PSI-en er det Grep selv
bruker som adresse.

**`uri`** er adressen der objektet kan hentes i API-et, for eksempel
`https://sparql.mjolne.com/ims/case/v1p1/CFItems/94edf953-7269-59a1-a15e-0ed2f5cf343c`. CASE krever at `uri` gir
CASE-JSON, og PSI-en gir Greps egne data. Læreplanens PSI står derfor i `officialSourceURL`, og hvert element har en
`exactMatchOf`-kobling til sin PSI med `targetType` `ext:Grep`. Den noden har en egen UUID (v5 av `"grep "` pluss
PSI-en), så den ikke blir lik elementets. Flytter API-et, endres `uri`, men `identifier` står fast (se [Hvis API-et flytter](#hvis-api-et-flytter)).

## Koblingene i pakkene

| Koblingstype | Fra Grep | Antall |
|---|---|---|
| `isChildOf` | Hierarkiet: kompetansemål → sett → læreplan, kjerneelement → læreplan | 18 368 |
| `exactMatchOf` | Hvert element → sin PSI i Grep (`ext:Grep`) | 18 368 |
| `isRelatedTo` | Kompetansemål → kjerneelement (`u:tilknyttede-kjerneelementer`) | 27 065 |
| `isRelatedTo` | Kompetansemål → ESCO-ferdighet (`urn:graph:koblinger`) | 23 940 |
| `precedes` | `u:bygger-paa`, med motsatt retning: målet det bygges på, kommer før | 13 937 |
| `replacedBy` | Læreplan → læreplanen som erstatter den (`u:erstattes-av`) | 73 |

Tallene er fra 13.12.2026: 518 læreplaner, 18 368 elementer og 101 751 koblinger.

**ESCO-koblingene** er de samme som i [kompetansemål og ESCO-ferdigheter](km-esco.md). SKOS-relasjonen står i
`notes`, for eksempel `skos:narrowMatch`. `skos:exactMatch` ville blitt `exactMatchOf`, men ingen koblinger er så
sterke i dag. Målnoden har `targetType` `ext:ESCO`, fordi den ikke er et CASE-objekt.

En kobling til ESCO ser slik ut:

```json
{
  "identifier": "4ff8def1-9b23-59ea-88bf-7dbbd5240557",
  "associationType": "isRelatedTo",
  "uri": "https://sparql.mjolne.com/ims/case/v1p1/CFAssociations/4ff8def1-9b23-59ea-88bf-7dbbd5240557",
  "originNodeURI": {
    "title": "KM9902",
    "identifier": "8bb0e394-573b-572f-956f-9ea08fb69acc",
    "uri": "https://sparql.mjolne.com/ims/case/v1p1/CFItems/8bb0e394-573b-572f-956f-9ea08fb69acc"
  },
  "destinationNodeURI": {
    "title": "kvalitetsstandarder",
    "identifier": "0f993688-e05c-5441-b60d-73e4ca3a462c",
    "uri": "http://data.europa.eu/esco/skill/8d4271ca-c9fd-40b3-875f-15f78332a49e",
    "targetType": "ext:ESCO"
  },
  "lastChangeDateTime": "2021-01-15T10:12:58Z",
  "notes": "skos:narrowMatch. Grep-sandkassens forslag, se docs/koblinger/km-esco.md."
}
```

Koblingene som går ut av læreplanen, til ESCO, til kompetansemål i andre læreplaner (`precedes`) og til nye
læreplaner (`replacedBy`), peker på noder som ikke er med i pakken. Det er lov i CASE.

## Spørringer

**Kartleggingen.** Hva blir hver Grep-klasse i CASE?

```sparql
SELECT ?grepklasse ?caseklasse ?elementtype WHERE {
  ?grepklasse udir:caseKlasse ?caseklasse .
  OPTIONAL { ?grepklasse udir:caseElementtype ?elementtype }
} ORDER BY ?grepklasse
```

**Hva en pakke inneholder.** Elementene i læreplanen for Vg3 trelast- og limtreproduksjonsfaget:

```sparql
SELECT ?type (COUNT(DISTINCT ?x) AS ?antall) WHERE {
  VALUES (?type ?klasse) {
    ("Competence aim set" u:kompetansemaalsett_lk20)
    ("Competence aim" u:kompetansemaal_lk20)
    ("Core element" u:kjerneelement_lk20)
  }
  ?x a ?klasse ; u:tilhoerer-laereplan d:TLT03-01 .
} GROUP BY ?type
```

Pakken har de samme 96 elementene: 4 sett, 89 kompetansemål og 3 kjerneelementer.

## Lage pakkene

Den nattlige jobben (`.github/workflows/ingest-data.yml`, jobben `case`) lager pakkene etter innlastingen og legger
dem i grenen [`case-pakker`](https://github.com/aremjolsnes/grep-jena-fuseki/tree/case-pakker). Grenen overskrives
hver gang, så den vokser ikke. Finner kontrollen i skriptet feil, publiseres ingenting, og forrige versjon blir
stående.

Lokalt:

```
python -I -X utf8 scripts/lag-case.py --ut case-ut
python -I -X utf8 scripts/lag-case.py --ut case-ut --laereplan SAF01-04
```

Skriptet bruker bare `/ds/query` og tar omtrent 20 sekunder for alle læreplanene. Det skriver:

| Fil | Innhold |
|---|---|
| `CFPackages/<uuid>.json` | Én pakke per læreplan |
| `CFDocuments.json` | Alle `CFDocument` |
| `CFItemTypes.json` | De tre elementtypene |
| `laereplaner.json` | Fra læreplankode til pakkens UUID |
| `indeks/<xx>.json` | Fra UUID til pakken, for elementer og koblinger. Delt på de to første tegnene i UUID-en, slik at et oppslag ikke må laste hele indeksen (256 filer på omtrent 30 kB). |

Til sammen er det omtrent 60 MB. Hver pakke kontrolleres: påkrevde felt, UUID-mønsteret, datoformatet og unike
id-er. Finner skriptet feil, skriver det dem ut og avslutter med kode 1.

## API-et

API-et ligger i sparql-workbench (`app/ims/case/v1p1/[...sti]/route.ts`). Det er åpent, bare for lesing, og svarer
med CORS-hodet `Access-Control-Allow-Origin: *`, så det kan brukes rett fra en nettleser.

| Kall | Svar |
|---|---|
| `GET /ims/case/v1p1/CFDocuments` | Alle læreplanene. `limit` og `offset` virker. |
| `GET /ims/case/v1p1/CFDocuments/{id}` | Én læreplan, med `CFPackageURI` |
| `GET /ims/case/v1p1/CFPackages/{id}` | Hele læreplanen |
| `GET /ims/case/v1p1/CFItems/{id}` | Ett kompetansemålsett, kompetansemål eller kjerneelement, med `CFDocumentURI` |
| `GET /ims/case/v1p1/CFItemAssociations/{id}` | Elementet og koblingene til og fra det i læreplanen |
| `GET /ims/case/v1p1/CFAssociations/{id}` | Én kobling |
| `GET /ims/case/v1p1/CFItemTypes/{id}` | Én elementtype |

`{id}` er UUID-en, altså UUID v5 av PSI-en. Ukjente id-er gir 404 med `unknownobject` i CASE-formatet
(`imsx_StatusInfo`), og noe som ikke er en UUID, gir 400. `CFSubjects`, `CFConcepts`, `CFLicenses`, `CFRubrics`
og `CFAssociationGroupings` er ikke støttet. Filtrene `sort`, `orderBy`, `filter` og `fields` er heller ikke
støttet.

Eksempel: hele læreplanen i samfunnsfag (SAF01-05) som én pakke:

```
python -c "import uuid; print(uuid.uuid5(uuid.NAMESPACE_URL, 'http://psi.udir.no/kl06/SAF01-05'))"
curl https://sparql.mjolne.com/ims/case/v1p1/CFPackages/<uuid-en over>
```

`laereplaner.json` i grenen `case-pakker` har UUID-ene for alle læreplankodene.

**Fart.** Ruten henter filene fra grenen, holder dem i minnet i en time og lar Vercels CDN mellomlagre svarene i
en time (og bruke et eldre svar i inntil et døgn mens det henter nytt). Et svar som ikke er mellomlagret, tar
omtrent 0,2–0,5 sekunder. `CFItemAssociations` tar bare med koblinger fra den samme læreplanen: en `precedes`-kobling
fra et kompetansemål i en annen læreplan står i pakken til den andre læreplanen.

## Avgjørelser

Avgjort 11.12.2026:

- **Tidssone.** Grep oppgir `sist-endret` uten tidssone, men tidene er UTC.
- **educationLevel.** CASE har ingen fast kodeliste, men CASE-verktøyene bruker de amerikanske CEDS-kodene. Trinnene
  er koblet etter skoleår og alder, ikke etter innhold: 1. trinn begynner det året eleven fyller seks, omtrent som
  amerikansk «grade 1».

  | Grep | CEDS |
  |---|---|
  | 1.–10. trinn | `01`–`10` |
  | vg1, vg2 | `11`, `12` |
  | vg3, påbygging til generell studiekompetanse | `13` |
  | Forberedende opplæring for voksne (FOV) | `AE` (Adult Education), avgjort 13.12.2026 |
  | Opplæring i bedrift | ingen kode |

  Greps eget navn på trinnet står i tittelen på kompetansemålsettet, for eksempel «Kompetansemål og vurdering 10.
  trinn».
- **Språk.** Pakkene er i fastsatt språk. En engelsk pakke med `isTranslationOf` (nytt i CASE 1.1) kan komme senere.
- **LK06.** Bare LK20 er med.
- **`uri`** (avgjort 13.12.2026) er adressen i API-et, ikke PSI-en. PSI-en står i `officialSourceURL` og i
  `exactMatchOf`-koblingene. Se [Identifikasjon](#kartleggingen).

## Ikke sertifisert

API-et og pakkene følger CASE 1.1, men er **ikke sertifisert av 1EdTech**. Sertifisering er en frivillig test av én
bestemt løsning, og den trengs ikke for at andre systemer skal kunne lese pakkene. Noen offentlige innkjøp,
særlig i USA, krever likevel at et produkt er sertifisert. Bruk derfor ikke Sandkassens CASE-API som grunnlag for
et innkjøp eller en avtale. Det er et eksperiment, ikke en tjeneste fra Udir.

**Validert mot skjemaene.** 1EdTech publiserer JSON-skjemaer for CASE 1.1
([purl.imsglobal.org/spec/case/v1p1/schema/json](https://purl.imsglobal.org/spec/case/v1p1/schema/json/)). Alle 518
pakkene og svarene fra hvert endepunkt ble validert mot dem 11.12.2026, uten feil. Skjemaene tillater ikke felt
utover standarden, så valideringen fanger også opp felt vi har lagt til selv.

## Vedlikehold

Pakkene lages fra grafen hver gang, så de følger Grep-dataene og ESCO-koblingene uten at noe må oppdateres for
hånd. Endres kartleggingen, endres både `scripts/lag-case.py` og `ontologi/case.ttl`. Datoen
`KARTLEGGING_ENDRET` i skriptet og `dcterms:modified` i `case.ttl` settes til samme dag.

### Hvis API-et flytter

`uri` er bundet til domenet `sparql.mjolne.com`. Det er prisen for at `uri` gir CASE-JSON, slik standarden krever.
`identifier` og PSI-en er bundet til Grep og endres ikke.

Slik flyttes API-et:

1. Legg ruten (`app/ims/case/v1p1/[...sti]/route.ts` og `lib/case.ts` i sparql-workbench) der API-et skal ligge.
   Ruten lager sine egne lenker ut fra adressen den blir kalt på, så den trenger ingen endring.
2. Sett miljøvariabelen `CASE_API_URL` til den nye adressen (for eksempel `https://ny.example/ims/case/v1p1`) i
   steget som kjører `lag-case.py` i `.github/workflows/ingest-data.yml`.
3. Neste nattlige kjøring skriver alle pakkene på nytt med nye `uri`-er.
4. La den gamle adressen sende videre (HTTP 308) til den nye en stund, så lenker andre har lagret, fortsatt virker.

**For dem som bruker API-et:** Lagre og sammenlign på `identifier`, ikke på `uri`. CASE bruker `identifier` som
nøkkel, så et verktøy som henter pakkene på nytt etter en flytting, ser de samme objektene med ny adresse og ikke
nye objekter. Den som vil koble til Grep, kan bruke PSI-en i `exactMatchOf`-koblingen (`ext:Grep`) eller
`officialSourceURL`, som heller ikke endres.

## Vilkår

Grep-dataene er lisensiert under NLOD 2.0, og pakkene har `licenseURI` dit. Pakker med ESCO-koblinger har i
`notes` på `CFDocument` setningen ESCO krever:

> **This service uses the ESCO classification of the European Commission.** Koblingene fra kompetansemål til
> ESCO-ferdigheter er sandkassens egne forslag og ikke en del av ESCO. Se [ESCO: yrker og ferdigheter](esco.md#vilkår).

## Kilder

- [CASE 1.1, informasjonsmodell](https://www.imsglobal.org/sites/default/files/spec/case/v1p1/information_model/caseservicev1p1_infomodelv1p0.html)
- [CASE 1.1, REST-binding](https://standards.1edtech.org/case/specifications/standards/v1p1/rest)
