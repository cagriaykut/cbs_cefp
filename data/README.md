# Data

No data file is stored here yet. This page lists the five open files, the errors that the loading script has to fix, and the licences. We read every file on 22 December 2026 to find the errors.

## The files

| File | Format | What we use |
|---|---|---|
| [Health institutions](https://data.ibb.gov.tr/dataset/istanbul-saglik-kurum-ve-kuruluslari-verisi), İBB | XLSX, 1.5 MB, 20,469 rows | Family health centres, hospitals, pharmacies, and the neighbourhood of every facility |
| [Neighbourhood offices](https://data.ibb.gov.tr/dataset/muhtarlik-adres-bilgileri), İBB | GeoJSON, 0.4 MB, 984 points | Neighbourhood names |
| [Population](https://data.ibb.gov.tr/dataset/nufus-bilgileri), İBB | XLSX, 0.2 MB, years 2007 to 2025 | Residents in 2025 by district, sex and age group |
| [District borders](https://www.geoboundaries.org), geoBoundaries (Türkiye, ADM2, simplified) | GeoJSON, 3.9 MB, 973 districts | The 39 districts of İstanbul |
| [Airports](https://ourairports.com/data/), OurAirports | CSV, 12.8 MB | 47 airports, airfields and heliports in İstanbul |

Positions are stored as longitude and latitude (WGS 84, EPSG:4326). The loading script converts them to TUREF / TM30 (EPSG:5254).

## What has to be fixed

**Health institutions**

- Two neighbourhood names have turned into dates. `2024-05-19` is 19 Mayıs (Kadıköy 110 rows, Şişli 90, Büyükçekmece 14). `2024-07-15` is 15 Temmuz (Bağcılar 34).
- 528 rows are marked as hospitals, but some are not, such as "Mega Şehir". Searching for the word "hastane" is not enough, because it misses real ones such as "Cerrahpaşa Tıp Fakültesi Kadın Doğum".
- One hospital can have several rows. Rows within 150 m of each other become one site, which leaves about 290 hospitals.
- 1,057 rows are family health centres. Three pairs share exactly the same position, which leaves 1,054 places.

**Neighbourhood offices**

- `Muhtarlık Adı` names the neighbourhood that the office serves. `Mahalle Adı` is only its address, and about 110 offices stand in another neighbourhood.
- The two İBB files write some names differently. "Merkez" in the health file is "Güngören Merkez" here.
- Three offices have no district. It has to come from their position.
- The longitude field is spelled `Longtitude`.

**Population**

- Every sex and age group is a column of its own, from `Erkek ve 0-4` to `Kadın ve 90+`. The 38 columns of the 39 districts become 1,482 rows, and these must add up to 15,754,053 residents.

**District borders**

- Adalar is called "Prince Islands".

**Airports**

- İstanbul is `iso_region` = `TR-34`, with 50 rows. We leave out two closed airports and one seaplane base.

## Licences

- **İBB Open Data License** ([text](https://data.ibb.gov.tr/license)): free to use and share if we name the source and link to the licence. It asks for this sentence: "Atıf 4.0 Uluslararası (CC BY 4.0) kapsamında lisanslanan kamu sektörü bilgilerini içerir."
- **ODbL 1.0** ([text](https://opendatacommons.org/licenses/odbl/1-0/)): for the district borders, which come from OpenStreetMap. We must credit "© OpenStreetMap contributors". If we publish a database made from the borders, it must have the same licence.
- **Public domain**: for the airports, with no conditions.
