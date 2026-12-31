# Test podaci za ploču DE1-SoC (nonrestoring_divider_board)

Ploča: DE1-SoC (5CSEMA5F31C6), program `nonrestoring_divider_board.sof`, test izvršen 2026-12-23. Očekivane vrijednosti izračunate su nezavisnim referentnim modelom (cjelobrojno dijeljenje), a dijeljenje nulom daje količnik `0xFFFFFFFF` i ostatak `dijeljenik(15 downto 0)`.

Unos: poslije reseta (KEY3) pet puta postavi SW9..SW0 na navedenu vrijednost pa pritisni KEY0. Zatim KEY1 (start), pa KEY2 za listanje stranica 0..8 (HEX5..HEX0, šest heksadecimalnih cifara).
Stranice: 0/2/4 = q[31:8] za basic/area/speed, 1/3/5 = q[7:0] & r za basic/area/speed, 6 = dijeljenik[31:8], 7 = dijeljenik[7:0] & djelitelj, 8 = latencije speed/area/basic.
Poslije rezultata: LEDR9 = 1 (match), LEDR8 = 0, LEDR7..5 = 111, LEDR4 = 1, LEDR3..0 = broj stranice.

# Dio 1: obavezni slučajevi

## 1. obican: 0x12345678 / 0x0abc

- Rezultat na ploči (2026-12-23): **prošlo**, provjerene stranice (0, 1, 6, 7 i 8) i LED diode poklopile su se s očekivanim; fotografije: `65_review_board_obican_str0/1/6/7/8.png`
- dijeljenik = 305419896, djelitelj = 2748; očekivano: količnik = 0x0001b226 (111142), ostatak = 0x0690 (1680)
- SW9..SW0 po pritisku KEY0: `0000010010`, `0011010001`, `0101100111`, `1000000010`, `1010111100`
- stranice: 0=`0001B2` 1=`260690` | 2=`0001B2` 3=`260690` | 4=`0001B2` 5=`260690` | 6=`123456` 7=`780ABC` | 8=`202121`

## 2. maksimum: 0xffffffff / 0xffff

- Rezultat na ploči (2026-12-23): **prošlo**, provjerene stranice (0, 1, 6, 7 i 8) i LED diode poklopile su se s očekivanim; fotografije: `65_review_board_maksimum_str0/1/8.png`
- dijeljenik = 4294967295, djelitelj = 65535; očekivano: količnik = 0x00010001 (65537), ostatak = 0x0000 (0)
- SW9..SW0 po pritisku KEY0: `0011111111`, `1111111111`, `1111111111`, `1111111111`, `1111111111`
- stranice: 0=`000100` 1=`010000` | 2=`000100` 3=`010000` | 4=`000100` 5=`010000` | 6=`FFFFFF` 7=`FFFFFF` | 8=`202121`

## 3. dijeljenje nulom: 0xdeadbeef / 0x0000

- Rezultat na ploči (2026-12-23): **prošlo**, provjerene stranice (0, 1, 6, 7 i 8) i LED diode poklopile su se s očekivanim; fotografije: `65_review_board_dijeljenje_nulom_str8.png`
- dijeljenik = 3735928559, djelitelj = 0; očekivano: količnik = 0xffffffff (4294967295), ostatak = 0xbeef (48879)
- SW9..SW0 po pritisku KEY0: `0011011110`, `1010110110`, `1111101110`, `1111000000`, `0000000000`
- stranice: 0=`FFFFFF` 1=`FFBEEF` | 2=`FFFFFF` 3=`FFBEEF` | 4=`FFFFFF` 5=`FFBEEF` | 6=`DEADBE` 7=`EF0000` | 8=`200000`

## 4. djelitelj 1: 0x80000001 / 0x0001

- Rezultat na ploči (2026-12-23): **prošlo**, provjerene stranice (0, 1, 6, 7 i 8) i LED diode poklopile su se s očekivanim; fotografije: `65_review_board_djelitelj1_str0/1/8.png`
- dijeljenik = 2147483649, djelitelj = 1; očekivano: količnik = 0x80000001 (2147483649), ostatak = 0x0000 (0)
- SW9..SW0 po pritisku KEY0: `0010000000`, `0000000000`, `0000000000`, `0001000000`, `0000000001`
- stranice: 0=`800000` 1=`010000` | 2=`800000` 3=`010000` | 4=`800000` 5=`010000` | 6=`800000` 7=`010001` | 8=`202121`

## 5. djeljenik manji od djelitelja: 0x00000005 / 0x0007

- Rezultat na ploči (2026-12-23): **prošlo**, provjerene stranice (0, 1, 6, 7 i 8) i LED diode poklopile su se s očekivanim; fotografije: `65_review_board_manji_djeljenik_str0/1/8.png`
- dijeljenik = 5, djelitelj = 7; očekivano: količnik = 0x00000000 (0), ostatak = 0x0005 (5)
- SW9..SW0 po pritisku KEY0: `0000000000`, `0000000000`, `0000000000`, `0101000000`, `0000000111`
- stranice: 0=`000000` 1=`000005` | 2=`000000` 3=`000005` | 4=`000000` 5=`000005` | 6=`000000` 7=`050007` | 8=`202121`

## 6. decimalni primjer 1000000 / 1000: 0x000f4240 / 0x03e8

- Rezultat na ploči (2026-12-23): **prošlo**, provjerene stranice (0, 1, 6, 7 i 8) i LED diode poklopile su se s očekivanim; fotografije: `65_review_board_decimalni_str0/1/8.png`
- dijeljenik = 1000000, djelitelj = 1000; očekivano: količnik = 0x000003e8 (1000), ostatak = 0x0000 (0)
- SW9..SW0 po pritisku KEY0: `0000000000`, `0000111101`, `0000100100`, `0000000000`, `1111101000`
- stranice: 0=`000003` 1=`E80000` | 2=`000003` 3=`E80000` | 4=`000003` 5=`E80000` | 6=`000F42` 7=`4003E8` | 8=`202121`

# Dio 2: dodatni granični i slučajni slučajevi

## 7. sve jedinice / 1: 0xffffffff / 0x0001

- Rezultat na ploči (2026-12-23): **prošlo**, provjerene stranice (0, 1, 6, 7 i 8) i LED diode poklopile su se s očekivanim; fotografije: `65_review_board_nova_operacija_str0/1.png`
- dijeljenik = 4294967295, djelitelj = 1; očekivano: količnik = 0xffffffff (4294967295), ostatak = 0x0000 (0)
- SW9..SW0 po pritisku KEY0: `0011111111`, `1111111111`, `1111111111`, `1111000000`, `0000000001`
- stranice: 0=`FFFFFF` 1=`FF0000` | 2=`FFFFFF` 3=`FF0000` | 4=`FFFFFF` 5=`FF0000` | 6=`FFFFFF` 7=`FF0001` | 8=`202121`

## 8. FFFF0000 / FFFF (tacan umnozak): 0xffff0000 / 0xffff

- Rezultat na ploči: nije testirano (opcioni slučaj)
- dijeljenik = 4294901760, djelitelj = 65535; očekivano: količnik = 0x00010000 (65536), ostatak = 0x0000 (0)
- SW9..SW0 po pritisku KEY0: `0011111111`, `1111111100`, `0000000000`, `0000111111`, `1111111111`
- stranice: 0=`000100` 1=`000000` | 2=`000100` 3=`000000` | 4=`000100` 5=`000000` | 6=`FFFF00` 7=`00FFFF` | 8=`202121`

## 9. 0000FFFF / FFFF (q=1, r=0): 0x0000ffff / 0xffff

- Rezultat na ploči: nije testirano (opcioni slučaj)
- dijeljenik = 65535, djelitelj = 65535; očekivano: količnik = 0x00000001 (1), ostatak = 0x0000 (0)
- SW9..SW0 po pritisku KEY0: `0000000000`, `0000000011`, `1111111111`, `1111111111`, `1111111111`
- stranice: 0=`000000` 1=`010000` | 2=`000000` 3=`010000` | 4=`000000` 5=`010000` | 6=`0000FF` 7=`FFFFFF` | 8=`202121`

## 10. 00010000 / FFFF (q=1, r=1): 0x00010000 / 0xffff

- Rezultat na ploči: nije testirano (opcioni slučaj)
- dijeljenik = 65536, djelitelj = 65535; očekivano: količnik = 0x00000001 (1), ostatak = 0x0001 (1)
- SW9..SW0 po pritisku KEY0: `0000000000`, `0000000100`, `0000000000`, `0000111111`, `1111111111`
- stranice: 0=`000000` 1=`010001` | 2=`000000` 3=`010001` | 4=`000000` 5=`010001` | 6=`000100` 7=`00FFFF` | 8=`202121`

## 11. 80000000 / 8000 (stepen dvojke): 0x80000000 / 0x8000

- Rezultat na ploči: nije testirano (opcioni slučaj)
- dijeljenik = 2147483648, djelitelj = 32768; očekivano: količnik = 0x00010000 (65536), ostatak = 0x0000 (0)
- SW9..SW0 po pritisku KEY0: `0010000000`, `0000000000`, `0000000000`, `0000100000`, `0000000000`
- stranice: 0=`000100` 1=`000000` | 2=`000100` 3=`000000` | 4=`000100` 5=`000000` | 6=`800000` 7=`008000` | 8=`202121`

## 12. 7FFFFFFF / 2: 0x7fffffff / 0x0002

- Rezultat na ploči: nije testirano (opcioni slučaj)
- dijeljenik = 2147483647, djelitelj = 2; očekivano: količnik = 0x3fffffff (1073741823), ostatak = 0x0001 (1)
- SW9..SW0 po pritisku KEY0: `0001111111`, `1111111111`, `1111111111`, `1111000000`, `0000000010`
- stranice: 0=`3FFFFF` 1=`FF0001` | 2=`3FFFFF` 3=`FF0001` | 4=`3FFFFF` 5=`FF0001` | 6=`7FFFFF` 7=`FF0002` | 8=`202121`

## 13. djeljenik = djelitelj: 0x00001234 / 0x1234

- Rezultat na ploči: nije testirano (opcioni slučaj)
- dijeljenik = 4660, djelitelj = 4660; očekivano: količnik = 0x00000001 (1), ostatak = 0x0000 (0)
- SW9..SW0 po pritisku KEY0: `0000000000`, `0000000000`, `0100100011`, `0100000100`, `1000110100`
- stranice: 0=`000000` 1=`010000` | 2=`000000` 3=`010000` | 4=`000000` 5=`010000` | 6=`000012` 7=`341234` | 8=`202121`

## 14. djeljenik = djelitelj - 1: 0x00000abb / 0x0abc

- Rezultat na ploči (2026-12-23): **prošlo**, provjerene stranice (0, 1, 6, 7 i 8) i LED diode poklopile su se s očekivanim; bez fotografije
- dijeljenik = 2747, djelitelj = 2748; očekivano: količnik = 0x00000000 (0), ostatak = 0x0abb (2747)
- SW9..SW0 po pritisku KEY0: `0000000000`, `0000000000`, `0010101011`, `1011000010`, `1010111100`
- stranice: 0=`000000` 1=`000ABB` | 2=`000000` 3=`000ABB` | 4=`000000` 5=`000ABB` | 6=`00000A` 7=`BB0ABC` | 8=`202121`

## 15. djeljenik 0: 0x00000000 / 0xffff

- Rezultat na ploči: nije testirano (opcioni slučaj)
- dijeljenik = 0, djelitelj = 65535; očekivano: količnik = 0x00000000 (0), ostatak = 0x0000 (0)
- SW9..SW0 po pritisku KEY0: `0000000000`, `0000000000`, `0000000000`, `0000111111`, `1111111111`
- stranice: 0=`000000` 1=`000000` | 2=`000000` 3=`000000` | 4=`000000` 5=`000000` | 6=`000000` 7=`00FFFF` | 8=`202121`

## 16. 1 / 1: 0x00000001 / 0x0001

- Rezultat na ploči: nije testirano (opcioni slučaj)
- dijeljenik = 1, djelitelj = 1; očekivano: količnik = 0x00000001 (1), ostatak = 0x0000 (0)
- SW9..SW0 po pritisku KEY0: `0000000000`, `0000000000`, `0000000000`, `0001000000`, `0000000001`
- stranice: 0=`000000` 1=`010000` | 2=`000000` 3=`010000` | 4=`000000` 5=`010000` | 6=`000000` 7=`010001` | 8=`202121`

## 17. 1000000007 / 65521 (prost): 0x3b9aca07 / 0xfff1

- Rezultat na ploči: nije testirano (opcioni slučaj)
- dijeljenik = 1000000007, djelitelj = 65521; očekivano: količnik = 0x00003b9e (15262), ostatak = 0x4849 (18505)
- SW9..SW0 po pritisku KEY0: `0000111011`, `1001101011`, `0010100000`, `0111111111`, `1111110001`
- stranice: 0=`00003B` 1=`9E4849` | 2=`00003B` 3=`9E4849` | 4=`00003B` 5=`9E4849` | 6=`3B9ACA` 7=`07FFF1` | 8=`202121`

## 18. slucajni 1: 0x6a2ca9a3 / 0x49f2

- Rezultat na ploči (2026-12-23): **prošlo**, provjerene stranice (0, 1, 6, 7 i 8) i LED diode poklopile su se s očekivanim; bez fotografije
- dijeljenik = 1781311907, djelitelj = 18930; očekivano: količnik = 0x00016f93 (94099), ostatak = 0x45ad (17837)
- SW9..SW0 po pritisku KEY0: `0001101010`, `0010110010`, `1010011010`, `0011010010`, `0111110010`
- stranice: 0=`00016F` 1=`9345AD` | 2=`00016F` 3=`9345AD` | 4=`00016F` 5=`9345AD` | 6=`6A2CA9` 7=`A349F2` | 8=`202121`

## 19. slucajni 2: 0x49a6b7ec / 0x83a6

- Rezultat na ploči: nije testirano (opcioni slučaj)
- dijeljenik = 1235662828, djelitelj = 33702; očekivano: količnik = 0x00008f38 (36664), ostatak = 0x319c (12700)
- SW9..SW0 po pritisku KEY0: `0001001001`, `1010011010`, `1101111110`, `1100100000`, `1110100110`
- stranice: 0=`00008F` 1=`38319C` | 2=`00008F` 3=`38319C` | 4=`00008F` 5=`38319C` | 6=`49A6B7` 7=`EC83A6` | 8=`202121`

## 20. slucajni 3: 0xd83f117e / 0x384f

- Rezultat na ploči: nije testirano (opcioni slučaj)
- dijeljenik = 3628011902, djelitelj = 14415; očekivano: količnik = 0x0003d723 (251683), ostatak = 0x05b1 (1457)
- SW9..SW0 po pritisku KEY0: `0011011000`, `0011111100`, `0100010111`, `1110001110`, `0001001111`
- stranice: 0=`0003D7` 1=`2305B1` | 2=`0003D7` 3=`2305B1` | 4=`0003D7` 5=`2305B1` | 6=`D83F11` 7=`7E384F` | 8=`202121`

# Dio 3: ispitivanje ponašanja (tasteri, reset, prekidači)

**Rezultat na ploči (2026-12-23): svih 13 testova je prošlo.** Fotografije: `65_review_board_reset_poslije_rezultata.png` (test 1), `65_review_board_vise_od_5_unosa_str6/7.png` (test 9; poslije šestog unosa stranica 6 = `3D0900`, stranica 7 = `0FA3E8`, što odgovara pomjeranju registra za još 10 bita), `65_review_board_manje_od_5_unosa_str7.png` i `..._str1.png` (test 10), `65_review_board_nova_operacija_str0/1.png` (test 12).

Za svaki test zapiši šta si vidio (prošlo / nije prošlo) i fotografiši bar one označene sa FOTO.

| # | Postupak | Očekivano |
| --- | --- | --- |
| 1 | Reset poslije rezultata (FOTO): Napravi bilo koji slučaj iz dijela 1, pa pritisni i pusti KEY3. | Stranica 0 (LEDR3..0 = 0000), sve LED diode gašene osim eventualno LEDR4 (all_ready = 1), svi rezultati i operandi na 0 (stranice 0 do 7 pokazuju 000000), latencije vjerovatno 000000. |
| 2 | Start odmah poslije reseta (FOTO): Poslije reseta bez unosa operanada pritisni KEY1. | Operandi su 0 / 0, dakle dijeljenje nulom: stranica 0 = `FFFFFF`, stranica 1 = `FF0000`, stranica 6 i 7 = `000000`, stranica 8 = `200000`, LEDR9 = 1. |
| 3 | Držanje KEY3 (reset) i pritisak ostalih tastera: Drži KEY3 pritisnut, pritišći KEY0, KEY1 i KEY2, pa pusti KEY3. | Nijedan pritisak tokom reseta ne smije imati efekta: poslije puštanja operandi su 0, stranica 0, nijedna zastavica (LEDR7..5 = 000). |
| 4 | Taster držan kroz reset: Drži KEY1 pritisnut, pritisni i pusti KEY3, pa pusti KEY1. | Nema starta: LEDR7..5 = 000, LEDR9 = 0 (board_sync ne daje impuls za taster držan kroz reset). |
| 5 | Držanje KEY0 (load): Unesi operand do 4 pritiska, pa na petom drži KEY0 pritisnut nekoliko sekundi. | Samo jedan pomak (jedan impuls po pritisku), isto kao jedan kratak pritisak. |
| 6 | Držanje KEY1 (start): Unesi slučaj iz dijela 1 i drži KEY1 pritisnut nekoliko sekundi. | Jedan start; rezultat tačan, nema ponovnog pokretanja. |
| 7 | Držanje KEY2 (stranica): Drži KEY2 pritisnut nekoliko sekundi. | Stranica se promijeni samo za jedan korak. |
| 8 | Prebacivanje prekidača bez KEY0: Promijeni SW9..SW0 kako hoćeš, bez pritiska KEY0, pa pogledaj stranice 6 i 7. | Operandi se ne mijenjaju; mijenja se samo pritiskom na KEY0. |
| 9 | Više od 5 unosa: Poslije reseta pritisni KEY0 šest ili sedam puta sa različitim vrijednostima prekidača. | Operand su posljednjih 5 unosa (stariji se istiskuju); provjeri na stranicama 6 i 7. |
| 10 | Manje od 5 unosa (FOTO): Poslije reseta unesi samo posljednja dva pritiska iz slučaja 1: `1000000010`, `1010111100`. | Dijeljenik = 0x00000008, djelitelj = 0x0ABC: stranica 6 = `000000`, stranica 7 = `080ABC`, rezultat q = 0, r = 8. |
| 11 | Prolazak kroz sve stranice: Pritisni KEY2 devet puta zaredom. | Stranice 0, 1, ..., 8, pa nazad na 0 (LEDR3..0 broji 0000 do 1000, pa 0000). |
| 12 | Nova operacija poslije rezultata: Poslije rezultata, bez reseta, unesi novi slučaj i pritisni KEY1. | Zastavice LEDR7..5 se brišu startom i ponovo postavljaju; rezultati su novi; LEDR9 = 1. |
| 13 | Brzo ponavljanje starta: Poslije unosa pritisni KEY1 mnogo puta zaredom. | Svaki start daje isti tačan rezultat; ništa se ne kvari. |

**Napomena za recenziju:** jedna operacija traje manje od 1 µs (33 do 34 takta na 50 MHz), pa se reset usred računanja ni start dok je djelilac zauzet ne mogu izazvati ručno. Ti slučajevi su pokriveni simulacijom (testbench) i to treba reći u recenziji.
