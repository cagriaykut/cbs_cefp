# Results of the seven queries

GMT 352 final project. Çağrı AYKUT, 2240787049. 22 December 2026.

The queries are in [sql/04_queries.sql](../sql/04_queries.sql), in the same order as on this page. Q1 to Q3 answer one open call, for the dispatcher and the pilot. Q4 to Q7 study the whole year, for the health planner.

**Drones, calls, flights and volunteers are artificial.** The answers show that the system works. They do not show what drones would achieve in İstanbul.

## One open call

It is noon on 1 January 2026. Two minutes ago, someone called about a 58-year-old man who collapsed at home in Küçükçekmece. The caller is alone with him.

### Q1. Which ready drone can get there soonest in a straight line?

| Drone | Distance | Minutes | Zone in the way |
|---|---|---|---|
| 17 | 2,223 m | 5.2 | Temporary zone 264 |
| 56 | 4,260 m | 7.7 | Temporary zone 264 |
| 65 | 4,841 m | 8.4 | Temporary zone 123 |
| **39** | **5,209 m** | **8.9** | **none** |

**Insight.** The nearest drone is not the answer. Three drones are nearer than drone 39, but each of them would have to cross a closed zone. A search by distance alone would have sent drone 17 into closed airspace.

### Q2. What is the shortest way round the zone?

Drone 17 can fly round the zone in 2,493 m. That is 270 m longer than the straight line, and it takes 5.5 minutes.

**Insight.** The detour brings the AED 3.4 minutes sooner than drone 39, so drone 17 should fly. Detours are rare, though: only 217 of the 11,289 flights in the year took one. I chose the place of this call so that one is needed.

### Q3. Which volunteers are within 500 m?

Five volunteers are close enough: at 160, 202, 269, 299 and 391 m.

**Insight.** The caller is alone and should not leave the patient (rule R8), so a volunteer has to fetch the AED. If each of the five accepts with a chance of 35% (my assumption), at least one of them comes in 88% of such calls.

## The whole year

### Q4. Who arrives first, the drone or the ambulance?

These are all 9,075 calls where a drone delivered an AED. All times and distances are medians, and the minutes are counted from the call.

| Place | Deliveries | Drone first | Drone | Ambulance | Time saved | Flight |
|---|---|---|---|---|---|---|
| **İstanbul** | 9,075 | 66% | 6.4 min | 7.6 min | 1.2 min | 1.2 km |
| City districts | 8,891 | 65% | 6.4 min | 7.6 min | 1.1 min | 1.3 km |
| Rural districts | 184 | 99% | 5.9 min | 18.3 min | 12.4 min | 1.0 km |
| Most time saved: Şile | 76 | 100% | 4.6 min | 17.9 min | 12.9 min | 0.4 km |
| Least: Tuzla | 133 | 24% | 10.6 min | 7.5 min | −3.4 min | 4.8 km |

**Insight.** Drones help most where the ambulance is slow. They save about one minute in the city and more than twelve in the rural districts. Claesson et al. (2016) found the same pattern around Stockholm: 1.5 minutes in the city and 19 in the countryside.

In 7 of 38 districts the ambulance is usually faster. Drones have farther to fly there: 1.5 to 4.8 km, against 1.2 km in the whole city. The 39th district, Sancaktepe, had no delivery at all: 548 of its 549 calls came from inside the closed zone around Samandıra airfield.

My ambulance and drone times are drawn from published medians. So this is no new evidence for drones. It shows that the query compares the times correctly.

### Q5. Which arrests could no active base reach within 5 minutes?

Take-off and lowering the AED need time too, so 5 minutes are enough for 2.1 km of flight. The straight path must also be free of closed zones.

| District | Treated arrests | Out of reach | Inside a closed zone | Too far, or behind a zone |
|---|---|---|---|---|
| **İstanbul** | 8,831 | 3,218 (36%) | 1,417 | 1,801 |
| Pendik | 292 | 266 (91%) | 199 | 67 |
| Küçükçekmece | 465 | 232 (50%) | 182 | 50 |
| Üsküdar | 336 | 221 (66%) | 13 | 208 |
| Büyükçekmece | 230 | 216 (94%) | 4 | 212 |
| Bahçelievler | 257 | 209 (81%) | 207 | 2 |
| Sancaktepe | 194 | 194 (100%) | 194 | 0 |

**Insight.** There are two different problems. Pendik, Küçükçekmece, Bahçelievler and Sancaktepe lie next to airports. Most of the patients out of reach there are inside closed airspace, so a new base would not help them. Only permission to fly would. In Üsküdar and Büyükçekmece almost nobody is inside a zone. What is missing there is a base, and Q6 looks for the best place.

### Q6. Which family health centres should get the next bases?

The score combines two numbers: how many arrests from Q5 the site would bring within 5 minutes, and how long the ambulance took to reach them. These are the first five of each list.

| City list | District | New arrests in reach | Ambulance | Score |
|---|---|---|---|---|
| 1. Üsküdar 16 No'lu | Kadıköy | 219 | 6.9 min | 0.52 |
| 2. Sarıyer 10 No'lu | Sarıyer | 8 | 24.5 min | 0.51 |
| 3. Büyükçekmece Kumburgaz | Büyükçekmece | 6 | 23.3 min | 0.47 |
| 4. Üsküdar 19 No'lu | Üsküdar | 142 | 7.0 min | 0.34 |
| 5. Sarıyer İsmail Hakkı Mete (Uskumruköy) | Sarıyer | 16 | 17.8 min | 0.34 |

| Rural list | District | New arrests in reach | Ambulance | Score |
|---|---|---|---|---|
| 1. Çatalca Binkılıç | Çatalca | 8 | 48.7 min | 0.81 |
| 2. Şile Ağva | Şile | 9 | 37.8 min | 0.52 |
| 3. Çatalca İhsaniye Zehra Akdoğan | Çatalca | 11 | 33.0 min | 0.40 |
| 4. Silivri Hacı Ahmet Saliha Ölçer | Silivri | 6 | 33.1 min | 0.39 |
| 5. Çatalca Çanakça Yusuf Gül | Çatalca | 8 | 32.0 min | 0.37 |

The first site carries the name of Üsküdar, but it stands 153 m behind the border in Kadıköy. The source file says the same.

**Insight.** The two numbers pull in different directions. The best city site would reach 219 more arrests, but the ambulance is already there after 7 minutes. The second one would reach only 8, but those patients wait more than 24 minutes. A planner who only counts arrests would never choose Binkılıç, where the ambulance needs 49 minutes. This is why the rural list gives the delay a weight of 80%.

### Q7. How large is the cardiac arrest part of SDG 3.4.1?

This is the chance that a 30-year-old dies before turning 70 of a cardiac arrest with a cause on the SDG list, if the death rates of 2025 stay the same.

| Place | Women | Men | Both | Deaths, age 30 to 69 |
|---|---|---|---|---|
| **İstanbul** | 2.36% | 4.05% | 3.18% | 4,953 |
| Highest: Güngören | 3.44% | 6.31% | 4.87% | 132 |
| Büyükçekmece | 2.70% | 6.05% | 4.35% | 132 |
| Bayrampaşa | 2.84% | 5.65% | 4.26% | 133 |
| Çekmeköy | 1.91% | 2.52% | 2.21% | 62 |
| Silivri | 1.90% | 2.18% | 2.05% | 51 |
| Lowest: Arnavutköy | 0.58% | 2.61% | 1.62% | 46 |

**Insight.** One indicator value for a whole country cannot show where people die early. This query gives a value for every district, for women and for men. In Güngören the chance is three times as high as in Arnavutköy.

I planted these differences myself: every district has a hidden risk between 0.7 and 1.3. The query finds them again (correlation 0.89), so it works. The values for Adalar, and for one or both sexes in Arnavutköy, Çatalca and Şile, are uncertain, because they rest on fewer than 20 deaths.

**The same calculation by hand, for Kartal:**

| Age | Deaths | Residents | Chance of dying within these five years |
|---|---|---|---|
| 30–34 | 3 | 39,210 | 0.038% |
| 35–39 | 5 | 39,396 | 0.063% |
| 40–44 | 8 | 41,268 | 0.097% |
| 45–49 | 14 | 40,681 | 0.172% |
| 50–54 | 31 | 36,152 | 0.428% |
| 55–59 | 39 | 28,175 | 0.690% |
| 60–64 | 44 | 25,067 | 0.874% |
| 65–69 | 53 | 18,738 | 1.404% |

First row: the rate is 3 ÷ 39,210 = 0.0000765, and the chance is 5 × 0.0000765 ÷ (1 + 2.5 × 0.0000765) = 0.038%.

All rows together: 1 − (1 − 0.00038) × (1 − 0.00063) × … × (1 − 0.01404) = **3.71%**. Q7 gives 3.71% for Kartal too.

## Checks

[sql/05_checks.sql](../sql/05_checks.sql) runs 51 checks and stops with an error if one of them fails. All 51 pass. These are the goals that I set in the design:

| Goal | Result |
|---|---|
| At least 200 rows in every table | The smallest table has 205, all 12 together have 145,499 |
| 15,754,053 residents in 2025 | Exactly that number |
| Every emergency lies inside its own neighbourhood | 0 of 25,207 are wrong |
| The database refuses two missions at once for one drone, and times in the wrong order | It refuses all of them |
| No route crosses a zone that was closed at that time | 0 are wrong |
| Q1 answers in less than 2 seconds | It takes about 0.05 seconds |
| Q7 agrees with a hand calculation and finds the planted differences | Yes, see above |

Every build gives exactly the same rows, because the random numbers depend only on the row number. This also holds on a server with Turkish language settings.
