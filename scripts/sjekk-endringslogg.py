"""Sjekker at det endringsloggen hos Udir sier, faktisk står i dataene.

Hver endring i https://data.udir.no/kl06/v201906/endringer har en kommentar fra den som gjorde den, for eksempel
«Lagt til engelsk tittel.» eller «Settes utgått». Skriptet kjenner igjen de vanligste kommentarene og sjekker
dem mot Grep-dataene i sandkassen: at den engelske tittelen finnes, at statusen er utgått, og så videre.
Kommentarer det ikke kjenner igjen, sjekkes bare for at objektet finnes.

Bare endringer fra de siste ENDRINGSLOGG_DAGER dagene ses på (standard 30), så funnene forsvinner av seg selv etter
hvert. For hvert objekt teller bare den nyeste endringen av hver slag (er en merkelapp lagt til og senere fjernet,
gjelder det siste). Endringer som er nyere enn dumpen som er lastet inn, hoppes over: de er ikke med ennå.

Skriver CSV-rader (uten overskrift) til standard output, slik avvik() i nattlig-innlasting.sh vil ha dem
(avvik() deler på komma, så kommentaren får ‚ i stedet for komma):

    python3 scripts/sjekk-endringslogg.py          # Kode,Endret,Kommentar,Avvik

Miljøvariabler: FUSEKI_URL (standard: sandkassen i prod), DATASET (standard: ds), ENDRINGSLOGG_DAGER (standard 30),
ENDRET_HOS_UDIR (tidspunktet for siste endring i dumpen som er lastet inn, fra nattlig-innlasting.sh; uten den
brukes verdien i urn:graph:meta).
Svarer ikke Udir eller Fuseki, avsluttes skriptet med feil, slik at kontrollen meldes som feilet og ikke som
«ingen avvik».
"""
import datetime as dt
import json
import os
import re
import sys
import urllib.parse
import urllib.request

ENDRINGER_URL = 'https://data.udir.no/kl06/v201906/endringer?antall=500'
U = 'http://psi.udir.no/ontologi/kl06/'
STATUS = 'https://data.udir.no/kl06/v201906/status/status_'
VERNEVERDIG = 'http://psi.udir.no/kl06/verneverdig_tradisjonshaandverk'
UA = 'grep-sandkasse (github.com/aremjolsnes/grep-jena-fuseki)'


def hent_json(url, data=None, headers=None):
    req = urllib.request.Request(url, data=data, headers={'User-Agent': UA, **(headers or {})})
    with urllib.request.urlopen(req, timeout=120) as svar:
        return json.load(svar)


def sporr(sporring):
    base = os.environ.get('FUSEKI_URL', 'https://grep-fuseki-v3.fly.dev').rstrip('/')
    url = f"{base}/{os.environ.get('DATASET', 'ds')}/query"
    data = urllib.parse.urlencode({'query': sporring}).encode()
    svar = hent_json(url, data, {'Accept': 'application/sparql-results+json',
                                 'Content-Type': 'application/x-www-form-urlencoded'})
    return [{k: v['value'] for k, v in rad.items()} for rad in svar['results']['bindings']]


def fakta(urier):
    """Det kontrollene trenger å vite om hvert objekt, i én spørring"""
    verdier = ' '.join(f'<{u}>' for u in urier)
    sporring = f'''
PREFIX u: <{U}>
SELECT ?s (SAMPLE(?st) AS ?status) (GROUP_CONCAT(DISTINCT LANG(?t); separator=" ") AS ?spraak)
       (MAX(?iso) AS ?harIso) (MAX(?vern) AS ?harVern) (MAX(?opl) AS ?harOpl) (MAX(?prog) AS ?harProg)
       (GROUP_CONCAT(DISTINCT SUBSTR(STR(?d), 1, 10); separator=" ") AS ?datoer) WHERE {{
  VALUES ?s {{ {verdier} }}
  GRAPH <urn:graph:grep> {{
    ?s a ?type .
    OPTIONAL {{ ?s u:status ?st }}
    OPTIONAL {{ ?s u:tittel ?t }}
    BIND(EXISTS {{ ?s u:iso-639-2-kode ?i }} AS ?iso)
    BIND(EXISTS {{ ?s u:merkelapper <{VERNEVERDIG}> }} AS ?vern)
    BIND(EXISTS {{ ?s ?p1 ?o1 . ?o1 a u:opplaeringsfag }} AS ?opl)
    BIND(EXISTS {{ ?s ?p2 ?o2 . ?o2 a u:programomraade }} AS ?prog)
    OPTIONAL {{ ?s ?gp ?b . ?b u:gyldig-fra|u:gyldig-til ?d }}
  }}
}} GROUP BY ?s'''
    ut = {}
    for rad in sporr(sporring):
        ut[rad['s']] = {
            'status': rad.get('status', '').replace(STATUS, ''),
            'spraak': set(rad.get('spraak', '').split()),
            'iso': rad.get('harIso') == 'true',
            'verneverdig': rad.get('harVern') == 'true',
            'opplaeringsfag': rad.get('harOpl') == 'true',
            'programomraade': rad.get('harProg') == 'true',
            'datoer': set(rad.get('datoer', '').split()),
        }
    return ut


# (slag, mønster i kommentaren med små bokstaver, sjekk som gir avviket eller None).
# Slaget avgjør hvilke endringer som erstatter hverandre: bare den nyeste av hvert slag per objekt teller.
SJEKKER = [
    ('iso', r'iso-kode', lambda f, m: None if f['iso'] else 'Mangler ISO-kode'),
    ('status', r'settes utgått|satt (som )?utgått',
     lambda f, m: None if f['status'] == 'utgaatt' else f"Status er {f['status']} og ikke utgått"),
    ('eng', r'engelsk (tittel|oversett)|engelsk og|og engelsk',
     lambda f, m: None if 'eng' in f['spraak'] else 'Mangler engelsk tittel'),
    ('sme', r'nordsamisk', lambda f, m: None if 'sme' in f['spraak'] else 'Mangler nordsamisk tittel'),
    ('nno', r'nynorsk tittel', lambda f, m: None if 'nno' in f['spraak'] else 'Mangler nynorsk tittel'),
    ('verneverdig', r'fjernet merkelapp.*verneverdige',
     lambda f, m: 'Har fortsatt merkelappen for verneverdige fag' if f['verneverdig'] else None),
    ('verneverdig', r'(lagt til|lagt inn).*verneverdige',
     lambda f, m: None if f['verneverdig'] else 'Mangler merkelappen for verneverdige fag'),
    ('opplaeringsfag', r'kobling(er)? (til|mot) opplæringsfag',
     lambda f, m: None if f['opplaeringsfag'] else 'Har ingen kobling til opplæringsfag'),
    ('programomraade', r'kobling(er)? (til|mot) programområde',
     lambda f, m: None if f['programomraade'] else 'Har ingen kobling til programområder'),
    ('aarstall', r'var gyldig-(fra|til): ([0-9]{4}-[0-9]{2}-[0-9]{2})',
     lambda f, m: f'Har fortsatt datoen {m.group(2)}' if m.group(2) in f['datoer'] else None),
    ('ny', r'^(ny|nytt|nye) |^fastsatt læreplan',
     lambda f, m: None if f['status'] == 'publisert' else f"Status er {f['status']} og ikke publisert"),
]


def main():
    dager = int(os.environ.get('ENDRINGSLOGG_DAGER', '30'))
    fra = (dt.datetime.now() - dt.timedelta(days=dager)).isoformat()
    til = os.environ.get('ENDRET_HOS_UDIR', '')
    if not til:
        rad = sporr('SELECT ?t WHERE { GRAPH <urn:graph:meta> '
                    '{ <https://grep.udir.no/meta> <https://grep.udir.no/schema/endret-hos-udir> ?t } }')
        til = rad[0]['t'] if rad else ''
    til = til[:19]  # uten brøkdel og tidssone, slik endringsloggen skriver tidspunktene

    endringer = [e for e in hent_json(ENDRINGER_URL)
                 if fra <= e['tidspunkt'] and (not til or e['tidspunkt'][:19] <= til)]
    endringer.sort(key=lambda e: e['tidspunkt'], reverse=True)  # nyeste først
    if not endringer:
        return
    kjent = fakta(sorted({e['uri'] for e in endringer}))

    sett = set()  # (uri, slag) som allerede er avgjort av en nyere endring
    rader = []
    for e in endringer:
        kommentar = re.sub(r'\s+', ' ', (e.get('kommentar') or '').strip())
        f = kjent.get(e['uri'])
        avvik = []
        if f is None:
            if (e['uri'], 'finnes') not in sett:
                avvik.append('Finnes ikke i dataene')
            sett.add((e['uri'], 'finnes'))
        else:
            for slag, monster, sjekk in SJEKKER:
                m = re.search(monster, kommentar.lower())
                if not m or (e['uri'], slag) in sett:
                    continue
                sett.add((e['uri'], slag))
                resultat = sjekk(f, m)
                if resultat:
                    avvik.append(resultat)
        for a in avvik:
            vis = kommentar if len(kommentar) <= 90 else kommentar[:89] + '…'
            rader.append([e['kode'], e['tidspunkt'][:10], vis.replace(',', '‚'), a])

    for rad in sorted(rader, key=lambda r: (r[1], r[0]), reverse=True):
        print(','.join(rad))


if __name__ == '__main__':
    try:
        main()
    except Exception as feil:  # nettverk, JSON, Fuseki: kontrollen skal meldes som feilet
        print(f'sjekk-endringslogg: {feil}', file=sys.stderr)
        sys.exit(1)
