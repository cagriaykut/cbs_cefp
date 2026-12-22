# SDG investigation

We compared five indicators of the UN Sustainable Development Goals and chose **3.4.1**: the chance of dying between the ages of 30 and 70 from heart disease, cancer, diabetes or chronic lung disease.

## What we compared

We looked for three things: real data, a number that our own database can calculate, and a process complex enough for a GIS. We checked the data on 22 December 2026. The indicator names are shortened from the [UN list](https://unstats.un.org/sdgs/indicators/Global-Indicator-Framework-after-2026-refinement_Eng.pdf).

| Indicator | Real data we found | Weak point |
|---|---|---|
| **3.4.1** Early deaths from chronic diseases | [20,469 health facilities](https://data.ibb.gov.tr/dataset/istanbul-saglik-kurum-ve-kuruluslari-verisi) in İstanbul with coordinates, and [residents](https://data.ibb.gov.tr/dataset/nufus-bilgileri) by district, sex and age | Cardiac arrests outside hospital are only one part of the indicator |
| 3.6.1 Road traffic deaths | [128,032 crash reports](https://data.ibb.gov.tr/dataset/ulasim-yonetim-merkezi-trafik-duyurulari-verisi) in İstanbul since 2013, with place and time | The reports do not say how many people died |
| 11.2.1 Access to public transport | 6,957 bus stops and 520 lines in Ankara | A simple process: stops rarely move, and nothing has to be decided within minutes |
| 11.6.2 Fine particles in cities | Hourly values for 2025 from [273 measuring points](https://eeadmz1-downloads-webapp.azurewebsites.net/) in Türkiye | 14 of the 32 points we sampled had too many gaps, and the list of their positions would not open |
| 15.1.2 Protected nature sites | [224,658 bird sightings](https://api.gbif.org/v1/occurrence/search?country=TR&hasCoordinate=true&hasGeospatialIssue=false&classKey=212&limit=0&geometry=POLYGON%28%2831.9%2039.3%2C33.6%2039.3%2C33.6%2040.6%2C31.9%2040.6%2C31.9%2039.3%29%29) around Ankara | We found no borders of the protected sites |

We looked only briefly at eight more: 4.a.1 (schools), 6.3.2 (water quality), 7.b.1 (renewable energy), 9.1.1 (rural roads), 9.c.1 (mobile networks), 11.4.1 (heritage), 11.6.1 (waste) and 11.7.1 (public space).

## Why 3.4.1

1. **The process is spatial at every step.** The system chooses a drone, goes round closed zones, finds volunteers nearby and ranks sites for new bases.
2. **The real data fit the formula.** The indicator needs residents by age and sex. The city publishes them for all 39 districts, up to 2025.
3. **The official indicator has no local figures.** WHO publishes it for whole countries, split only by sex, every two to three years ([UN metadata](https://unstats.un.org/sdgs/metadata/files/Metadata-03-04-01.pdf)). Our query calculates the cardiac arrest part for each district, for women and men.
4. **There is research to build on.** Claesson et al. (2016) used GIS to choose drone sites around Stockholm. The design explains [what we take from it](design.md#10-what-we-take-from-the-papers).

## Where Türkiye stands

These are WHO's estimates for Türkiye ([indicator NCDMORT3070](https://ghoapi.azureedge.net/api/NCDMORT3070?$filter=SpatialDim%20eq%20%27TUR%27), read on 22 December 2026):

| Year | All | Women | Men |
|---|---|---|---|
| 2015 | 15.6% | 10.1% | 21.3% |
| 2023 | 14.1% | 9.8% | 18.3% |

Target 3.4 is to cut early deaths by one third by 2030. Counted from 2015, that means 10.4%. A steady decline would have reached 12.8% by 2023, so Türkiye seems to be behind. The estimate is uncertain, though: WHO gives a range of 9.2% to 20.2% for 2023.

## What our result will not show

The emergencies in our database are artificial. Our query shows how the cardiac arrest part of 3.4.1 can be measured by district. It does not tell us the real value for İstanbul.
