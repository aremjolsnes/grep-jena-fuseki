"""Lager læreplanene i Sandkassen som CASE 1.1-pakker (CFPackage), én JSON-fil per LK20-læreplan.

    python -I -X utf8 scripts/lag-case.py --ut <mappe> [--laereplan SAF01-04]

CASE (Competencies and Academic Standards Exchange) er 1EdTechs standard for å utveksle kompetanserammeverk.
Kartleggingen er beskrevet i ontologi/case.ttl og docs/koblinger/case.md. Kort:

- læreplan → CFDocument (én pakke per læreplan, alle statuser);
- kompetansemålsett, kompetansemål og kjerneelement → CFItem;
- hierarkiet → isChildOf; kompetansemål–kjerneelement → isRelatedTo; u:bygger-paa → precedes (motsatt retning);
  u:erstattes-av → replacedBy; kompetansemål → ESCO-ferdighet (urn:graph:koblinger) → isRelatedTo eller exactMatchOf.

Identifikasjon: u:uri (PSI-en) er identiteten. CASE krever en UUID i `identifier`, så den lages av PSI-en med
UUID v5 (URL-navnerommet). Samme PSI gir alltid samme UUID. `uri` er adressen der objektet hentes i CASE-API-et
(CASE_API_URL), fordi CASE krever at `uri` gir CASE-JSON. PSI-en står i officialSourceURL på CFDocument og i en
exactMatchOf-kobling fra hvert CFItem (targetType ext:Grep). Avgjort 2026-12-13.

Skriptet leser bare fra Sandkassen (/ds/query). Det skriver i <mappe>:
    CFPackages/<uuid>.json   én pakke per læreplan
    CFDocuments.json         alle CFDocument, for getAllCFDocuments
    CFItemTypes.json         de tre elementtypene
    laereplaner.json         læreplankode → pakkens UUID
    indeks/<xx>.json         UUID → pakkens UUID for CFItems og CFAssociations, delt på de to første tegnene
                             i UUID-en (256 små filer, slik at et oppslag ikke må laste hele indeksen)

Pakkene publiseres i grenen case-pakker av den nattlige jobben (.github/workflows/ingest-data.yml), og
sparql-workbench serverer dem som CASE-API på /ims/case/v1p1/.

Alle pakker kontrolleres (påkrevde felt, UUID-mønster, unike id-er). Feil gir exit-kode 1.
"""
import argparse, collections, json, os, re, sys, urllib.parse, urllib.request, uuid

URL = os.environ.get('FUSEKI_URL', 'https://grep-fuseki-v3.fly.dev').rstrip('/') + '/' + os.environ.get('DATASET', 'ds') + '/query'

API = os.environ.get('CASE_API_URL', 'https://sparql.mjolne.com/ims/case/v1p1').rstrip('/')

CASE_VERSJON = '1.1'
UTGIVER = 'Utdanningsdirektoratet'
NLOD = ('https://data.norge.no/nlod/no/2.0', 'Norsk lisens for offentlige data (NLOD) 2.0')
ESCO_SETNING = ('This service uses the ESCO classification of the European Commission. '
                'Koblingene fra kompetansemål til ESCO-ferdigheter er Grep-sandkassens egne forslag og ikke en del av ESCO.')
# Dato for kartleggingen i ontologi/case.ttl. Brukes som lastChangeDateTime på CFItemTypes.
KARTLEGGING_ENDRET = '2026-12-11T00:00:00Z'

STATUS = {'status_publisert': 'Adopted', 'status_utgaatt': 'Deprecated'}

# educationLevel: CEDS-kodene for trinn, som CASE-verktøyene forstår. Koblet etter skoleår og alder (1. trinn
# begynner det året eleven fyller seks, som amerikansk grade 1), ikke etter innhold. Avgjort 2026-12-11.
# Forberedende opplæring for voksne (FOV) får AE (Adult Education, avgjort 2026-12-13). Opplæring i bedrift får ingen kode.
CEDS = {'aarstrinn%d' % n: '%02d' % n for n in range(1, 11)}
CEDS.update({'vg1': '11', 'vg2': '12', 'vg3': '13', 'paabygning_generell_studiekompetanse': '13',
             'aarstrinn_fov': 'AE'})

ELEMENTTYPER = {
    'kompetansemaalsett': ('http://psi.udir.no/ontologi/kl06/kompetansemaalsett_lk20', 'Competence aim set',
                           'Kompetansemålsett: kompetansemålene i en læreplan etter et trinn eller nivå.', '1'),
    'kompetansemaal': ('http://psi.udir.no/ontologi/kl06/kompetansemaal_lk20', 'Competence aim',
                       'Kompetansemål: det eleven, lærlingen eller lærekandidaten skal kunne.', '2'),
    'kjerneelement': ('http://psi.udir.no/ontologi/kl06/kjerneelement_lk20', 'Core element',
                      'Kjerneelement: det viktigste innholdet i faget.', '1'),
}

UUID_MØNSTER = re.compile(r'^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')
DATO_MØNSTER = re.compile(r'^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d(Z|[+-]\d\d:\d\d)$')

PREFIKS = '''PREFIX u: <http://psi.udir.no/ontologi/kl06/>
PREFIX skos: <http://www.w3.org/2004/02/skos/core#>
'''


def spør(q):
    req = urllib.request.Request(URL, data=urllib.parse.urlencode({'query': PREFIKS + q}).encode(),
                                 headers={'Accept': 'application/sparql-results+json',
                                          'Content-Type': 'application/x-www-form-urlencoded'})
    svar = json.load(urllib.request.urlopen(req, timeout=180))
    return [{k: v['value'] for k, v in b.items()} for b in svar['results']['bindings']]


def case_uuid(psi):
    return str(uuid.uuid5(uuid.NAMESPACE_URL, psi))


def case_tid(verdi):
    """Grep har sist-endret uten tidssone og med sju desimaler. Tidene er UTC (bekreftet 2026-12-11)."""
    if not verdi:
        return ''
    if re.search(r'(Z|[+-]\d\d:\d\d)$', verdi):
        return re.sub(r'\.\d+', '', verdi)
    verdi = verdi.split('.')[0]
    return (verdi + 'T00:00:00' if len(verdi) == 10 else verdi) + 'Z'


# identifier → PSI (eller ekstern URI), slik at koblingenes id-er fortsatt lages av PSI-ene.
PSI_AV = {}


def api_uri(sti, psi):
    return '%s/%s/%s' % (API, sti, case_uuid(psi))


def lenke(psi, tittel, mål=None, sti='CFItems'):
    """LinkURI. Grep-objekter peker til API-et (sti); eksterne (mål satt) beholder sin egen URI."""
    ident = case_uuid(psi)
    PSI_AV[ident] = psi
    l = {'title': tittel, 'identifier': ident, 'uri': psi if mål else api_uri(sti, psi)}
    if mål:
        l['targetType'] = mål
    return l


def grep_lenke(psi, tittel):
    """Lenke til objektet i Grep (PSI-en), for exactMatchOf. Egen UUID, så den ikke blir lik elementets."""
    ident = case_uuid('grep ' + psi)
    PSI_AV[ident] = psi
    return {'title': tittel, 'identifier': ident, 'uri': psi, 'targetType': 'ext:Grep'}


def uten_html(tekst):
    return ' '.join(re.sub(r'<[^>]+>', ' ', tekst).split())


def kobling(type_, fra, til, endret, rekkefølge=None, merknad=None):
    ident = case_uuid('%s %s %s' % (PSI_AV[fra['identifier']], type_, PSI_AV[til['identifier']]))
    a = {'identifier': ident, 'associationType': type_, 'uri': '%s/CFAssociations/%s' % (API, ident),
         'originNodeURI': fra, 'destinationNodeURI': til, 'lastChangeDateTime': endret}
    if rekkefølge is not None:
        a['sequenceNumber'] = rekkefølge
    if merknad:
        a['notes'] = merknad
    return a


def tall(v):
    try:
        return int(float(v))
    except (TypeError, ValueError):
        return None


def hent(laereplan):
    filter_lp = 'FILTER(?lpKode = "%s")' % laereplan.replace('"', '') if laereplan else ''
    lp = spør('''
SELECT ?lp ?lpKode (SAMPLE(?t) AS ?tittel) (MAX(STR(?se)) AS ?endret) (SAMPLE(?sp) AS ?spraak)
       (SAMPLE(?st) AS ?status) (MIN(STR(?gf)) AS ?fra) (MAX(STR(?gt)) AS ?til) WHERE {
  ?lp a u:laereplan_lk20 ; u:kode ?lpKode . %s
  OPTIONAL { ?lp u:tittel ?t FILTER(LANG(?t) = "default") }
  OPTIONAL { ?lp u:sist-endret ?se }
  OPTIONAL { ?lp u:fastsatt-spraak ?f BIND(STRAFTER(STR(?f), "/kl06/") AS ?sp) }
  OPTIONAL { ?lp u:status ?s BIND(STRAFTER(STR(?s), "/status/") AS ?st) }
  OPTIONAL { ?lp u:gyldig-fra ?gf } OPTIONAL { ?lp u:gyldig-til ?gt }
} GROUP BY ?lp ?lpKode''' % filter_lp)
    erstattes = spør('''
SELECT ?lp ?lpKode ?ny ?nyKode WHERE {
  ?lp a u:laereplan_lk20 ; u:kode ?lpKode ; u:erstattes-av ?ny . ?ny u:kode ?nyKode . %s
}''' % filter_lp)
    sett = spør('''
SELECT ?lp ?kms ?kode (SAMPLE(?t) AS ?tittel) (MAX(STR(?se)) AS ?endret) (MIN(?r) AS ?rekkefoelge)
       (GROUP_CONCAT(DISTINCT STR(?trinn); separator="|") AS ?trinnene) WHERE {
  ?kms a u:kompetansemaalsett_lk20 ; u:tilhoerer-laereplan ?lp ; u:kode ?kode .
  ?lp u:kode ?lpKode . %s
  OPTIONAL { ?kms u:tittel ?t FILTER(LANG(?t) = "default") }
  OPTIONAL { ?kms u:sist-endret ?se } OPTIONAL { ?kms u:rekkefoelge ?r }
  OPTIONAL { ?kms u:etter-aarstrinn ?trinn }
} GROUP BY ?lp ?kms ?kode''' % filter_lp)
    mål = spør('''
SELECT ?lp ?kms ?km ?kode (SAMPLE(?t) AS ?tittel) (MAX(STR(?se)) AS ?endret) (MIN(?r) AS ?rekkefoelge) WHERE {
  ?km a u:kompetansemaal_lk20 ; u:tilhoerer-kompetansemaalsett ?kms ; u:kode ?kode .
  ?kms u:tilhoerer-laereplan ?lp . ?lp u:kode ?lpKode . %s
  OPTIONAL { ?km u:tittel ?t FILTER(LANG(?t) = "default") }
  OPTIONAL { ?km u:sist-endret ?se } OPTIONAL { ?km u:rekkefoelge ?r }
} GROUP BY ?lp ?kms ?km ?kode''' % filter_lp)
    kjerne = spør('''
SELECT ?lp ?ke ?kode (SAMPLE(?t) AS ?tittel) (SAMPLE(?b) AS ?beskrivelse) (MAX(STR(?se)) AS ?endret)
       (MIN(?r) AS ?rekkefoelge) WHERE {
  ?ke a u:kjerneelement_lk20 ; u:tilhoerer-laereplan ?lp ; u:kode ?kode .
  ?lp u:kode ?lpKode . %s
  OPTIONAL { ?ke u:tittel ?t FILTER(LANG(?t) = "default") }
  OPTIONAL { ?ke u:beskrivelse ?b FILTER(LANG(?b) = "default") }
  OPTIONAL { ?ke u:sist-endret ?se } OPTIONAL { ?ke u:rekkefoelge ?r }
} GROUP BY ?lp ?ke ?kode''' % filter_lp)
    mål_kjerne = spør('''
SELECT DISTINCT ?km ?ke WHERE {
  ?km a u:kompetansemaal_lk20 ; u:tilknyttede-kjerneelementer ?ke ; u:tilhoerer-laereplan/u:kode ?lpKode . %s
}''' % filter_lp)
    bygger = spør('''
SELECT DISTINCT ?km ?forut ?forutKode WHERE {
  ?km a u:kompetansemaal_lk20 ; u:bygger-paa ?forut ; u:tilhoerer-laereplan/u:kode ?lpKode . %s
  ?forut u:kode ?forutKode .
}''' % filter_lp)
    esco = spør('''
SELECT ?km ?rel ?f (SAMPLE(?l) AS ?navn) WHERE {
  ?km a u:kompetansemaal_lk20 ; u:tilhoerer-laereplan/u:kode ?lpKode . %s
  GRAPH <urn:graph:koblinger> { ?km ?rel ?f }
  VALUES ?rel { skos:exactMatch skos:closeMatch skos:broadMatch skos:narrowMatch skos:relatedMatch }
  OPTIONAL { ?f skos:prefLabel ?l FILTER(LANG(?l) = "nb") }
} GROUP BY ?km ?rel ?f''' % filter_lp)
    return lp, erstattes, sett, mål, kjerne, mål_kjerne, bygger, esco


def elementtype(nøkkel):
    uri, tittel, beskrivelse, nivå = ELEMENTTYPER[nøkkel]
    return {'identifier': case_uuid(uri), 'uri': api_uri('CFItemTypes', uri), 'title': tittel, 'description': beskrivelse,
            'hierarchyCode': nivå, 'lastChangeDateTime': KARTLEGGING_ENDRET}


def typelenke(nøkkel):
    uri, tittel, _, _ = ELEMENTTYPER[nøkkel]
    return tittel, lenke(uri, tittel, sti='CFItemTypes')


def bygg(data):
    lp, erstattes, sett, mål, kjerne, mål_kjerne, bygger, esco = data
    per = collections.defaultdict(lambda: collections.defaultdict(list))
    for r in sett:
        per[r['lp']]['sett'].append(r)
    for r in mål:
        per[r['lp']]['mål'].append(r)
    for r in kjerne:
        per[r['lp']]['kjerne'].append(r)
    ny_av = collections.defaultdict(list)
    for r in erstattes:
        ny_av[r['lp']].append(r)
    ke_av = collections.defaultdict(list)
    for r in mål_kjerne:
        ke_av[r['km']].append(r['ke'])
    forut_av = collections.defaultdict(list)
    for r in bygger:
        forut_av[r['km']].append((r['forut'], r['forutKode']))
    esco_av = collections.defaultdict(list)
    for r in esco:
        esco_av[r['km']].append(r)
    ke_tittel = {r['ke']: r.get('tittel') or r['kode'] for r in kjerne}

    pakker = []
    for d in sorted(lp, key=lambda r: r['lpKode']):
        psi, endret = d['lp'], case_tid(d.get('endret', ''))
        dok_lenke = lenke(psi, d.get('tittel') or d['lpKode'], sti='CFDocuments')
        dok = {'identifier': case_uuid(psi), 'uri': dok_lenke['uri'], 'officialSourceURL': psi,
               'caseVersion': CASE_VERSJON,
               'creator': UTGIVER, 'publisher': UTGIVER, 'title': d.get('tittel') or d['lpKode'],
               'lastChangeDateTime': endret, 'licenseURI': lenke(*NLOD),
               'notes': 'Grep-kode: ' + d['lpKode']}
        if d.get('spraak'):
            dok['language'] = d['spraak']
        if STATUS.get(d.get('status')):
            dok['adoptionStatus'] = STATUS[d['status']]
        if d.get('fra'):
            dok['statusStartDate'] = d['fra'][:10]
        if d.get('til'):
            dok['statusEndDate'] = d['til'][:10]

        items, koblinger, sett_trinn = [], [], {}
        settnavn, settype = typelenke('kompetansemaalsett')
        for s in sorted(per[psi]['sett'], key=lambda r: (tall(r.get('rekkefoelge')) or 0, r['kode'])):
            trinn = sorted({CEDS[t.rsplit('/', 1)[-1]] for t in s.get('trinnene', '').split('|')
                            if t.rsplit('/', 1)[-1] in CEDS})
            sett_trinn[s['kms']] = trinn
            se = case_tid(s.get('endret', '')) or endret
            item = {'identifier': case_uuid(s['kms']), 'uri': api_uri('CFItems', s['kms']), 'fullStatement': s.get('tittel') or s['kode'],
                    'humanCodingScheme': s['kode'], 'CFItemType': settnavn, 'CFItemTypeURI': settype,
                    'educationLevel': trinn, 'lastChangeDateTime': se}
            if dok.get('language'):
                item['language'] = dok['language']
            items.append(item)
            koblinger.append(kobling('exactMatchOf', lenke(s['kms'], item['fullStatement']),
                                     grep_lenke(s['kms'], s['kode']), se))
            koblinger.append(kobling('isChildOf', lenke(s['kms'], item['fullStatement']), dok_lenke, se,
                                     tall(s.get('rekkefoelge'))))

        kenavn, ketype = typelenke('kjerneelement')
        for k in sorted(per[psi]['kjerne'], key=lambda r: (tall(r.get('rekkefoelge')) or 0, r['kode'])):
            ke = case_tid(k.get('endret', '')) or endret
            item = {'identifier': case_uuid(k['ke']), 'uri': api_uri('CFItems', k['ke']), 'fullStatement': k.get('tittel') or k['kode'],
                    'humanCodingScheme': k['kode'], 'CFItemType': kenavn, 'CFItemTypeURI': ketype,
                    'lastChangeDateTime': ke}
            if k.get('beskrivelse'):
                item['notes'] = uten_html(k['beskrivelse'])
            if dok.get('language'):
                item['language'] = dok['language']
            items.append(item)
            koblinger.append(kobling('exactMatchOf', lenke(k['ke'], item['fullStatement']),
                                     grep_lenke(k['ke'], k['kode']), ke))
            koblinger.append(kobling('isChildOf', lenke(k['ke'], item['fullStatement']), dok_lenke, ke,
                                     tall(k.get('rekkefoelge'))))

        kmnavn, kmtype = typelenke('kompetansemaal')
        har_esco, sett_km = False, set()
        for m in sorted(per[psi]['mål'], key=lambda r: (r['kode'], r['kms'])):
            me = case_tid(m.get('endret', '')) or endret
            km_lenke = lenke(m['km'], m['kode'])
            if m['km'] not in sett_km:
                sett_km.add(m['km'])
                item = {'identifier': case_uuid(m['km']), 'uri': api_uri('CFItems', m['km']), 'fullStatement': m.get('tittel') or m['kode'],
                        'humanCodingScheme': m['kode'], 'CFItemType': kmnavn, 'CFItemTypeURI': kmtype,
                        'educationLevel': sett_trinn.get(m['kms'], []), 'lastChangeDateTime': me}
                if dok.get('language'):
                    item['language'] = dok['language']
                items.append(item)
                koblinger.append(kobling('exactMatchOf', km_lenke, grep_lenke(m['km'], m['kode']), me))
                for ke in sorted(ke_av[m['km']]):
                    koblinger.append(kobling('isRelatedTo', km_lenke, lenke(ke, ke_tittel.get(ke, ke)), me))
                for forut, kode in sorted(forut_av[m['km']]):
                    koblinger.append(kobling('precedes', lenke(forut, kode), km_lenke, me,
                                             merknad='u:bygger-paa: %s bygger på %s' % (m['kode'], kode)))
                for e in sorted(esco_av[m['km']], key=lambda r: (r['rel'], r['f'])):
                    rel = e['rel'].rsplit('#', 1)[-1]
                    koblinger.append(kobling('exactMatchOf' if rel == 'exactMatch' else 'isRelatedTo', km_lenke,
                                             lenke(e['f'], e.get('navn') or e['f'], 'ext:ESCO'), me,
                                             merknad='skos:%s. Grep-sandkassens forslag, se docs/koblinger/km-esco.md.' % rel))
                    har_esco = True
            koblinger.append(kobling('isChildOf', km_lenke, lenke(m['kms'], m['kms'].rsplit('/', 1)[-1]), me,
                                     tall(m.get('rekkefoelge'))))

        for r in sorted(ny_av[psi], key=lambda r: r['nyKode']):
            koblinger.append(kobling('replacedBy', dok_lenke, lenke(r['ny'], r['nyKode'], sti='CFDocuments'), endret))
        if har_esco:
            dok['notes'] += '. ' + ESCO_SETNING

        pakke = {'CFDocument': dok, 'CFItems': items, 'CFAssociations': koblinger,
                 'CFDefinitions': {'CFItemTypes': [elementtype(k) for k in ELEMENTTYPER]}}
        pakker.append((d['lpKode'], pakke))
    return pakker


def kontroller(kode, p):
    feil = []

    def sjekk(o, påkrevd, navn):
        for k in påkrevd:
            if o.get(k) in (None, '', []):
                feil.append('%s: %s mangler %s' % (kode, navn, k))
        if 'identifier' in o and not UUID_MØNSTER.match(o['identifier']):
            feil.append('%s: %s har ugyldig UUID' % (kode, navn))
        if 'lastChangeDateTime' in o and not DATO_MØNSTER.match(o['lastChangeDateTime'] or ''):
            feil.append('%s: %s har ugyldig lastChangeDateTime %r' % (kode, navn, o.get('lastChangeDateTime')))

    sjekk(p['CFDocument'], ['identifier', 'uri', 'creator', 'title', 'lastChangeDateTime'], 'CFDocument')
    for i in p['CFItems']:
        sjekk(i, ['identifier', 'uri', 'fullStatement', 'lastChangeDateTime'], i.get('humanCodingScheme', 'CFItem'))
    for a in p['CFAssociations']:
        sjekk(a, ['identifier', 'associationType', 'uri', 'originNodeURI', 'destinationNodeURI', 'lastChangeDateTime'],
              'CFAssociation')
        for n in ('originNodeURI', 'destinationNodeURI'):
            if not all(a[n].get(k) for k in ('title', 'identifier', 'uri')):
                feil.append('%s: CFAssociation %s mangler felt' % (kode, n))
    for t in p['CFDefinitions']['CFItemTypes']:
        sjekk(t, ['identifier', 'uri', 'title', 'description', 'hierarchyCode', 'lastChangeDateTime'], 'CFItemType')
    ider = [o['identifier'] for o in p['CFItems'] + p['CFAssociations']]
    if len(ider) != len(set(ider)):
        feil.append('%s: %d id-er er brukt mer enn én gang' % (kode, len(ider) - len(set(ider))))
    return feil


def main():
    ap = argparse.ArgumentParser(description=__doc__.split('\n')[0])
    ap.add_argument('--ut', required=True, help='mappen pakkene skrives til')
    ap.add_argument('--laereplan', default='', help='bare én læreplan, for eksempel SAF01-04')
    a = ap.parse_args()

    pakker = bygg(hent(a.laereplan))
    feil = [f for kode, p in pakker for f in kontroller(kode, p)]

    def skriv(navn, data):
        with open(os.path.join(a.ut, navn), 'w', encoding='utf-8') as f:
            json.dump(data, f, ensure_ascii=False, separators=(',', ':'))

    os.makedirs(os.path.join(a.ut, 'CFPackages'), exist_ok=True)
    os.makedirs(os.path.join(a.ut, 'indeks'), exist_ok=True)
    laereplaner, indeks, dokumenter = {}, collections.defaultdict(dict), []
    for kode, p in pakker:
        pid = p['CFDocument']['identifier']
        skriv(os.path.join('CFPackages', pid + '.json'), p)
        dokumenter.append(p['CFDocument'])
        laereplaner[kode] = pid
        for o in p['CFItems'] + p['CFAssociations']:
            indeks[o['identifier'][:2]].setdefault(o['identifier'], pid)
    skriv('CFDocuments.json', {'CFDocuments': dokumenter})
    skriv('CFItemTypes.json', {'CFItemTypes': [elementtype(k) for k in ELEMENTTYPER]})
    skriv('laereplaner.json', laereplaner)
    for del_, innhold in indeks.items():
        skriv(os.path.join('indeks', del_ + '.json'), innhold)

    typer = collections.Counter(k['associationType'] for _, p in pakker for k in p['CFAssociations'])
    print('%d pakker, %d CFItems, %d CFAssociations (%s)' % (
        len(pakker), sum(len(p['CFItems']) for _, p in pakker), sum(typer.values()),
        ', '.join('%s %d' % kv for kv in typer.most_common())))
    if feil:
        print('%d feil:' % len(feil), *feil[:50], sep='\n', file=sys.stderr)
        sys.exit(1)


if __name__ == '__main__':
    main()
