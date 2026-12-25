# Test na ploči DE1-SoC: integer_sqrt_board

Podaci za provjeru kola `integer_sqrt_basic`, `integer_sqrt_area` i `integer_sqrt_speed` na ploči
(top-level entitet `integer_sqrt_board`, projekat se pravi komandom
`quartus_sh -t ../de1-soc/create_project.tcl integer_sqrt_board -compile` iz foldera `assignments/68`).

## Upravljanje

| Taster | Funkcija |
| --- | --- |
| KEY3 | reset (briše operand, vraća na stranicu 0) |
| KEY0 | učitava SW9-SW0 u operand (pomjeranje ulijevo za 10 bita) |
| KEY1 | start za sva tri kola (isti operand) |
| KEY2 | sljedeća stranica displeja; broj stranice je na LEDR3-LEDR0 |

Operand je 32-bitni i unosi se u četiri pritiska na KEY0, od najviših bita nadolje (prvi unos koristi samo SW1-SW0).

## Stranice displeja HEX5-HEX0

| Stranica | Sadržaj |
| --- | --- |
| 0 | `00` i rezultat `integer_sqrt_basic` (16 bita) |
| 1 | `00` i rezultat `integer_sqrt_area` (16 bita) |
| 2 | `00` i rezultat `integer_sqrt_speed` (16 bita) |
| 3 | latencije u taktovima: basic, area, speed (po 8 bita); očekivano `101010` (16 = 0x10) |
| 4 | bitovi 23-0 operanda |
| 5 | `0000` i bitovi 31-24 operanda |

## Postupak

1. Pritisnuti KEY3 (reset).
2. Za svaki red tabele podesiti prekidače na prvi unos i pritisnuti KEY0; isto za 2., 3. i 4. unos.
3. Pritisnuti KEY1 (start).
4. KEY2 redom prikazuje stranice 0-5; pročitati displeje i uporediti s tabelom. Tri rezultata (stranice 0, 1 i 2) moraju biti jednaka, a latencije na stranici 3 moraju biti `101010`.

## Test podaci

| x | x (heks) | 1. unos | 2. unos | 3. unos | 4. unos | HEX5-HEX0 na stranicama 0, 1 i 2 | stranica 4 | stranica 5 |
|---|---|---|---|---|---|---|---|---|
| 0 | `00000000` | `0000000000` | `0000000000` | `0000000000` | `0000000000` | `000000` | `000000` | `000000` |
| 100 | `00000064` | `0000000000` | `0000000000` | `0000000000` | `0001100100` | `00000A` | `000064` | `000000` |
| 65535 | `0000FFFF` | `0000000000` | `0000000000` | `0000111111` | `1111111111` | `0000FF` | `00FFFF` | `000000` |
| 65536 | `00010000` | `0000000000` | `0000000000` | `0001000000` | `0000000000` | `000100` | `010000` | `000000` |
| 1000000 | `000F4240` | `0000000000` | `0000000000` | `1111010000` | `1001000000` | `0003E8` | `0F4240` | `000000` |
| 268435455 | `0FFFFFFF` | `0000000000` | `0011111111` | `1111111111` | `1111111111` | `003FFF` | `FFFFFF` | `00000F` |
| 2147483647 | `7FFFFFFF` | `0000000001` | `1111111111` | `1111111111` | `1111111111` | `00B504` | `FFFFFF` | `00007F` |
| 4294967295 | `FFFFFFFF` | `0000000011` | `1111111111` | `1111111111` | `1111111111` | `00FFFF` | `FFFFFF` | `0000FF` |
| 305419896 | `12345678` | `0000000000` | `0100100011` | `0100010101` | `1001111000` | `004444` | `345678` | `000012` |

Vrijednosti u kolonama unosa su stanje prekidača SW9-SW0 (lijevo je SW9). Očekivani rezultat je
`floor(sqrt(x))`, a posljednje dvije kolone su sadržaj displeja na stranicama 4 i 5 (provjera unosa operanda).

## Fotografije testa na ploči

- `images/68_review_board_100_result.png`: x = 100, stranica 0 (basic), korijen `00000A`
- `images/68_review_board_100_latency.png`: x = 100, stranica 3, latencije `101010`
- `images/68_review_board_65535.png`: x = 65535, stranica 0 (basic), korijen `0000FF`
- `images/68_review_board_65536.png`: x = 65536, stranica 0 (basic), korijen `000100`
- `images/68_review_board_7fffffff.png`: x = 2147483647 (0x7FFFFFFF), stranica 0 (basic), korijen `00B504`
- `images/68_review_board_ffffffff.png`: x = 4294967295 (0xFFFFFFFF), stranica 0 (basic), korijen `00FFFF`
- `images/68_review_board_12345678.png`: x = 305419896 (0x12345678), stranica 0 (basic), korijen `004444`
