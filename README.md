# Defibrillator drones for İstanbul

**Çağrı AYKUT, 2240787049**

Final project for GMT 352 Geographical Information Systems, Department of Geomatics Engineering, Hacettepe University. Instructor: Dr. Berk Anbaroğlu.

When someone's heart stops, every minute counts. I designed a PostGIS database that finds the drone that can bring a defibrillator (AED) soonest without crossing a no-fly zone, alerts trained volunteers within 500 m and records every time. Health planners use those records to see where help comes too late and where the next drone base should go.

The project is linked to **SDG indicator 3.4.1**: early deaths from heart disease, cancer, diabetes and chronic lung disease.

**What is real and what is not.** District borders, population, health facilities and airport positions are real open data. Drones, emergencies, flights and volunteers are artificial. The results show that the system works. They do not show what drones would achieve in İstanbul.

## Progress

| Step | Due | The brief asks for | Where it is | State |
|---|---|---|---|---|
| W1 | 8 Dec 2026 | SDG investigation | [SDG investigation](docs/sdg-investigation.md) | Draft |
| W1 | 8 Dec 2026 | Problem, legal and ethical aspects | Design: [problem](docs/design.md#1-problem-and-sdg), [law and ethics](docs/design.md#11-law-and-ethics) | Draft |
| W1, W2 | 8 and 15 Dec 2026 | Requirements I and II | Design: [people](docs/design.md#2-people), [mini-world](docs/design.md#3-the-mini-world), [rules](docs/design.md#4-rules), [requirements](docs/design.md#5-requirements) | Draft |
| W2 | 15 Dec 2026 | Diagrams | [ER](diagrams/er-diagram.png), [use case](diagrams/use-case.png), [state machine](diagrams/state-machine.png), [sequence](diagrams/sequence.png) | Draft |
| W3 | 22 Dec 2026 | Database and queries | [SQL scripts](sql/), [results of the queries](docs/results.md), [data notes](data/README.md). Design: [tables](docs/design.md#6-data-model), [queries](docs/design.md#8-queries) | Done |
| Final | 27 Dec 2026, 23:59 | Report, at most 10 pages | | Not started |

## What the system does

![Use-case diagram](diagrams/use-case.png)

## Build the database

You need PostgreSQL 18 with PostGIS and pgRouting. Open PowerShell in the project folder and run:

```powershell
& "C:\Program Files\PostgreSQL\18\bin\psql.exe" -U postgres -f sql/build.sql
```

It asks for the PostgreSQL password. In about a minute it creates the database `aed_drones`, loads all data, answers the seven queries and runs 51 checks. If the Turkish letters on the screen look wrong, run `chcp 65001` first. The data itself is not affected.

To build it again, delete the old database first with `DROP DATABASE aed_drones;`.

## Files

- [docs/results.md](docs/results.md): the answers of the seven queries and what they show
- [docs/design.md](docs/design.md): the whole design in one document
- [docs/sdg-investigation.md](docs/sdg-investigation.md): the indicators I compared and why I chose 3.4.1
- [sql/](sql/): the database. `build.sql` runs the other five scripts in order: tables, real data, artificial year, queries, checks.
- [data/README.md](data/README.md): the five open data files, their known errors and their licences
- [diagrams/draw.py](diagrams/draw.py): draws the four diagrams again with `python diagrams/draw.py`. It needs Python 3.8 or later and Chrome or Edge.
