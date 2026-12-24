# Matched results

Each cell gives baseline → candidate. A single value means equality at the displayed precision. A dash means no observations. Every policy has 10 independent careers of 50 campaign attempts per revision. Cooldown is on_cooldown.

## Milestones

Median attempt among careers reaching each milestone, followed by count out of ten. Others are censored at 50. p32 is the first shop at or above 32% of total cost. The synthetic p32 allocation can differ.

| Policy | Boss | W1 | W2 | W3 | W4 victory | p32 | Full |
|---|---|---|---|---|---|---|---|
| Never | 3.0 (10) | 4.0 (10) | 15.0 (10) | 50 (3) | 49.0 (2) | 48.5 (8) | – (0) |
| Cooldown | 1.0 (10) | 1.5 (10) | 10.0 (10) | 10.5 (10) → 10.0 (10) | 11.5 (10) → 12.0 (10) | 21.5 (10) → 27.0 (10) | 35.5 (10) → 43 (9) |
| Timed | 1.0 (10) | 1.0 (10) | 7.5 (10) → 9.5 (10) | 9.0 (10) → 10.0 (10) | 10.0 (10) → 11.5 (10) | 21.5 (10) → 27.0 (10) | 39.5 (10) → 46.0 (8) |

## Career results

Winless counts careers. Other counts cover all 500 flights. Timeouts occur after 900 seconds per stage. The validator rejects faults including inconsistent restores and ledger drift.

| Policy | Winless | Wins | Repeat | Defeats | Timeouts | Faults | Restores | Combat min | Cores/min |
|---|---|---|---|---|---|---|---|---|---|
| Never | 8 | 2 | 0 | 498 | 0 | 0 | 554 | 2672.6 | 40.1 |
| Cooldown | 0 | 211 → 194 | 201 → 184 | 288 → 304 | 1 → 2 | 0 | 1197 → 1120 | 5197.8 → 5052.5 | 130.8 → 78.3 |
| Timed | 0 | 177 → 161 | 167 → 151 | 322 → 339 | 1 → 0 | 0 | 1139 → 1055 | 4854.5 → 4572.5 | 108.4 → 77.3 |

Mean paired differences per career and percentile 95% intervals. Resample ten matched career pairs with replacement 10,000 times using seed 108. Small samples limit generalization. Attempts share a wallet.

| Policy | Wins | Spend | Ranks | Longest dry streak |
|---|---|---|---|---|
| Never | +0.00 [+0.00, +0.00] | +0.00 [+0.00, +0.00] | +0.00 [+0.00, +0.00] | +0.00 [+0.00, +0.00] |
| Cooldown | -1.70 [-4.50, +1.50] | -811.60 [-2434.80, +0.00] | -1.00 [-3.00, +0.00] | +0.10 [-0.20, +0.40] |
| Timed | -1.60 [-3.30, +0.00] | -772.20 [-1930.50, +0.00] | -0.80 [-2.00, +0.00] | +0.00 [-0.30, +0.30] |

## Survival

Reached counts flights reaching the first boss. W1–W4 show deaths / entries in that world. A 0/0 cell means no flight entered. Death phase is defined by whether the boss had spawned, regardless of damage source.

| Attempts | n | Reached | First wins | Repeat | Wave deaths | Boss deaths | W1 | W2 | W3 | W4 |
|---|---|---|---|---|---|---|---|---|---|---|
| Never 1-3 | 30 | 13 | 0 | 0 | 20 | 10 | 27/30 | 3/3 | 0/0 | 0/0 |
| Never 4-10 | 70 | 70 | 0 | 0 | 62 | 8 | 8/70 | 62/62 | 0/0 | 0/0 |
| Never 11-20 | 100 | 100 | 0 | 0 | 100 | 0 | 0/100 | 91/100 | 9/9 | 0/0 |
| Never 21-35 | 150 | 150 | 0 | 0 | 150 | 0 | 0/150 | 126/150 | 24/24 | 0/0 |
| Never 36-50 | 150 | 150 | 2 | 0 | 147 | 1 | 1/150 | 97/149 | 49/52 | 1/3 |
| Cooldown 1-3 | 30 | 29 | 0 | 0 | 22 | 8 | 9/30 | 21/21 | 0/0 | 0/0 |
| Cooldown 4-10 | 70 | 70 | 4 → 3 | 2 → 0 | 57 → 65 | 6 → 2 | 3/70 → 0/70 | 53/67 → 61/70 | 5/14 → 3/9 | 2/9 → 3/6 |
| Cooldown 11-20 | 100 | 99 → 100 | 6 → 7 | 21 → 18 | 46 → 42 | 27 → 32 | 26/100 → 27/100 | 35/74 → 34/73 | 3/39 → 6/39 | 9/36 → 7/33 |
| Cooldown 21-35 | 150 | 150 | 0 | 80 → 74 | 59 → 51 | 11 → 24 | 10/150 → 23/150 | 37/140 → 30/127 | 5/103 → 6/97 | 18/98 → 16/91 |
| Cooldown 36-50 | 150 | 150 | 0 | 98 → 92 | 46 → 55 | 6 → 3 | 4/150 → 3/150 | 25/146 → 39/147 | 3/121 → 3/108 | 20/118 → 13/105 |
| Timed 1-3 | 30 | 30 | 1 → 0 | 0 | 24 → 25 | 5 | 5/30 | 23/25 → 25/25 | 1/2 → 0/0 | 0/1 → 0/0 |
| Timed 4-10 | 70 | 70 | 5 → 4 | 0 | 59 → 64 | 5 → 2 | 2/70 → 1/70 | 53/68 → 59/69 | 5/15 → 3/10 | 4/10 → 3/7 |
| Timed 11-20 | 100 | 100 | 4 → 6 | 18 → 12 | 59 → 67 | 19 → 15 | 16/100 → 10/100 | 44/84 → 54/90 | 7/40 → 13/36 | 11/33 → 5/23 |
| Timed 21-35 | 150 | 150 | 0 | 65 → 52 | 80 → 85 | 5 → 13 | 3/150 → 12/150 | 59/147 → 61/138 | 5/88 → 10/77 | 18/83 → 15/67 |
| Timed 36-50 | 150 | 150 | 0 | 84 → 87 | 64 → 60 | 2 → 3 | 1/150 | 39/149 → 46/149 | 3/110 → 3/103 | 23/107 → 13/100 |

## Purchases

Options is the mean number of affordable next ranks after settlement before purchases. Shops count attempts with at least one purchase. Dry is the longest streak without an affordable rank, including carry-in and excluding completed Hangars. Paid is mean percent of full cost after shopping. Full counts attempts ending at maximum, including those already there.

| Attempts | Cores/min | Options | Shops | Ranks bought | Dry | Paid % | Full |
|---|---|---|---|---|---|---|---|
| Never 1-3 | 15.8 | 38.3 | 30 | 221 | 0 | 0.4 | 0 |
| Never 4-10 | 24.6 | 39.4 | 70 | 577 | 0 | 1.9 | 0 |
| Never 11-20 | 41.5 | 22.9 | 100 | 630 | 0 | 6.7 | 0 |
| Never 21-35 | 44.5 | 9.4 | 138 | 209 | 1 | 15.6 | 0 |
| Never 36-50 | 43.7 | 7.2 | 118 | 132 | 2 | 27.2 | 0 |
| Cooldown 1-3 | 27.9 → 18.0 | 40.1 → 39.9 | 30 | 430 → 337 | 0 | 0.8 → 0.6 | 0 |
| Cooldown 4-10 | 39.5 → 30.9 | 34.2 → 38.1 | 69 → 70 | 794 → 719 | 1 → 0 | 4.2 → 2.9 | 0 |
| Cooldown 11-20 | 79.7 → 50.8 | 12.6 → 15.1 | 91 → 96 | 494 → 554 | 1 | 19.4 → 12.2 | 0 |
| Cooldown 21-35 | 133.4 → 79.7 | 6.6 → 8.4 | 115 → 130 | 358 → 360 | 1 | 58.5 → 40.2 | 28 → 0 |
| Cooldown 36-50 | 184.7 → 107.4 | 0.7 → 2.3 | 29 → 75 | 54 → 150 | 1 → 2 | 96.6 → 87.2 | 123 → 69 |
| Timed 1-3 | 26.5 → 17.6 | 40.8 → 40.4 | 30 | 474 → 353 | 0 | 1.0 → 0.6 | 0 |
| Timed 4-10 | 42.7 → 32.6 | 33.5 → 38 | 69 → 70 | 772 → 734 | 1 → 0 | 4.4 → 3.0 | 0 |
| Timed 11-20 | 80.9 → 59.4 | 12.7 → 16.7 | 95 → 100 | 473 → 529 | 2 → 0 | 19.4 → 12.4 | 0 |
| Timed 21-35 | 125.0 → 79.0 | 6.7 → 8.8 | 124 → 140 | 350 → 317 | 1 | 56.9 → 38.6 | 18 → 0 |
| Timed 36-50 | 133.9 → 100.7 | 0.7 → 3.4 | 35 → 100 | 61 → 189 | 1 | 96.6 → 81.9 | 114 → 44 |

## Build decisions

Drafts count hands per combat minute. Seen and adjacent measure the percentage of offered cards previously offered in the same flight and in the immediately preceding hand. Auto shows candidate decisions where the optional helper would have selected the scripted pick, out of all hands. The helper remained off for all policies. Fusions count prompts. Mutations count offered cards and separate lab options. Triggers count engine activations. Bars count distinct unordered sets of active abilities at termination.

| Attempts | Drafts/min | Seen % | Adjacent % | Auto / hands | Fusions | Mutation cards | Lab options | Triggers | Bars |
|---|---|---|---|---|---|---|---|---|---|
| Never 1-3 | 2.0 | 28.4 | 9.2 | 0/195 | 0 | 0 | 9 | 3 | 29 |
| Never 4-10 | 2.4 | 42.3 | 11.1 | 29/825 | 0 | 4 | 108 | 459 | 58 |
| Never 11-20 | 3.4 | 57.3 | 15.0 | 163/1701 | 0 | 29 | 138 | 2806 | 80 |
| Never 21-35 | 3.7 | 61.9 | 15.7 | 333/3049 | 4 | 56 | 264 | 4806 | 118 |
| Never 36-50 | 4.1 | 67.3 | 16.1 | 467/3760 | 12 | 67 | 306 | 9658 | 122 |
| Cooldown 1-3 | 1.9 → 1.8 | 37.3 → 37.1 | 11.3 → 11.8 | 8/282 | 0 | 2 | 30 | 63 | 28 |
| Cooldown 4-10 | 2.8 → 2.6 | 64.9 → 55.1 | 16.2 → 12.9 | 119/1102 | 10 → 3 | 14 → 10 | 132 → 123 | 7894 → 4078 | 62 → 63 |
| Cooldown 11-20 | 3.5 → 2.9 | 75.8 → 71.6 | 19.7 → 17.6 | 367/2667 | 35 → 21 | 26 → 33 | 147 | 18386 → 15232 | 88 → 84 |
| Cooldown 21-35 | 4.8 → 4.1 | 83.8 → 81.9 | 23.7 → 22.4 | 1182/7166 | 148 → 114 | 102 → 78 | 360 → 345 | 61925 → 49624 | 136 → 129 |
| Cooldown 36-50 | 5.7 → 5.6 | 86.3 → 85.5 | 25.8 → 24.8 | 1618/9993 | 212 → 193 | 91 → 92 | 387 → 363 | 78114 → 68771 | 128 |
| Timed 1-3 | 2.1 → 1.7 | 47.9 → 35.5 | 12.2 → 10.5 | 5/283 | 1 → 0 | 0 | 42 | 1309 → 78 | 26 → 27 |
| Timed 4-10 | 2.7 → 2.8 | 62.7 → 56.7 | 15.0 → 13.8 | 155/1188 | 5 → 4 | 17 → 14 | 123 → 117 | 8867 → 5637 | 66 → 64 |
| Timed 11-20 | 3.6 → 3.4 | 74.6 → 71.3 | 18.9 → 17.7 | 396/2662 | 27 → 18 | 40 → 36 | 165 → 180 | 18575 → 13622 | 87 → 82 |
| Timed 21-35 | 4.9 → 4.5 | 82.9 → 80.5 | 23.1 → 21.7 | 1040/6543 | 125 → 90 | 79 → 76 | 342 → 321 | 55875 → 41832 | 130 → 127 |
| Timed 36-50 | 5.7 → 5.6 | 85.5 → 85.1 | 24.7 → 24.0 | 1499/9631 | 195 → 180 | 99 → 97 | 369 → 375 | 74810 → 70799 | 131 → 128 |

## After the first victory

The rotation starts on the next attempt. Budgets and position in the rotation may differ as careers diverge.

| Policy | Difficulty | Wins / flights | Mean clears | Cores/min | Wave deaths | Boss deaths |
|---|---|---|---|---|---|---|
| Never | normal | 0/1 | 1 | 34.5 | 1 | 0 |
| Never | hard | 0/1 | 0 | 23.2 | 0 | 1 |
| Never | insane | – | – | – | 0 | 0 |
| Cooldown | normal | 79/135 → 79/132 | 3.2 | 91.3 → 64.1 | 54 → 49 | 2 → 4 |
| Cooldown | hard | 78/131 → 76/126 | 2.9 | 189.7 → 102.1 | 41 → 40 | 12 → 10 |
| Cooldown | insane | 44/128 → 29/122 | 1.9 → 1.5 | 168.4 → 101.1 | 51 → 46 | 33 → 45 |
| Timed | normal | 76/137 → 75/131 | 3.1 | 78.6 → 61.2 | 59 → 54 | 2 |
| Timed | hard | 76/132 → 63/125 | 2.9 → 2.6 | 152.1 → 101.8 | 51 → 56 | 5 → 6 |
| Timed | insane | 15/128 → 13/124 | 1.4 → 1.3 | 142.3 → 109.6 | 93 → 88 | 20 → 23 |

## Synthetic loadouts

Seven ships × two matched seeds, Rookie and timed casts. The first three panels are empty. Numbers indicate percent of full price. Spread through tools use an 8% ceiling. Baseline through overclock use p32. Archive and Endless use a full Hangar and pursue signals. W2 counts clears. Wins in the last two rows count Archive clears or W10 claims.

| Panel | Spend | W2 | Mean clears | Mean level | Cores/min | Drafts/min | Wins / 14 |
|---|---|---|---|---|---|---|---|
| normal | 0 | 1 | 0.9 | 10.8 | 22.1 → 17.6 | 2.1 | 0 |
| hard | 0 | 0 | 0 | 7.5 | 14.6 → 12.7 | 2.9 | 0 |
| insane | 0 | 0 | 0 | 4.9 | 15.3 | 3.5 | 0 |
| hard32 | 9844 | 10 | 2.6 | 56.6 | 105.3 → 96.3 | 5.4 | 6 |
| insane32 | 9844 | 2 | 1.2 | 31.2 | 150.5 → 138.7 | 5.1 | 2 |
| hard100 | 31437 | 14 | 3.6 | 82.3 | 124.1 → 111.9 | 6.2 | 10 |
| insane100 | 31437 | 6 | 2 | 46.1 | 402.2 → 182.8 | 5.4 | 4 |
| spread | 2471 | 9 | 2.4 | 33.1 | 52.0 | 3.1 | 4 |
| weapons | 2513 | 3 | 1.2 | 20.1 | 25.1 | 3.4 | 0 |
| hull | 2505 | 3 | 1.2 | 15.3 | 27.6 → 23.7 | 2.5 | 0 |
| abilities | 2512 | 4 | 1.4 | 18.9 | 25.4 | 2.8 | 0 |
| salvage | 2514 | 7 | 1.9 | 36.5 | 197.4 → 91.0 | 4.6 | 2 |
| tools | 2473 | 8 | 2.2 | 27.6 | 46.2 | 2.8 | 4 |
| baseline | 9844 | 14 | 3.6 | 72.4 | 67.8 → 64.7 | 5.5 | 10 |
| focused | 9844 | 12 | 2.9 | 60.5 | 49.4 | 5.7 | 7 |
| shielded | 9844 | 7 | 2.3 | 36.9 | 39.8 | 3.7 | 4 |
| engine | 9844 | 13 | 2.9 | 52.6 | 53.1 | 5.0 | 6 |
| bounty | 9844 | 14 | 3.7 | 99.9 | 85.5 | 8.0 | 12 |
| overclock | 9844 | 14 | 3.8 | 80.4 | 62.9 | 6.2 | 12 |
| archive | 31437 | 13 | 4.5 | 80.6 | 198.5 → 78.7 | 5.3 | 12 |
| endless | 31437 | 13 | 7.7 | 138.4 | 489.0 → 199.8 | 5.2 | 7 |

### Wins by ship

Two starts per cell. The small sample is sensitive to individual seeds.

| Ship | baseline | focused | shielded | engine | bounty | overclock | hard32 | insane32 | hard100 | insane100 | archive | endless |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| vanguard | 1 | 2 | 0 | 0 | 2 | 1 | 1 | 0 | 2 | 1 | 1 | 1 |
| kestrel | 2 | 2 | 2 | 2 | 2 | 2 | 0 | 0 | 2 | 1 | 2 | 1 |
| bulwark | 2 | 1 | 1 | 2 | 2 | 2 | 1 | 0 | 1 | 0 | 2 | 1 |
| wraith | 1 | 1 | 0 | 0 | 2 | 2 | 0 | 1 | 0 | 0 | 2 | 0 |
| arcwing | 1 | 0 | 0 | 1 | 2 | 2 | 2 | 1 | 2 | 1 | 2 | 1 |
| haven | 2 | 1 | 1 | 1 | 1 | 2 | 0 | 0 | 2 | 0 | 2 | 2 |
| lancer | 1 | 0 | 0 | 0 | 1 | 1 | 2 | 0 | 1 | 1 | 1 | 1 |

### Early exit stress

Seven empty Hangar copies per row. A lethal hit is injected on the restored branch. Natural counts deaths by the intervention time. Rates use actual elapsed time. Quitting pays zero.

| Difficulty | Seconds | Natural / 7 | Total Cores | Cores/min |
|---|---|---|---|---|
| normal | 15 | 0 | 273 → 49 | 156.0 → 28.0 |
| normal | 45 | 0 | 277 → 144 | 52.8 → 27.4 |
| normal | 90 | 3 | 288 → 272 | 28.8 → 27.2 |
| hard | 15 | 0 | 5 | 2.9 |
| hard | 45 | 3 | 32 | 6.6 |
| hard | 90 | 7 | 34 | 5.9 |
| insane | 15 | 0 | 5 | 2.9 |
| insane | 45 | 6 | 20 | 5.7 |
| insane | 90 | 7 | 25 | 6.8 |

## Eligible offers and outcomes

Picks / eligible card appearances. A dash indicates the card never appeared. Lab and fusion prompts are tracked separately. These ratios reflect scripted draft priorities and legal availability.

| Card | Never | Cooldown | Timed |
|---|---|---|---|
| ablative | 19/570 | 428/3324 → 330/2679 | 355/2986 → 301/2496 |
| aegis | 78/1489 | 324/2797 → 278/2726 | 315/2681 → 273/2537 |
| afterburn | 21/517 | 419/3190 → 330/2685 | 377/2924 → 316/2553 |
| amplifier | 116/1314 | 671/2727 → 568/2436 | 610/2523 → 543/2410 |
| arc | 822/1193 | 1142/1525 → 1094/1510 | 1148/1567 → 1091/1475 |
| arc_reactor | 0/22 | 0/25 → 0/31 | 0/36 → 0/29 |
| armor | 507/1303 | 969/1937 → 884/1822 | 958/1966 → 867/1865 |
| autoloader | 378/1391 | 802/2109 → 728/1996 | 815/2105 → 700/1948 |
| barrage | 28/212 | 247/638 → 254/617 | 195/502 → 168/485 |
| barrier | 78/423 | 140/820 → 103/771 | 144/1046 → 148/832 |
| boss_hunter | 16/552 | 411/3296 → 317/2865 | 368/3022 → 306/2524 |
| breach_seeker | 0/22 | 0/33 | 0/37 → 0/33 |
| capacitor | 210/715 | 397/2087 → 331/1598 | 322/1705 → 323/1676 |
| capacitor_lance | 0/21 | 0/27 → 0/26 | 0/31 → 0/25 |
| chrono | 44/272 | 289/824 → 235/700 | 208/665 → 200/633 |
| coolant | 324/1332 | 821/2228 → 738/2085 | 789/2186 → 708/2051 |
| core_cache | – | 0/107 → 0/60 | 0/72 → 0/30 |
| decoy | 25/240 | 153/1231 → 124/959 | 146/1022 → 101/903 |
| deflector | 77/422 | 172/1021 → 138/790 | 178/1020 → 161/971 |
| emp | 143/495 | 344/2113 → 290/1611 | 287/1780 → 266/1637 |
| field_medic | 21/564 | 429/3273 → 333/2735 | 375/3003 → 310/2548 |
| finisher | 20/633 | 413/3561 → 312/2929 | 357/3228 → 311/2736 |
| flak | 149/1813 | 335/4549 → 372/4271 | 351/4266 → 287/3732 |
| focus | 28/243 | 98/698 → 84/536 | 83/607 → 91/612 |
| ghost_signal | 3/3 | 52/54 → 31/35 | 34/37 → 7/10 |
| grounding_arc | 0/19 | 0/25 → 0/26 | 0/22 → 0/35 |
| guard_drones | 41/261 | 63/444 → 75/437 | 109/595 → 77/488 |
| harvester | 123/1356 | 655/2469 → 544/2266 | 610/2400 → 531/2244 |
| hull | 608/1294 | 1026/1909 → 954/1767 | 983/1848 → 936/1767 |
| insulation | 21/541 | 413/3215 → 332/2663 | 353/2823 → 297/2562 |
| ion_mine | 33/234 | 103/635 → 70/456 | 70/516 → 49/397 |
| jammer | 120/440 | 319/1582 → 256/1221 | 251/1200 → 232/1193 |
| lance | 724/1233 | 1094/1647 → 1039/1609 | 1048/1646 → 1006/1548 |
| last_stand | 19/508 | 432/3257 → 346/2727 | 375/2894 → 306/2589 |
| mend | 107/505 | 294/913 → 233/821 | 248/851 → 253/813 |
| missile_grid | – | 102/108 → 112/119 | 87/93 → 78/85 |
| munitions | 388/1295 | 842/2046 → 776/1900 | 825/1929 → 741/1824 |
| nova | 281/1650 | 792/3497 → 734/3206 | 731/3369 → 642/2913 |
| nova_aegis | 10/13 | 547/634 → 449/519 | 495/579 → 416/482 |
| opening_salvo | 18/520 | 400/3639 → 308/2934 | 359/3137 → 308/2676 |
| overdrive | 36/251 | 151/529 → 99/393 | 140/481 → 105/405 |
| overload | 38/264 | 67/468 → 66/479 | 82/524 → 56/453 |
| piercing_pulse | 0/15 | 0/32 → 0/27 | 0/34 → 0/35 |
| prism | 33/235 | 84/612 → 82/612 | 83/622 → 101/593 |
| prism_focus | – | 22/23 → 19/20 | 21/21 → 21/25 |
| pulse | 907/1091 | 1132/1336 → 1116/1294 | 1154/1350 → 1121/1331 |
| railstorm | 5/6 | 47/52 → 24/25 | 35/35 → 21/24 |
| reactor_surge | – | 12/13 → 6/7 | 24/24 → 12/12 |
| reboot | 33/279 | 63/513 → 60/461 | 70/529 → 53/444 |
| reflective_wall | – | 27/30 → 21/22 | 23/24 → 33/35 |
| refracting_lance | 0/15 | 0/24 → 0/25 | 0/24 → 0/23 |
| regen | 676/1292 | 1058/1773 → 987/1658 | 1023/1707 → 982/1653 |
| repair | 235/289 | 212/237 → 148/163 | 217/242 → 147/169 |
| repair_bots | 176/1348 | 709/2400 → 618/2321 | 684/2445 → 601/2261 |
| repair_matrix | – | 83/88 → 57/60 | 67/73 → 61/61 |
| ricochet_pulse | 0/19 | 0/39 → 0/22 | 0/29 → 0/22 |
| salvage | 64/380 | 141/933 → 147/958 | 152/977 → 154/902 |
| scrap_converter | – | 33/37 → 24/28 | 35/38 → 23/25 |
| seeker | 999/1051 | 1204/1250 → 1186/1226 | 1206/1252 → 1182/1224 |
| shield | 251/1297 | 804/2279 → 697/2137 | 736/2273 → 648/2038 |
| shield_focus | 21/536 | 405/3332 → 316/2805 | 340/3006 → 309/2593 |
| shield_surge | 20/528 | 405/3128 → 332/2686 | 373/2832 → 326/2536 |
| shieldstorm | – | 6/7 | – |
| siphon | 129/451 | 229/1077 → 248/1025 | 221/999 → 207/952 |
| split_seeker | 0/23 | 0/30 → 0/25 | 0/22 → 0/21 |
| stasis_lock | – | 103/112 → 85/89 | 65/66 → 52/54 |
| storm_carrier | – | 17/19 → 11/11 | 8/8 → 9/9 |
| strike | 38/322 | 129/961 → 74/716 | 114/1056 → 82/772 |
| targeting | 233/1361 | 711/2382 → 604/2170 | 663/2328 → 584/2197 |
| wing_drones | 36/265 | 116/720 → 75/590 | 86/589 → 67/466 |

Engine outcomes give wins / flights with at least one activation. Engines can overlap. Longer flights have more opportunities to complete builds.

| Engine | Never | Cooldown | Timed |
|---|---|---|---|
| execution_network | 2/7 | 156/170 → 126/134 | 135/155 → 120/128 |
| fortress_reactor | 2/2 | 157/168 → 122/128 | 124/133 → 121/125 |
| hijacker | – | 12/12 → 8/8 | 6/6 → 1/1 |
| missile_siege | 1/1 | 139/143 → 114/115 | 121/126 → 107/108 |
| prism_hunter | 2/3 | 149/154 → 118/120 | 128/136 → 117/124 |
| salvage_carrier | – | 21/23 → 13/14 | 14/17 → 10/10 |
| storm_circuit | 2/157 | 201/299 → 173/270 | 176/316 → 154/265 |
