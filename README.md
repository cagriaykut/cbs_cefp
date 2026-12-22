# Defibrillator drones for İstanbul

Final project for GMT 352 Geographical Information Systems, Department of Geomatics Engineering, Hacettepe University. Instructor: Dr. Berk Anbaroğlu.

When someone's heart stops, every minute counts. This project designs a PostGIS database that finds the drone that can bring a defibrillator (AED) soonest without crossing a no-fly zone, alerts trained volunteers within 500 m and records every time. Health planners use those records to see where help comes too late and where the next drone base should go.

The project is linked to **SDG indicator 3.4.1**: early deaths from heart disease, cancer, diabetes and chronic lung disease.

**What is real and what is not.** District borders, population, health facilities and airport positions are real open data. Drones, emergencies, flights and volunteers are artificial. The results show that the system works. They do not show what drones would achieve in İstanbul.

## Progress

| Step | Due | The brief asks for | Where it is | State |
|---|---|---|---|---|
| W1 | 8 Dec 2026 | SDG investigation | [SDG investigation](docs/sdg-investigation.md) | Draft |
| W1 | 8 Dec 2026 | Problem, legal and ethical aspects | Design: [problem](docs/design.md#1-problem-and-sdg), [law and ethics](docs/design.md#11-law-and-ethics) | Draft |
| W1, W2 | 8 and 15 Dec 2026 | Requirements I and II | Design: [people](docs/design.md#2-people), [mini-world](docs/design.md#3-the-mini-world), [rules](docs/design.md#4-rules), [requirements](docs/design.md#5-requirements) | Draft |
| W2 | 15 Dec 2026 | Diagrams | [ER](diagrams/er-diagram.png), [use case](diagrams/use-case.png), [state machine](diagrams/state-machine.png), [sequence](diagrams/sequence.png) | Draft |
| W3 | 22 Dec 2026 | Database and queries | Design: [tables](docs/design.md#6-data-model), [queries](docs/design.md#8-queries). Also the [data notes](data/README.md) | Planned, not built |
| Final | 27 Dec 2026, 23:59 | Report, at most 10 pages | | Not started |

## What the system does

![Use-case diagram](diagrams/use-case.png)

## Files

- [docs/design.md](docs/design.md): the whole design in one document
- [docs/sdg-investigation.md](docs/sdg-investigation.md): the indicators we compared and why we chose 3.4.1
- [data/README.md](data/README.md): the five open data files, their known errors and their licences
- [diagrams/draw.py](diagrams/draw.py): draws the four diagrams again with `python diagrams/draw.py`. It needs Python 3.8 or later and Chrome or Edge.
