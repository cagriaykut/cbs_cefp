# Design: defibrillator drones for İstanbul

GMT 352 final project. Çağrı AYKUT, 2240787049. 22 December 2026.

When someone's heart stops, this system chooses the drone that can reach them soonest without crossing a no-fly zone, alerts trained volunteers nearby, and records every time. Health planners use those records to see where help arrives too late and where the next drone base should go. The drone carries an AED (automated external defibrillator), a device that talks an untrained person through giving a shock.

**What is real and what is not.** District borders, population, hospitals, health centres and airport positions are real open data. Drones, emergencies, flights and volunteers are artificial. The results show that the system works. They do not show what drones would achieve in İstanbul.

## 1. Problem and SDG

**The problem.** If a bystander gives CPR and a shock within the first 3–5 minutes, survival can be as high as 50–70% [1]. İstanbul's ambulance service says it reaches calls in 7–8 minutes in the city and within 30 minutes in rural areas [2]. In a study of about 1,000 patients at 28 Turkish centres, 61.3% of the arrests happened at home, 2.9% of patients got CPR from a bystander who was not a health worker, and 4.4% left hospital alive [3].

**My questions.** Which drone should fly to a given patient? How much time does it save over the ambulance? Where should the next base go?

**SDG link.** Target 3.4 is to cut early deaths from non-communicable diseases by one third by 2030. Indicator 3.4.1 measures it: "Mortality rate attributed to cardiovascular disease, cancer, diabetes or chronic respiratory disease" [4]. It is defined as the chance that a 30-year-old dies of one of these diseases before turning 70.

**How the system helps to measure it.** For every cardiac arrest the database stores age, sex, place, outcome and cause of death. Together with the official number of residents in each age group, this is enough to apply WHO's own formula [5] and get the cardiac arrest part of 3.4.1 for each district, and for women and men separately. It is one part of the indicator. Cancer, diabetes and deaths inside hospital are not covered.

**Type of process.** Smart city: emergency response.

## 2. People

| Actor | What they do | What the system gives them |
|---|---|---|
| Caller | Calls 112, does CPR, may use the AED | Minutes until the drone arrives, and where the AED is |
| 112 dispatcher | Records the call, can cancel the drone | Nearest drone, volunteers and ambulance in one place |
| Drone pilot | Confirms the launch, watches the flight, lowers the AED | A route that avoids closed zones, and a wind check |
| Volunteer (certified first aider) | Accepts or declines an alert, fetches and uses the AED | Alerts only for arrests within 500 m |
| Ambulance crew | Reports arrival, what they found, outcome and cause | The place, and what was done before they arrived |
| Technician | Fits a new AED, checks batteries and pads | A list of drones that are not ready, and why |
| Health planner | Studies coverage, ranks new bases, reports the SDG share | Results per district |
| İHATTYS (external system) | Receives flight notices, publishes closed zones | Route, height and times of every flight |

The caller, the volunteer and the ambulance crew may all use the AED. The AED regulation names the same three groups: members of the public at the scene, first aiders and health professionals [9].

Stakeholders who do not use the system themselves:

- **Patients and their families** depend on it.
- **Provincial Health Directorate** (İl Sağlık Müdürlüğü) would run it, and by law receives the data recorded when an AED is used [9].
- **Civil aviation authority** (SHGM) and the **governor's office** decide whether the drones may fly.
- **İstanbul Metropolitan Municipality** (İBB) supplies open data.
- **Residents under the flight paths** live with the noise and the cameras.

## 3. The mini-world

İstanbul has 39 districts, and each district is divided into neighbourhoods. The number of residents of every district is known by year, sex and five-year age group. Hospitals and family health centres each stand in one neighbourhood.

A drone base is set up at a family health centre. An active base houses one or more drones. A drone carries at most one AED. After a delivery the AED stays with the patient, so the drone needs another one before it can fly again. This is why drone and AED are separate entities.

The system handles only calls that may be about a cardiac arrest. The 112 dispatcher records such a call as an emergency: the time, the place, the patient's approximate age and sex, and whether the caller is alone. Three things then start together. At least one ambulance is sent. Volunteers within 500 m are alerted, and each can accept or decline. The system looks for a drone.

Every attempt to send a drone is a mission, even if nothing takes off, because the reasons for failure are worth studying. A mission has a route, and the route must not cross a no-fly zone that is closed at that time. Some zones are permanent, such as airports. Others last from a few hours to a few weeks, such as a football match or airspace reserved for someone else.

The ambulance crew takes the patient to a hospital if needed. It then reports what it found (an arrest it treated, a person already dead, or another condition), how it ended and, for a death, the cause.

## 4. Rules

| # | Rule | Where it comes from |
|---|---|---|
| R1 | Every suspected arrest gets at least one ambulance. A drone is extra help and never a replacement. | Swedish trial [1] |
| R2 | The system picks the ready drone that can deliver soonest (the diagrams call it the "nearest" drone). If a closed zone lies across the straight path, the route goes round it. If the patient is inside a closed zone, or no route is in range, no drone goes and the reason is saved. | My decision |
| R3 | A drone is ready when its base is active, it is in service and not already on a mission, its battery is at least 80%, and it carries an AED with valid pads. It may launch when there is no rain, the wind is at most 8 m/s and the trip there and back is at most 12 km. | Wind, rain and range from [1]; battery level is my assumption |
| R4 | A licensed pilot controls every flight: confirms the launch, watches the drone, can step in at any moment, and lowers the AED. | Drone rules, Art. 7 and 15 [8] |
| R5 | A flight notice with route, height, start and expected end is sent before take-off. The flight record is completed afterwards. | Drone rules, Art. 22 [8] |
| R6 | The drone hovers at 30 m and lowers the AED. It does not land near people. | Swedish trial [1] |
| R7 | Volunteers are alerted only within 500 m, and only with a valid first-aid certificate and their consent. | 500 m from [6] |
| R8 | A caller who is alone stays with the patient, and a volunteer fetches the AED. If no volunteer comes, the dispatcher decides. | CPR should not be interrupted [7] |
| R9 | A drone flies one mission at a time. | My decision |
| R10 | Times must be in order: call, request, take-off, delivery, pads attached, mission closed. | My decision |
| R11 | No patient names or ID numbers are stored. A volunteer's place is rounded to 100 m. | Data protection law [10] |
| R12 | The system finds the neighbourhood of an emergency from its coordinates. Nobody types it in. | My decision |

## 5. Requirements

| # | The system must | For | How |
|---|---|---|---|
| F1 | record a call and find its neighbourhood | Dispatcher | Trigger |
| F2 | show the ready drone with the quickest straight path, and its expected minutes | Dispatcher, pilot | Q1 |
| F3 | find the way round a no-fly zone that blocks a straight path | Pilot | Q2 |
| F4 | list the volunteers within 500 m, nearest first | Dispatcher, volunteer | Q3 |
| F5 | save every step of a mission with its time, and the reason if it fails | Pilot | Table `drone_mission` |
| F6 | show which drones are ready, and why the others are not | Technician | View `drone_readiness` |
| F7 | compare drone and ambulance arrival times by district | Planner | Q4 |
| F8 | show which past arrests no active base could reach in 5 minutes | Planner | Q5 |
| F9 | rank family health centres as sites for a new base | Planner | Q6 |
| F10 | calculate the cardiac arrest part of SDG 3.4.1 by district and sex | Planner | Q7 |
| F11 | send flight notices and take in closed zones | İHATTYS, pilot | Tables `drone_mission`, `no_fly_zone` |
| F12 | let the crew report arrival, finding, outcome and cause | Ambulance crew | Tables `ambulance_run`, `emergency` |

Quality requirements:

- **Speed.** Choosing a drone takes less than 2 seconds. In the finished database Q1 needs about 0.05 seconds.
- **Units.** All geometry is stored in EPSG:5254 (TUREF / TM30), so distances come out in metres.
- **Repeatable.** Scripts rebuild the whole database, and a fixed random seed gives the same rows every time.
- **Size.** Every table has at least 200 rows, as the brief asks.
- **Privacy.** Published maps show neighbourhoods or districts, never exact patient points.

## 6. Data model

![ER diagram](../diagrams/er-diagram.png)

*Figure 1. ER diagram with 11 entities. "Is alerted to" links many emergencies to many volunteers, so it becomes a table of its own. That makes 12 tables.*

| Table | One row is | Foreign keys to | Rows | Data |
|---|---|---|---|---|
| `area` | a district or a neighbourhood | `area` (its district) | 1,003 | real |
| `population_group` | the residents of one sex and age group in one district and year | `area` | 1,482 | real |
| `health_facility` | a family health centre or hospital | `area` | 1,350 | real |
| `drone_base` | a place where drones stand, or a planned one | `health_facility` | 205 | artificial |
| `drone` | one drone | `drone_base` | 220 | artificial |
| `aed` | one defibrillator | `drone`, when it is fitted to one | 260 | artificial |
| `no_fly_zone` | an area closed to the drones for a period | none | 347 | 47 real positions, 300 artificial |
| `emergency` | a call about a suspected arrest | `area` | 25,207 | artificial |
| `drone_mission` | one attempt to send a drone | `emergency`, `drone`, `aed` | 25,207 | artificial |
| `ambulance_run` | one ambulance sent to an emergency | `emergency`, `health_facility` (hospital) | 25,952 | artificial |
| `volunteer` | a certified first aider | none | 2,000 | artificial |
| `volunteer_alert` | one alert to one volunteer | `emergency`, `volunteer` | 62,266 | artificial |

Choices worth explaining:

- **Districts and neighbourhoods share one table.** A separate district table would have only 39 rows, and the brief asks for at least 200 in every table. Each neighbourhood row points to the row of its district.
- **Population belongs to districts.** The official file has no neighbourhood figures.
- **`area_id` is stored although the coordinates already give it.** This makes district totals quick, and a trigger fills it in so the two cannot disagree. Other facts that can be calculated are not stored. "On a mission", for example, comes from the open missions, and the expected end of a flight comes from the route and the speed.
- **The clock stands still.** The artificial year ends on 31 December 2025, so the function `system_now()` always answers 1 January 2026, 12:00. A live system would return the real time there.

The database enforces the rules itself where it can:

| Rule | How |
|---|---|
| R3 ready drones | View `drone_readiness`: ready or not, and the reason |
| R5 flight notice before take-off | `CHECK` constraint: no launch without a notice, a route, a drone and an AED |
| R9 one mission at a time | Exclusion constraint: two missions of one drone cannot overlap in time |
| R10 times in order | `CHECK` constraints, and a trigger for the time of the call, which is in another table |
| R11 volunteer's place rounded to 100 m | `CHECK` constraint |
| R12 neighbourhood from coordinates | Trigger |
| Only allowed codes (status, colour, finding) | `CHECK` constraints |

Every geometry column has a spatial index (GiST). Three more views keep the queries short: `district` (residents, and whether it is rural), `unreached_arrest` (the answer of Q5) and `sdg_share` (the answer of Q7).

## 7. Behaviour

![Use-case diagram](../diagrams/use-case.png)

*Figure 2. Use cases. "AED user" is a general actor: a caller, a volunteer or an ambulance crew member can take that role.*

![State machine](../diagrams/state-machine.png)

*Figure 3. States of one drone mission. The current state is stored in `drone_mission.status`: `requested`, `awaiting_launch`, `flying_out`, `lowering`, `returning`, `recovering`, `completed`, `not_sent` or `aborted`. "In flight" groups three states, because the control link can be lost in any of them.*

![Sequence diagram](../diagrams/sequence.png)

*Figure 4. One emergency from the call to the final report. The upper part of the "alt" box shows a successful delivery, the lower part shows what happens when no drone can go.*

## 8. Queries

| # | Question | Use case | Main tools |
|---|---|---|---|
| Q1 | Which ready drone can reach this point soonest in a straight line, and in how many minutes? | Send nearest drone | Nearest-neighbour search (`<->`), `ST_Intersects` with the zones closed now |
| Q2 | A zone blocks the straight path. What is the shortest way round? | Plan detour | `ST_Buffer`, `pgr_dijkstra` |
| Q3 | Which volunteers are within 500 m? | Alert nearby volunteers | `ST_DWithin` |
| Q4 | Who arrives first in each district, drone or ambulance, and by how many minutes? | Compare arrival times | Medians by district |
| Q5 | Which arrests could no active base reach in 5 minutes? | Find coverage gaps | `ST_DWithin`, `ST_Intersects` |
| Q6 | Which family health centres should get the next bases? | Rank new base sites | Two-factor score from the Scopus paper |
| Q7 | How large is the cardiac arrest part of SDG 3.4.1 in each district, for women and men? | Report share of SDG 3.4.1 | WHO formula |

The queries are in [04_queries.sql](../sql/04_queries.sql), and [results.md](results.md) explains the answers.

**Q1 and Q2 work together.** Q1 finds the quickest drone with a clear straight path. If a nearer drone was skipped because a zone is in its way, Q2 finds that drone's way round. The quicker of the two flies.

**Expected minutes** are 1:20 to take off [1], plus route length divided by speed, plus 1:02 to lower the AED (my estimate from [1]).

**Five minutes** in Q5 is counted from the drone request. Take-off and lowering leave 158 seconds of flight, which is 2.1 km at 48 km/h.

**Q6 scores a site** by two factors, each scaled from 0 to 1: how many treated arrests it would newly bring within 5 minutes, and how long the ambulance took to reach those arrests. In the city both count 50%. In rural districts the delay counts 80%. Both weightings come from the Scopus paper [7]. The two scores cannot be compared with each other, so there are two lists, city and rural, with up to ten sites each. A site needs at least 5 such arrests, because the average delay of two or three is only chance. A site closer than 2.1 km to a better one is skipped. "Rural" means fewer than 300 residents per km² (my assumption): Şile (64), Çatalca (71) and Silivri (276).

**Q7 follows WHO's steps** [5] for each of the eight age groups from 30–34 to 65–69:

1. Death rate = deaths ÷ residents.
2. Chance of dying within those five years = 5 × rate ÷ (1 + 2.5 × rate).
3. Result = 1 − (1 − chance) multiplied over all eight groups.

Only deaths with a cause on the SDG list count (ICD-10 codes I00–I99, C00–C97, E10–E14 and J30–J98). Deaths of unknown cause are left out, so the result is a lower limit. A result based on fewer than 20 deaths is marked as uncertain.

## 9. Data

### Real open data

| File | Source and licence | Size | Used for |
|---|---|---|---|
| [Health institutions](https://data.ibb.gov.tr/dataset/istanbul-saglik-kurum-ve-kuruluslari-verisi) | İBB, İBB Open Data License | 1.5 MB | `health_facility`, neighbourhoods |
| [Neighbourhood offices](https://data.ibb.gov.tr/dataset/muhtarlik-adres-bilgileri) (muhtarlık) | İBB, same licence | 0.4 MB | Neighbourhoods in `area` |
| [Population by district, sex and age](https://data.ibb.gov.tr/dataset/nufus-bilgileri), 2025 | İBB, from the Turkish Statistical Institute, same licence | 0.2 MB | `population_group` |
| [District borders](https://www.geoboundaries.org) | geoBoundaries, ODbL 1.0 | 3.9 MB | Districts in `area` |
| [Airports and heliports](https://ourairports.com/data/) | OurAirports, public domain | 12.8 MB | `no_fly_zone` |

**The health file needs cleaning.** The neighbourhood names "19 Mayıs" and "15 Temmuz" have turned into dates. Some rows marked as hospitals are not hospitals, and one hospital can have several rows. After cleaning, 1,054 family health centres and 296 hospitals are left. The [data notes](../data/README.md) list every error.

**Neighbourhood borders are my estimate.** I found no open file with them, but there are about 20,000 points whose neighbourhood is known: health facilities and neighbourhood offices. Each place gets the neighbourhood of the nearest such point. I tested this on every fifth health facility, and it was right for 88%.

### Artificial data: one year, 2025

| What | Value | Source |
|---|---|---|
| Arrests that get treatment | 56 per 100,000 residents a year, which gives 8,822 | [3], quoting an earlier study |
| All calls about a suspected arrest | about 25,000: 35% treated arrests, 32.5% already dead when the crew arrives, 32.5% another condition | Shares from [1] |
| Age and sex | average 67, standard deviation 15.2; 61.1% men | [3] |
| Circumstances | 61.3% at home, 83.9% witnessed, 2.9% bystander CPR, 10.8% with a rhythm that a shock can treat | [3] |
| Survival of treated arrests | 4.4%; I add no extra survival for drones | [3] |
| Causes | 46.3% acute coronary syndrome, 24.5% unknown, the rest as in the study | [3] |
| Call to drone request, request to take-off | medians 1:59 and 1:20 (minutes:seconds) | [1] |
| Flight speed | median 48 km/h, half of the flights between 43 and 57 | [1] |
| Lowering the AED | about 1 minute | My estimate from [1] |
| No launch | bad weather 17%, cancelled 12%, technical fault 7% of calls | [1] |
| Stopped after take-off | 19% of launches | [1] |
| AED used before the ambulance came | one third of the treated arrests where the drone was first | [1] |
| Ambulance arrival | median 7.5 minutes in the city, 20 in the three rural districts | City from [2]; rural is my assumption, because [2] only says "within 30" |
| Bases, drones, AEDs | 205 (80 active, 100 planned, 25 closed), 220, 260. Every district gets one active base first. The others stand at random centres, at least 1.5 km from the next active base | My assumption |
| After a flight | One hour to fit a new AED and charge the battery. A delivered AED is back after one day | My assumption |
| Caller alone, second ambulance | Half of the calls, 3% of the calls | My assumption |
| Volunteers | 2,000, of whom 35% accept an alert and walk 2 m/s | My assumption |
| No-fly zones | 5 km around four airports, 1.5 km around one airfield, 300 m around 42 heliports, and 300 temporary zones lasting from 3 hours to 30 days | Positions real, sizes my assumption |

**Where a call is placed.** I draw age and sex first, then a district in proportion to its residents of that age and sex, then a spot within 500 m of a random pharmacy there. Pharmacies stand where people live, so calls do not land in forests or the sea. Volunteers are placed the same way.

**Differences I plant on purpose.** Each district gets a hidden risk between 0.7 and 1.3 times the average. Q7 has to find these differences again, so I can test the query against a known answer.

**What came out.** This happened to the drone requests of the year:

| Result | Share of calls |
|---|---|
| AED delivered | 36% |
| Bad weather | 17% |
| Patient inside a closed zone | 16% |
| Cancelled before take-off | 12% |
| Stopped after take-off | 9% |
| Technical fault | 7% |
| No route in range | 3% |

An active base could reach 64% of the treated arrests in the city and 37% in rural districts within 5 minutes, so the planner has real gaps to look for. In Sweden, closed airspace and no-delivery zones stopped about 26% of calls [1], so my 16% inside a zone is not extreme.

## 10. What I take from the papers

**Main paper (Scopus): Claesson et al. 2016 [7].** They used GIS to choose drone sites in Stockholm County from 3,165 past arrests.

| What they did or found | What I do with it |
|---|---|
| Scored sites by two factors: where arrests happen and how late the ambulance comes | Q6 uses the same two factors |
| In the city both factors counted 50%. In the countryside the ambulance delay counted 80% and the number of arrests 20% | Q6 uses the same weights |
| The drone came first in 32% of city cases (1.5 minutes saved) and 93% of rural cases (19 minutes saved) | Q4 shows city and rural districts separately |
| Releasing the AED from 3–4 m, or landing on flat ground, was safest; a parachute drifted in the wind | R6: no parachute. The drone hovers and lowers the AED, as in the later trial [1] |
| Set the time from call to dispatch to zero | I store every time step, so this delay stays visible |

Other papers:

- **Schierbeck et al. 2023 [1]** report real AED drone flights in Sweden. They are my source for the wind, rain and range limits, the hover height, the time of each step, and the reasons a drone does not go.
- **Ringh et al. 2015 [6]** alerted volunteers within 500 m by phone, and CPR before the ambulance arrived rose from 48% to 62%. This is the basis of R7.
- **Şener et al. 2024 [3]** describe Turkish patients. My artificial patients follow their figures.
- **Anbaroğlu 2021 [11]**, "Drones in Healthcare", is still to be read before the report. Nothing here relies on it yet.

## 11. Law and ethics

| Topic | What the rules say | What I do |
|---|---|---|
| Permission to fly | Health services are not exempt. Outside green zones a flight needs permission from SHGM and the consent of the local governor (Art. 2 and 12 [8]) | The system never routes through a closed zone. A real launch would need these permissions first |
| Pilot and drone | Flights beyond sight, over people or with cargo need the highest licence, P2 (Art. 15 [8]). A drone that flies more than 3 km away must be registered (Art. 11 [8]) | R4, and column `registration_no` |
| Airspace | Long autonomous flights may only use drone corridors. "Autonomous" means that the pilot does not step in (Art. 7 and 14 [8]). Piloted flights beyond sight can use a reserved block of airspace (Art. 12 and 13 [8]) | My flights have a pilot in control, so each base would need a reserved block. **This is my reading, and SHGM would have to confirm it** |
| Flight notice | Route, height, start and expected end before each flight, and a record after it (Art. 22 [8]) | R5 |
| Lost connection | The drone must fly to a safe recovery area or end the flight by itself (Art. 18 [8]) | State "Recovering" |
| AED | It must be registered in the national system OED-Net and report its battery, tests and location. After use, its data go to the provincial health directorate (Art. 5, 7 and 8 [9]) | Columns `oednet_no`, `battery_pct` and `last_test_on`. The regulation does not mention AEDs carried by drones, so this is an open question too |
| Health data | They may be processed to protect the life of someone who cannot consent, and for care and health planning by people bound to confidentiality (Art. 6 [10]) | R11, and published maps show areas only |

Ethical choices:

- **Fairness.** Counting arrests favours crowded districts. Q6 therefore has a second weighting for rural districts, and Q5 shows the gap in every district.
- **Cameras.** The camera is used only to check the drop spot, and no video is stored.
- **People decide.** A pilot confirms every launch, and both the pilot and the dispatcher can cancel.
- **Volunteers** can decline an alert without giving a reason, and can leave at any time.
- **Fear of helping.** According to the Turkish study [3], Türkiye has no Good Samaritan law. Such a law protects people who help in good faith. The dispatcher should therefore guide the caller through every step.
- **Honesty.** Every map and table made from artificial data says so.

## 12. Limits

- Drones, calls and volunteers are artificial. The results cannot show whether drones would save lives in İstanbul.
- The SDG result covers only cardiac arrests outside hospital, and only deaths of known cause.
- Neighbourhood borders are estimates.
- The sizes of the no-fly zones are assumptions. The official zones are published in İHATTYS, and I do not have that data. Zones are flat areas without a height.
- Weather is drawn at random and does not come from measurements.
- Volunteers' places are rounded, so a distance in Q3 can be up to 71 m off.
- Left out: children under 8 and injuries (the Swedish trial left them out too), live tracking, a phone app, ambulance routing and costs.

## 13. Build plan

| Step | Result | State |
|---|---|---|
| 1. Save the five open files | `data/`, with source and licence of each | Done |
| 2. Create tables, rules and indexes | `sql/01_schema.sql` | Done |
| 3. Load and clean the real data | `sql/02_load_real.sql` | Done |
| 4. Create the artificial year | `sql/03_simulate.sql` | Done |
| 5. Write and explain the seven queries | `sql/04_queries.sql`, `docs/results.md` | Done |
| 6. Run the checks below | `sql/05_checks.sql` | Done |
| 7. Make four maps in QGIS: overview, 5-minute coverage, minutes saved, new sites | `maps/` | Next |
| 8. Write the report, at most 10 pages | `report/` | |

`sql/build.sql` runs steps 2 to 6 in one go.

The report is due on **Sunday 27 December 2026 at 23:59**.

The build counts as finished when all of these are true. They are, and [results.md](results.md#checks) shows the results.

- Every table has at least 200 rows.
- The 2025 population adds up to 15,754,053.
- Every emergency lies inside its own neighbourhood.
- The database refuses two missions at once for one drone, and refuses times in the wrong order.
- No stored route crosses a zone that was closed at that time.
- Q1 answers in less than 2 seconds.
- Q7 agrees with a hand calculation for one district, and finds the planted differences.

## Sources

1. S. Schierbeck et al., "Drone delivery of automated external defibrillators compared with ambulance arrival in real-life suspected out-of-hospital cardiac arrests: a prospective observational study in Sweden", *The Lancet Digital Health* 5(12), 2023, e862–e871. <https://doi.org/10.1016/S2589-7500(23)00161-9>
2. TRT Haber, "İstanbul'da 112 Acil Çağrı Merkezine yapılan ihbarların 5'te 1'i asılsız", 3 December 2025. <https://www.trthaber.com/haber/saglik/istanbulda-112-acil-cagri-merkezine-yapilan-ihbarlarin-5te-1i-asilsiz-927671.html>
3. A. Şener et al., "Prospective, multicenter, Turkish out-of-hospital cardiac arrest study: TROHCA", *Turkish Journal of Emergency Medicine* 24(3), 2024, 133–144. <https://doi.org/10.4103/tjem.tjem_73_24>
4. United Nations, "SDG indicator metadata: 3.4.1", updated 20 December 2024. <https://unstats.un.org/sdgs/metadata/files/Metadata-03-04-01.pdf>
5. World Health Organization, "Noncommunicable diseases global monitoring framework: indicator definitions and specifications". <https://www.who.int/publications/m/item/noncommunicable-diseases-global-monitoring-framework-indicator-definitions-and-specifications>
6. M. Ringh et al., "Mobile-phone dispatch of laypersons for CPR in out-of-hospital cardiac arrest", *New England Journal of Medicine* 372(24), 2015, 2316–2325. <https://doi.org/10.1056/nejmoa1406038>
7. A. Claesson et al., "Unmanned aerial vehicles (drones) in out-of-hospital-cardiac-arrest", *Scandinavian Journal of Trauma, Resuscitation and Emergency Medicine* 24, 2016, article 124. <https://doi.org/10.1186/s13049-016-0313-5>
8. Sivil Havacılık Genel Müdürlüğü (SHGM), "İnsansız Hava Aracı Sistemleri Talimatı (SHT-İHA)", 30 July 2026. <https://web.shgm.gov.tr/documents/sivilhavacilik/files/SHT-IHA2026.pdf>
9. "Taşınabilir Otomatik Şok Cihazı Hakkında Yönetmelik", Resmî Gazete no. 33102, 9 December 2025. <https://www.hukukihaber.net/tasinabilir-otomatik-sok-cihazi-hakkinda-yonetmelik>
10. Law no. 6698 on the Protection of Personal Data (KVKK), Art. 6, with the authority's guide. <https://www.kvkk.gov.tr/Icerik/8364/Ozel-Nitelikli-Kisisel-Verilerin-Islenme-Sartlari>
11. B. Anbaroğlu, "Drones in Healthcare", in *Research Anthology on Reliability and Safety in Aviation Systems, Spacecraft, and Air Transport*, IGI Global, 2021, 973–994. <https://doi.org/10.4018/978-1-7998-5357-2.ch039>
