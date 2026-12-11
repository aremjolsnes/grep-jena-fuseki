# Skisse: CASE-API for Sandkassen

Status: 💡 skisse (2026-12-11). Ingenting er bygget i Sandkassen ennå.

## Formål

CASE (Competencies and Academic Standards Exchange) er en standard fra 1EdTech (tidligere IMS Global) for å
utveksle kompetanserammeverk mellom systemer. Læringsplattformer og edtech-verktøy som støtter CASE, kan lese et
rammeverk direkte fra et CASE-API. Svarer Sandkassen på CASE-API-et, kan de lese norske læreplaner uten å kjenne
Grep.

Dataene finnes allerede. Jobben er å gjøre om formatet.

## CASE i korte trekk

Versjon 1.1 (januar 2025). Alle kall er `GET` under `/ims/case/v1p1/`, og svarene er JSON.

| CASE | Hva det er |
|---|---|
| **CFPackage** | Et helt rammeverk i ett svar: ett CFDocument, alle CFItems, alle CFAssociations og CFDefinitions. |
| **CFDocument** | Rammeverket selv: tittel, utgiver, språk, status, lisens. |
| **CFItem** | Et element i rammeverket: mål, målsett, område. Typen står i `CFItemType`. |
| **CFAssociation** | En kobling mellom to noder: `isChildOf`, `isRelatedTo`, `precedes`, `exactMatchOf`, `isTranslationOf` og andre, pluss egne med `ext:`-prefiks. |
| **CFDefinitions** | Kodelister som pakka bruker, blant annet CFItemTypes. |

Alle objekter skal ha `identifier` (en UUID), `uri` og `lastChangeDateTime`.

## Kartlegging

Utgangspunktet er eksporten i grep-mcp-mockup (`server/case_adapter.py` og `ontologi/grep_case_mapping.ttl`,
commit c22a3fa), som er testet mot Sandkassen.

| Grep | CASE |
|---|---|
| Læreplan (`u:laereplan_lk20`) | Én CFPackage med ett CFDocument |
| Kompetansemålsett | CFItem, type «Competence aim set», `isChildOf` læreplanen |
| Kompetansemål | CFItem, type «Competence aim», `isChildOf` kompetansemålsettet |
| Kjerneelement | CFItem, type «Core element», `isChildOf` læreplanen (ikke med i mockupen) |
| `u:tilknyttede-kjerneelementer` | `isRelatedTo` fra kompetansemålet til kjerneelementet |
| `u:bygger-paa` | `precedes`, med motsatt retning: målet det bygges på, kommer før |
| `u:kode` | `humanCodingScheme` (CFItem). CFDocument har ikke feltet, så læreplankoden står i `notes`. |
| `u:tittel` | `fullStatement` (CFItem), `title` (CFDocument) |
| `u:sist-endret` | `lastChangeDateTime` |
| `u:rekkefoelge` | `sequenceNumber` på `isChildOf`-koblingen |
| `u:etter-aarstrinn` | `educationLevel` |
| `u:fastsatt-spraak` | `language` (nob, nno, sme …) |
| `u:status` | `adoptionStatus`: publisert gir «Adopted», utgått gir «Deprecated» |
| Lisens | `licenseURI` til NLOD 2.0 |
| `dct:isReplacedBy` | `replacedBy` mellom læreplanene |

**Identifikasjon.** `u:uri`, altså PSI-en (`http://psi.udir.no/kl06/KM1638`), er identiteten. Den brukes som `uri`.
CASE krever en UUID i `identifier`, så den lages av PSI-en med UUID v5 (URL-navnerommet). Den samme PSI-en gir
alltid den samme UUID-en, og hvem som helst kan regne den ut på nytt. Greps egen `u:id` brukes ikke. Den har formen
`uuid:…` for LK06 og passer derfor ikke CASE-mønsteret der.

## Endepunkter

| Endepunkt | Svar |
|---|---|
| `CFDocuments` | Alle læreplanene (CFDocument uten items) |
| `CFDocuments/{id}` | Én læreplan |
| `CFPackages/{id}` | Hele læreplanen: dette er hovedkallet |
| `CFItems/{id}` | Ett kompetansemål, kompetansemålsett eller kjerneelement |
| `CFItemAssociations/{id}` | Alle koblinger til og fra ett element |
| `CFAssociations/{id}` | Én kobling |
| `CFItemTypes/{id}` | De tre elementtypene |
| `CFSubjects`, `CFConcepts`, `CFLicenses`, `CFRubrics`, `CFAssociationGroupings` | 404 i første omgang |

Ukjente id-er gir 404 med `imsx_codeMinor` «unknownobject», slik standarden krever.

## Størrelse (LK20, alle statuser)

- 518 læreplaner gir 518 pakker.
- 18 368 CFItems: 1 203 kompetansemålsett, 15 264 kompetansemål og 1 901 kjerneelementer.
- Omtrent 59 000 CFAssociations: 18 400 `isChildOf`, 27 065 kompetansemål–kjerneelement og 13 937 `bygger-paa`.

## Arkitektur

Jeg anbefaler å **generere pakkene i den nattlige jobben og servere dem som filer**, ikke spørre Fuseki for hvert
kall.

- **Fart.** Fuseki-maskinen stopper når den ikke brukes, og kaldstart tar tid. En pakke tar flere spørringer å
  bygge. Ferdige filer svarer med en gang.
- **Ingen ny last på Fuseki.** Generering én gang per natt, etter innlastingen.
- **Enkelt.** Et skript (`scripts/lag-case.py`) kjører de samme spørringene som mockupen, skriver én JSON-fil per
  læreplan og en indeks fra UUID til læreplan.

En tynn funksjon svarer på kallene. `CFPackages/{id}` og `CFDocuments/{id}` leser én fil. `CFItems/{id}` og
`CFItemAssociations/{id}` slår opp i indeksen og henter elementet fra riktig pakke. Det kan ligge som en rute i
sparql-workbench (Vercel), så API-et får adressen `https://sparql.mjolne.com/ims/case/v1p1/...`.

Alternativet er en egen tjeneste som spør Fuseki direkte. Da er svaret alltid ferskt, men hvert kall venter på
Fuseki. Siden dataene bare endres én gang i døgnet, er det ingenting å vinne.

## Språk

Mockupen bruker engelsk tekst der den finnes. Det blander språk i én pakke. Her foreslår jeg i stedet:

- én pakke per læreplan i fastsatt språk (`language` = nob, nno eller sme);
- en egen engelsk pakke der oversettelsen finnes, med `isTranslationOf` (nytt i CASE 1.1) mellom elementene.

## Senere: koblingene

Koblingene Sandkassen allerede har, kan følge med som CFAssociations: kompetansemål til ESCO-ferdigheter
(23 940, fra km-esco) som `isRelatedTo`, med ESCO-URI-en som mål. Da må ESCO-vilkårene (fast kildesetning) stå i
`notes` på dokumentet.

## Åpne spørsmål

1. **Hvor skal API-et ligge?** Rute i sparql-workbench, eller egen adresse?
2. **Tidssone.** Grep oppgir `sist-endret` uten tidssone. Mockupen tolker tidene som UTC. Det er ikke bekreftet.
3. **educationLevel.** CASE har ingen fast kodeliste. Mockupen bruker Greps kortform («10. trinn», «vg1», «Opplæring i bedrift»).
   Amerikanske verktøy bruker ofte CEDS-kodene («09», «10»), men 10. trinn er ikke det samme som amerikansk
   «grade 10».
4. **Utgåtte læreplaner.** Med som «Deprecated», eller bare de publiserte?
5. **LK06.** Bare LK20 i første omgang?
6. **Sertifisering.** 1EdTech har en testsuite for CASE-leverandører. Den kan brukes til å sjekke API-et. Det er
   ikke undersøkt om den krever medlemskap.

## Steg

1. `scripts/lag-case.py`: lag pakkene og indeksen, og sjekk påkrevde felt og UUID-er.
2. Legg skriptet inn i `ingest-data.yml` etter innlastingen, og publiser filene.
3. Ruten som svarer på `/ims/case/v1p1/...`.
4. Test med 1EdTechs testsuite eller et CASE-verktøy som kan lese fra et API.

## Kilder

- [CASE 1.1, informasjonsmodell](https://www.imsglobal.org/sites/default/files/spec/case/v1p1/information_model/caseservicev1p1_infomodelv1p0.html)
- [CASE 1.1, REST-binding](https://standards.1edtech.org/case/specifications/standards/v1p1/rest)
