"""Save the five open files in data/raw/ and write the CSV files that the database loads.

Run: python data/get_data.py
Needs Python 3.8 or later and openpyxl. Files that are already in data/raw/ are not downloaded again.
"""
import csv
import json
import urllib.request
from pathlib import Path

from openpyxl import load_workbook

HERE = Path(__file__).resolve().parent
RAW = HERE / "raw"
IBB = "https://data.ibb.gov.tr/api/3/action/package_show?id="
BORDERS = "https://www.geoboundaries.org/api/current/gbOpen/TUR/ADM2/"
AIRPORTS = "https://davidmegginson.github.io/ourairports-data/airports.csv"
YEAR = 2025


def get(url):
    request = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0"})
    with urllib.request.urlopen(request, timeout=120) as answer:
        return answer.read()


def save(name, find_url):
    path = RAW / name
    if not path.exists():
        path.write_bytes(get(find_url()))
        print(f"saved {name}, {path.stat().st_size / 1e6:.1f} MB")
    return path


def ibb(dataset, kind):
    """Address of the first file of this kind on an İBB dataset page."""
    files = json.loads(get(IBB + dataset))["result"]["resources"]
    return next(f["url"] for f in files if f["format"].upper() == kind)


def write(name, header, rows):
    rows = list(rows)
    with open(HERE / name, "w", encoding="utf-8", newline="") as f:
        out = csv.writer(f, lineterminator="\n")
        out.writerow(header)
        out.writerows(rows)
    print(f"{name}: {len(rows)} rows")


def sheet(path):
    return load_workbook(path, read_only=True, data_only=True).worksheets[0].iter_rows(values_only=True)


def main():
    RAW.mkdir(exist_ok=True)
    health = save("health.xlsx", lambda: ibb("istanbul-saglik-kurum-ve-kuruluslari-verisi", "XLSX"))
    offices = save("offices.geojson", lambda: ibb("muhtarlik-adres-bilgileri", "GEOJSON"))
    people = save("population.xlsx", lambda: ibb("nufus-bilgileri", "XLSX"))
    borders = save("districts.geojson", lambda: json.loads(get(BORDERS))["simplifiedGeometryGeoJSON"])
    airports = save("airports.csv", lambda: AIRPORTS)

    # name, main category, category, district, neighbourhood, address, latitude, longitude
    rows = sheet(health)
    next(rows)
    write("health_facilities.csv", ["name", "category", "district", "neighbourhood", "longitude", "latitude"],
          ([r[0], r[2], r[3], str(r[4])[:10] if hasattr(r[4], "year") else r[4], r[7], r[6]] for r in rows if any(r)))

    features = json.loads(offices.read_text(encoding="utf-8-sig"))["features"]
    keys = ["Muhtarlık Adı", "İlçe Adı", "Mahalle Adı", "Longtitude", "Latitude"]
    write("neighbourhood_offices.csv", ["name", "district", "address_neighbourhood", "longitude", "latitude"],
          ([f["properties"][k] for k in keys] for f in features))

    # year, district, district code, then one column for each sex and age group: "Erkek ve 0-4" ... "Kadın ve 90+"
    rows = sheet(people)
    groups = [("male" if c.startswith("Erkek") else "female", int(c.split()[-1].split("-")[0].rstrip("+")))
              for c in next(rows)[3:]]
    this_year = [r for r in rows if str(r[0]) == str(YEAR)]
    write("population.csv", ["district", "year", "sex", "age_from", "residents"],
          ([r[1], YEAR, sex, age, n] for r in this_year for (sex, age), n in zip(groups, r[3:])))

    names = {r[1] for r in this_year}
    shapes = json.loads(borders.read_text(encoding="utf-8"))["features"]
    found = [({"Prince Islands": "Adalar"}.get(s["properties"]["shapeName"], s["properties"]["shapeName"]), s["geometry"])
             for s in shapes]
    found = [(name, json.dumps(shape)) for name, shape in found if name in names]
    assert sorted(n for n, _ in found) == sorted(names), "every district needs exactly one border"
    write("districts.csv", ["name", "geojson"], sorted(found))

    with open(airports, encoding="utf-8", newline="") as f:
        write("airports.csv", ["name", "type", "longitude", "latitude"],
              ([a["name"], a["type"], a["longitude_deg"], a["latitude_deg"]]
               for a in csv.DictReader(f) if a["iso_region"] == "TR-34"))


if __name__ == "__main__":
    main()
