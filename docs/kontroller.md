# Kontroller av Grep-dataene

*[English](kontroller.en.md)*

Etter hver innlasting kjører `scripts/nattlig-innlasting.sh` en rekke kontroller av dataene. De finner ting et
menneske bør se på, men stopper ikke innlastingen. Avvik rettes i Grep (prod), eller i sandkassens egne filer
når det er de som er utdatert, og forsvinner etter neste innlasting.

## Slik meldes avvikene

Hver kontroll som finner noe, får sin egen issue i repoet, **«Avvik: Navn på kontrollen»**, med etiketten
[`avvik`](https://github.com/aremjolsnes/grep-jena-fuseki/issues?q=is%3Aissue+is%3Aopen+label%3Aavvik).
Issuen tildeles repo-eieren, som får varsel. Den oppdateres og kommenteres bare når avvikene i kontrollen
endrer seg, og lukkes når kontrollen ikke lenger finner noe. Avvikene står også i sammendraget for kjøringen i
GitHub Actions. Det er `scripts/rapporter-avvik.sh` som gjør dette.

Feiler spørringen eller skriptet i en kontroll, meldes ikke «ingen avvik». Kjøringen får en gul advarsel
(«Kontroll feilet»), sammendraget lister kontrollen, og issuen for den blir stående uendret til kontrollen virker igjen.

Admin-siden i SPARQL Workbench (`/admin/avvik`) viser de samme issuene.

## Kontrollene

Rekkefølgen er den samme som i `scripts/nattlig-innlasting.sh`.

### Dataene i Grep

| Kontroll | Hva den finner | Hva gjøres |
| --- | --- | --- |
| Datoer med urimelig årstall | Datoer før 1990 eller etter 2100. 1970-01-01 og 2100-12-31 er sandkassens egne verdier for åpne ender og telles ikke. | Sannsynligvis en skrivefeil. Rettes i Grep. |
| Gyldighet uten kobling | Gyldighetsinformasjon for en kobling som ikke finnes på ressursen. Den kommer ikke med i `urn:graph:normalisert` (N1). | Rettes i Grep. |
| Verdier med feil format | Egenskaper som skal være dato eller tall (rekkevidden i ontologien), men der verdien ikke passer formatet. N3 lar dem stå som tekst. Viser høyst 200. | Rettes i Grep. |
| Mellomrom først, sist eller dobbelt | Unødige mellomrom i tekstverdier (alle egenskaper). Rapporten er gruppert etter status: publiserte først, så utgåtte. «Først» og «sist»: teksten uten HTML-tagger begynner eller slutter med mellomrom. «Dobbelt»: to mellomrom etter hverandre i teksten slik den er lagret. «Dobbelt ved tagg»: mellomrom på begge sider av en tagg (`ord </b> ord`). Det er usynlig i HTML, men blir to mellomrom for konsumenter som fjerner taggene. Bare kjente HTML-tagger regnes som tagger; plassholdere som `<fagkode>` er tekst. Ikke-brytende mellomrom (U+00A0 eller `&nbsp;`) regnes som mellomrom; et enkelt inne i teksten er riktig og flagges ikke. I utdraget vises mellomrom som er for mye som ␣, ikke-brytende mellomrom som ⍽ og taggen som ¦. Rapporten har læreplan og kompetansemålsett og er sortert etter dem, som «Bokmål og nynorsk blandet». | Rettes i Grep: fjern det ene mellomrommet. |
| Grav aksent der det skal være akutt | Ord med grav aksent der norsk har akutt, for eksempel «idè» for «idé» og «èn» for «én». Rapporten er gruppert etter status: publiserte først, så utgåtte. è, ì og ù flagges overalt, ò bare utenfor nynorsk, fordi Nynorskordboka tillater ò i noen former (òg, ròte, hòl). à er ikke med (à som i «4 à 5» er riktig). | Rettes i Grep. |
| Bokmål og nynorsk blandet | Tekster merket nynorsk med ord som kjennetegner bokmål, og omvendt. Ordene er funnet i Grep-dataene selv: vanlige i den ene målformen og nesten aldri brukt i den andre (se [maalform-ord.md](maalform-ord.md)). Sitater kan gi treff, for eksempel fra opplæringslova, som er på nynorsk. Rapporten har læreplan og kompetansemålsett og er sortert etter dem, så den kan sendes til de fagansvarlige læreplan for læreplan. Kolonnene viser bare det objektet tilhører, så læreplaner, globale verb og fagkoder har ingen læreplan; de sorteres på egen kode. Rapporten er gruppert etter objektets status: publiserte først, så utgåtte. For opplæringsfag vises alle læreplaner og kompetansemålsett, også utgåtte, så det kan stå flere. | Flytt teksten til riktig målform, eller oversett resten. |
| Publisert peker på utgått | Publiserte objekter med en kobling som fortsatt gjelder, til noe med status utgått (opplæringsfag, læreplan-referanse, tilknyttede læreplaner, etter-fag). Holdt utenfor: `bygger-paa` (egen kontroll), `erstatter`/`erstattes-av` og koblinger til LK06. | Avslutt koblingen, eller sjekk om det andre objektet er satt som utgått for tidlig. |
| Kobling gjelder lenger enn det den peker på | Koblinger der gyldig til er senere enn gyldig til på objektet de peker på. | Avslutt koblingen tidligere, eller rett gyldig til på det andre objektet. |
| Bygger på læreplan som ikke gjelder | Kompetansemål i en læreplan som gjelder i dag, som bygger på (`u:bygger-paa`) mål i en læreplan som ikke gjelder lenger. Én rad per par av læreplaner, med status for begge, gruppert etter status. | Vurderes av de fagansvarlige. Se [avvik-bygger-paa.md](avvik-bygger-paa.md). |
| Verneverdige tradisjonshåndverksfag: udir.no og Grep er ulike | Lista over verneverdige tradisjonshåndverksfag på udir.no mot merkelappen `d:verneverdig_tradisjonshaandverk` i Grep (`scripts/sjekk-verneverdige.py`). | Et menneske avgjør om lista eller Grep skal rettes. |
| Endringsloggen stemmer ikke med dataene | Endringer fra de siste 30 dagene i [endringsloggen](https://data.udir.no/kl06/v201906/endringer) der dataene ikke viser det kommentaren sier (`scripts/sjekk-endringslogg.py`). Kjenner igjen engelsk, nordsamisk og nynorsk tittel, ISO-kode, «settes utgått», merkelapp for verneverdige fag, koblinger til opplæringsfag og programområder, rettet årstall og nye objekter. Andre kommentarer sjekkes bare for at objektet finnes. Bare den nyeste endringen av hvert slag per objekt teller. | Rett i Grep, eller vurder om kommentaren er unøyaktig. |

### Koblingene til STYRK-08, NUS og ESCO

Disse sjekker sandkassens egne koblinger i `ontologi/koblinger/` (`scripts/sjekk-koblinger.py` for de tre siste).

| Kontroll | Hva den finner | Hva gjøres |
| --- | --- | --- |
| Kobling til ukjent programområde | Programområder i `styrk.csv` eller `nus.csv` som ikke finnes i Grep-dataene. | Fjern raden eller rett koden. |
| Kode tatt ut av klassifikasjonen hos SSB | Koder i `styrk.csv` eller `nus.csv` som ikke finnes i versjonen av STYRK-08 eller NUS som gjelder i dag. | Velg en ny kode og kjør `scripts/lag-styrk-ttl.py` eller `lag-nus-ttl.py` på nytt. |
| Nye programområder som ikke er vurdert | Programområder i Grep som mangler i `nus.csv` (alle) eller `styrk.csv` (de med yrkestittel). | Legg til en rad, eventuelt med metoden «ingen». |
| Ny ESCO-versjon | ESCO har publisert en nyere versjon enn den sandkassen bygger på. | Last ned og kjør `scripts/lag-esco-ferdigheter-ttl.py` og `lag-esco-ttl.py` på nytt. |

### Ontologien mot dataene

Disse fanger opp når Grep har endret seg og `ontologi/grep.ttl` må følge etter. Se
[Bruke ontologien i spørringer](ontologi/sporringer.md#kontrollere-dataene-mot-ontologien).

| Kontroll | Hva den finner | Hva gjøres |
| --- | --- | --- |
| Egenskap mangler i ontologien | Egenskaper i Grep som ikke står i `ontologi/grep.ttl`. | Legg den inn med navn, forklaring, domene og rekkevidde. |
| Ny type i dataene | Typer i Grep som ikke er koblet til noen klasse. Ressursene får da ingen typer (R1), revisjon (R3) eller plass i begrepssystemene (R4). | Legg inn klassen og typekoblingen i `grep.ttl`, og vurder overbegrep og revisjon i `udir.ttl`. |
| Kobling uten motpart | Koblinger merket `owl:inverseOf` som bare finnes i én retning i Grep. | Sannsynligvis en feil i Grep. Er det tilsiktet, tas `owl:inverseOf` ut av ontologien. |

## LK06

LK06 er historie, og kontrollene som ser på tekst og koblinger holder den utenfor. Det er objektene sandkassen merker
med `udir:revisjon udir:LK06` (R3): læreplaner, kompetansemål, kompetansemålsett, hovedområder og programfag i LK06.
Fagkoder, opplæringsfag, programområder og lignende hører til begge revisjonene, har ingen `udir:revisjon` og er med.

## Undersøkt, men ikke tatt med

- **Gyldig fra etter gyldig til**, på koblinger eller objekter: ingen funn (03.12.2026).
- **Koblinger som starter før objektet de peker på:** 1 093 (03.12.2026), nesten alle med koblingen fra 2022-08-01 og
  fagkoden fra 2023-01-01. Et mønster, ikke enkeltfeil. Verdt å ta opp internt.
- **Like titler på ulike gyldige koder av samme type:** kan fort være tilsiktet. Verdt å ta opp internt.
- **Mangler engelsk eller nordsamisk tittel:** ikke et avvik, men en huskeliste til de fagansvarlige.

## Legge til en ny kontroll

Legg til et kall til `avvik` i `scripts/nattlig-innlasting.sh`, ved siden av de andre:

```bash
avvik "Navn på kontrollen" \
  "Forklaring: hva som er funnet, og hva et menneske bør gjøre." \
  "Kolonne 1,Kolonne 2" "$(kontroll sporr_alle "SELECT ...")"
```

Det siste argumentet er CSV-rader, én per funn, fra en SPARQL-spørring eller et skript. Ingen rader betyr ingen
avvik. `kontroll` foran kommandoen gjør at en feil meldes som feilet kontroll, ikke som ingen avvik. Bruk den også
for skript, for eksempel `$(kontroll "${PYTHON:-python3}" "$REPO/scripts/sjekk-verneverdige.py")`. Komma i verdiene
deler kolonnene. Tegn utenfor ASCII i spørringen bør skrives som escapes (backslash, u og tegnkoden), fordi Git Bash
på Windows ødelegger dem i curl-argumentet. Navnet blir tittelen på issuen, så det bør ikke endres senere: da lukkes den gamle issuen og en ny
opprettes. `scripts/rapporter-avvik.sh` trenger ingen endring. Legg også kontrollen inn i tabellene over.
