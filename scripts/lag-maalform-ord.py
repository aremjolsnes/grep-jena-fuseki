#!/usr/bin/env python3
"""Lager ordlistene for kontrollen «Bokmål og nynorsk blandet» ut fra Grep-dataene selv.

Teller i hvor mange tekster hvert ord forekommer, per språk (dokumentfrekvens: én lang tekst veier ikke mer
enn en kort). Et ord blir kjennetegn for én målform når det er vanlig der og nesten aldri forekommer i den
andre: ord som «fag», «mellom», «bærekraft» og «og» brukes like mye i begge og faller bort, og ord som «eg»
og «jeg» brukes nesten ikke i Grep og kommer aldri med. Kravet er «nesten aldri», ikke «aldri», fordi
feilene kontrollen leter etter, er nettopp slike ord i tekst med feil målform.

LK06 er holdt utenfor (det er historie): typene R3 merker med udir:revisjon udir:LK06.

Bruk:
  python3 scripts/lag-maalform-ord.py DUMPMAPPE            # JSON-LD-filene fra dump/jsonld, pakket ut
Skriver ontologi/maalform-ord.tsv (brukes av nattlig-innlasting.sh) og docs/maalform-ord.md (oversikten).
"""

import json
import re
import sys
from collections import Counter
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
LK06_TYPER = {"laereplan", "kompetansemaal", "kompetansemaalsett", "hovedomraade", "programfag"}
PAR = {"nob": "nno", "nno": "nob"}
MIN_TEKSTER = 30  # ordet må stå i minst så mange tekster i sin egen målform
MIN_FORHOLD = 100  # og være minst så mange ganger vanligere der enn i den andre
MAKS_ORD = 40  # per målform, de vanligste først
# Ord som også er riktige i den andre målformen, selv om de sjelden står der i Grep (gir feiltreff i kontrollen).
# «et» er også nynorsk: verbet å ete («maten vi et»). Undersøkt 03.12.2026.
UNNTAK = {"nob": {"et"}, "nno": set()}
ORD = re.compile(r"[a-zæøåéèêóòôüäö]+(?:-[a-zæøåéèêóòôüäö]+)*")
HTML = re.compile(r"<[^>]*>|&[a-z]+;|&#[0-9]+;")


def sparql_ascii(tekst: str) -> str:
    """Ordet med SPARQL-escapes for tegn utenfor ASCII, så spørringen er ren ASCII (Git Bash på Windows
    ødelegger slike tegn i curl-argumentet)"""
    return "".join(c if ord(c) < 128 else chr(92) + "u%04X" % ord(c) for c in tekst)


def tekster(node):
    """Alle språkmerkede tekster i et JSON-LD-objekt: (språk, verdi)"""
    if isinstance(node, dict):
        if "spraak" in node and isinstance(node.get("verdi"), str):
            yield node["spraak"], node["verdi"]
        for v in node.values():
            yield from tekster(v)
    elif isinstance(node, list):
        for v in node:
            yield from tekster(v)


def main(mappe: Path):
    df = {"nob": Counter(), "nno": Counter()}
    antall = Counter()
    for fil in sorted(mappe.rglob("*.jsonld")):
        data = json.loads(fil.read_text(encoding="utf-8-sig"))
        if data.get("grepType", "").rsplit("/", 1)[-1] in LK06_TYPER:
            continue
        for spraak, verdi in tekster(data):
            if spraak not in df:
                continue
            antall[spraak] += 1
            df[spraak].update(set(ORD.findall(HTML.sub(" ", verdi).lower())))

    kjennetegn = {}
    for spraak, andre in PAR.items():
        kandidater = []
        for ord_, n in df[spraak].items():
            m = df[andre][ord_]
            if n >= MIN_TEKSTER and n >= MIN_FORHOLD * m and ord_ not in UNNTAK[spraak]:
                # Andel av tekstene i hver målform, så de to målformene kan sammenlignes
                kandidater.append((n / antall[spraak], ord_, n, m))
        kandidater.sort(reverse=True)
        kjennetegn[spraak] = kandidater[:MAKS_ORD]

    tsv = REPO / "ontologi" / "maalform-ord.tsv"
    with tsv.open("w", encoding="utf-8", newline="\n") as f:
        f.write("# Laget av scripts/lag-maalform-ord.py. Ord som kjennetegner én målform i Grep-dataene.\n")
        f.write("# spraak\tord\ttekster_i_egen\ttekster_i_andre\tord_i_sparql\n")
        for spraak in ("nob", "nno"):
            for _, ord_, n, m in kjennetegn[spraak]:
                f.write(f"{spraak}\t{ord_}\t{n}\t{m}\t{sparql_ascii(ord_)}\n")

    md = REPO / "docs" / "maalform-ord.md"
    with md.open("w", encoding="utf-8", newline="\n") as f:
        f.write("# Ord som kjennetegner bokmål og nynorsk i Grep\n\n")
        f.write(
            "Laget av `scripts/lag-maalform-ord.py` ut fra Grep-dataene selv, og brukt av kontrollen "
            "«Bokmål og nynorsk blandet» (se [kontroller.md](kontroller.md)). Et ord er med når det står i minst "
            f"{MIN_TEKSTER} tekster på sin målform og er minst {MIN_FORHOLD} ganger vanligere der enn i den andre. "
            "Ord som brukes i begge målformene (fag, mellom, bærekraft, og), faller dermed bort. LK06 er holdt "
            f"utenfor. Grunnlaget er {antall['nob']} tekster på bokmål og {antall['nno']} på nynorsk.\n\n"
        )
        for spraak, navn, andre in (("nob", "Bokmål", "nynorsk"), ("nno", "Nynorsk", "bokmål")):
            f.write(f"## {navn}\n\n| Ord | Tekster på {navn.lower()} | Tekster på {andre} |\n| --- | ---: | ---: |\n")
            for _, ord_, n, m in kjennetegn[spraak]:
                f.write(f"| {ord_} | {n} | {m} |\n")
            f.write("\n")
    print(f"{antall['nob']} tekster på bokmål, {antall['nno']} på nynorsk")
    for spraak in ("nob", "nno"):
        print(spraak, " ".join(f"{o}({n}/{m})" for _, o, n, m in kjennetegn[spraak]))


if __name__ == "__main__":
    main(Path(sys.argv[1]))
