# Ord som kjennetegner bokmål og nynorsk i Grep

Laget av `scripts/lag-maalform-ord.py` ut fra Grep-dataene selv, og brukt av kontrollen «Bokmål og nynorsk blandet» (se [kontroller.md](kontroller.md)). Et ord er med når det står i minst 30 tekster på sin målform og er minst 100 ganger vanligere der enn i den andre. Ord som brukes i begge målformene (fag, mellom, bærekraft, og), faller dermed bort. Til slutt er hvert ord slått opp i ordboka for den andre målformen ([ord.uib.no](https://ord.uib.no), med bøyde former), og ord som er tillatte former der, er tatt ut. LK06 er holdt utenfor. Grunnlaget er 49231 tekster på bokmål og 30167 på nynorsk.

## Bokmål

| Ord | Tekster på bokmål | Tekster på nynorsk |
| --- | ---: | ---: |
| fra | 4007 | 35 |
| en | 3908 | 8 |
| videre | 3755 | 19 |
| muntlig | 3750 | 7 |
| hvordan | 3379 | 1 |
| handler | 2839 | 3 |
| gjøre | 2831 | 3 |
| innebærer | 2636 | 0 |
| opplæringen | 2455 | 0 |
| de (homograf: på nynorsk bare 2. person flertall, bokmål «dere», som Grep nesten aldri bruker; skal alltid ses på) | 2437 | 5 |
| elevene | 2420 | 1 |
| rede | 2345 | 3 |
| være (homograf: i Nynorskordboka bare substantivet («det å vere») og adjektivet vær, ikke verbet) | 2208 | 18 |
| skriftlig | 2071 | 11 |
| mulighet | 1877 | 0 |
| egen (homograf: i Nynorskordboka bare adjektivet egen («sta»)) | 1841 | 0 |
| ferdigheter | 1830 | 0 |
| ikke | 1763 | 1 |
| utvikler | 1558 | 3 |
| hva | 1513 | 0 |
| sammenhenger | 1468 | 0 |
| læreren | 1460 | 0 |
| forståelse | 1420 | 0 |
| tenkning | 1415 | 0 |
| faglig | 1347 | 0 |
| eget (homograf: i Nynorskordboka bare en form av substantivet eg) | 1319 | 0 |
| faglige | 1245 | 0 |
| valg | 1215 | 0 |
| veiledning | 1131 | 0 |
| underveisvurderingen | 1092 | 0 |
| gjeldende | 1063 | 0 |
| veiledningen | 1053 | 0 |
| knyttet | 1012 | 0 |
| kilder | 1003 | 0 |

## Nynorsk

| Ord | Tekster på nynorsk | Tekster på bokmål |
| --- | ---: | ---: |
| munnleg | 2400 | 1 |
| vidare | 1802 | 0 |
| korleis | 1677 | 0 |
| ein | 1373 | 0 |
| gjere | 1315 | 0 |
| frå | 1296 | 9 |
| handlar | 1294 | 0 |
| dei | 1270 | 1 |
| skriftleg | 1210 | 2 |
| inneber | 1166 | 2 |
| eit | 1131 | 0 |
| kva | 1097 | 0 |
| vere | 1073 | 0 |
| elevane | 1032 | 0 |
| leggje | 969 | 0 |
| ferdigheiter | 839 | 0 |
| setje | 838 | 0 |
| samanhengar | 796 | 0 |
| planleggje | 744 | 0 |
| utviklar | 716 | 0 |
| forståing | 707 | 0 |
| læraren | 699 | 0 |
| fremje | 676 | 0 |
| tekstar | 673 | 1 |
| faglege | 581 | 0 |
| undervegsvurderinga | 501 | 0 |
| påverkar | 487 | 0 |
| fagleg | 484 | 0 |
| tverrfagleg | 463 | 1 |

## Tatt ut fordi de er tillatte former i den andre målformen

- **Bokmål, tillatt på nynorsk:** tekster, legge, egne, planlegge, fremme
- **Nynorsk, tillatt på bokmål:** òg, eigne, utviklinga, eiga, eige, rettleiing, høve, rettleiinga, val, ei, løyse

