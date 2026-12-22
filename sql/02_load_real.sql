-- 2. Load and clean the real open data.
-- Run it from the project folder, because the file paths start there.
-- data/README.md lists the errors that I fix here.

SET client_encoding = 'UTF8';

CREATE TEMP TABLE raw_district   (name text, geojson text);
CREATE TEMP TABLE raw_population (district text, year smallint, sex text, age_from smallint, residents integer);
CREATE TEMP TABLE raw_facility   (row_no integer GENERATED ALWAYS AS IDENTITY, name text, category text, district text,
                                  neighbourhood text, longitude float8, latitude float8);
CREATE TEMP TABLE raw_office     (row_no integer GENERATED ALWAYS AS IDENTITY, name text, district text,
                                  address_neighbourhood text, longitude float8, latitude float8);
CREATE TEMP TABLE raw_airport    (name text, type text, longitude float8, latitude float8);

\copy raw_district FROM 'data/districts.csv' WITH (FORMAT csv, HEADER)
\copy raw_population FROM 'data/population.csv' WITH (FORMAT csv, HEADER)
\copy raw_facility (name, category, district, neighbourhood, longitude, latitude) FROM 'data/health_facilities.csv' WITH (FORMAT csv, HEADER)
\copy raw_office (name, district, address_neighbourhood, longitude, latitude) FROM 'data/neighbourhood_offices.csv' WITH (FORMAT csv, HEADER)
\copy raw_airport FROM 'data/airports.csv' WITH (FORMAT csv, HEADER)

-- Small letters without Turkish letters, so that two spellings of a name can be compared.
CREATE FUNCTION pg_temp.ascii(t text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT lower(translate(t, 'İIıŞşĞğÜüÖöÇçÂâ', 'iiissgguuooccaa') COLLATE "C") $$;

-- The same without spaces, signs and the words for neighbourhood, village and office.
CREATE FUNCTION pg_temp.plain(t text) RETURNS text LANGUAGE sql IMMUTABLE AS $$
  SELECT regexp_replace(pg_temp.ascii(t), '\m(mah|mh|mahalle|mahallesi|koy|koyu|muhtarl\w*)\M|[^a-z0-9]', '', 'g') $$;


-- ------------------------------------------------------------------ districts and residents

INSERT INTO area (name, level, geom)
SELECT name, 'district', ST_Multi(ST_Transform(ST_GeomFromGeoJSON(geojson), 5254))
FROM raw_district
ORDER BY name COLLATE "C";

INSERT INTO population_group (area_id, year, sex, age_from, residents)
SELECT a.area_id, r.year, r.sex, r.age_from, r.residents
FROM raw_population r
JOIN area a ON a.name = r.district;


-- ------------------------------------------------------------------ neighbourhoods

-- Two neighbourhood names have turned into dates in the source file. Some facility names contain double or no-break
-- spaces (character 160), so a search for them would find nothing.
CREATE TEMP TABLE facility AS
SELECT r.row_no, trim(regexp_replace(translate(r.name, chr(160), ' '), ' +', ' ', 'g')) AS name, r.category, d.area_id AS district_id,
       pg_temp.plain(CASE r.neighbourhood WHEN '2024-05-19' THEN '19 Mayıs'
                                          WHEN '2024-07-15' THEN '15 Temmuz'
                                          ELSE r.neighbourhood END) AS key,
       ST_Transform(ST_Point(r.longitude, r.latitude, 4326), 5254) AS geom
FROM raw_facility r
JOIN area d ON pg_temp.plain(d.name) = pg_temp.plain(r.district);

-- Three offices carry the name of the next district, and three have no district, so I take it from their position.
CREATE TEMP TABLE office AS
SELECT o.row_no, o.name, o.own, o.address, o.geom, d.area_id AS district_id
FROM (SELECT row_no,
             regexp_replace(name, '( Mahalle(si)?)? Muhtarl.*$', '') AS name,
             pg_temp.plain(name) AS own,
             pg_temp.plain(address_neighbourhood) AS address,
             CASE pg_temp.plain(name) WHEN 'rumelihisari' THEN 'Sarıyer'
                                      WHEN 'muradiye' THEN 'Beşiktaş'
                                      WHEN 'pazarici' THEN 'Gaziosmanpaşa'
                                      ELSE district END AS district,
             ST_Transform(ST_Point(longitude, latitude, 4326), 5254) AS geom
      FROM raw_office) o
JOIN area d ON CASE WHEN o.district IS NULL THEN ST_Contains(d.geom, o.geom)
                    ELSE pg_temp.plain(d.name) = pg_temp.plain(o.district) END;

-- Which neighbourhood does an office serve? Normally the one in its name. Some names are written differently in the
-- health file ("Avcılar Merkez" is "Merkez" there). Then the address of the office gives the name used in that file,
-- as long as no other office has it.
CREATE TEMP TABLE served AS
SELECT o.row_no, o.name, o.district_id, o.address, o.geom,
       CASE WHEN NOT EXISTS (SELECT 1 FROM facility f WHERE (f.district_id, f.key) = (o.district_id, o.own))
             AND EXISTS (SELECT 1 FROM facility f WHERE (f.district_id, f.key) = (o.district_id, o.address))
             AND NOT EXISTS (SELECT 1 FROM office x WHERE (x.district_id, x.own) = (o.district_id, o.address))
            THEN o.address ELSE o.own END AS key
FROM office o;

-- Points whose neighbourhood is known: facilities, and offices that stand in the neighbourhood they serve.
CREATE TEMP TABLE label AS
SELECT DISTINCT ON (district_id, geom) district_id, key, geom
FROM (SELECT f.district_id, f.key, f.geom, 1 AS choice, f.row_no
      FROM facility f
      WHERE EXISTS (SELECT 1 FROM served s WHERE (s.district_id, s.key) = (f.district_id, f.key))
      UNION ALL
      SELECT district_id, key, geom, 2, row_no FROM served WHERE key = address) p
ORDER BY district_id, geom, choice, row_no;

-- A neighbourhood without any such point gets the position of its office, even if that is next door.
INSERT INTO label (district_id, key, geom)
SELECT DISTINCT ON (s.district_id, s.key) s.district_id, s.key, s.geom
FROM served s
WHERE NOT EXISTS (SELECT 1 FROM label l WHERE (l.district_id, l.key) = (s.district_id, s.key))
ORDER BY s.district_id, s.key, s.row_no;

-- Every place belongs to the neighbourhood of the nearest known point. Voronoi cells draw exactly these borders.
CREATE TEMP TABLE cell AS
SELECT d.area_id AS district_id,
       (ST_Dump(ST_VoronoiPolygons((SELECT ST_Collect(l.geom) FROM label l WHERE l.district_id = d.area_id), 0, d.geom))).geom
FROM area d;

CREATE INDEX ON label USING gist (geom);
ANALYZE label;
ANALYZE cell;

INSERT INTO area (name, level, district_id, geom)
SELECT n.name, 'neighbourhood', d.area_id,
       ST_Multi(ST_CollectionExtract(ST_Intersection(d.geom, ST_Union(c.geom)), 3))
FROM cell c
JOIN label l ON l.district_id = c.district_id AND ST_Contains(c.geom, l.geom)
JOIN area d ON d.area_id = c.district_id
CROSS JOIN LATERAL (SELECT s.name FROM served s WHERE (s.district_id, s.key) = (l.district_id, l.key)
                    ORDER BY s.row_no LIMIT 1) n
GROUP BY d.area_id, l.key, n.name
ORDER BY d.area_id, l.key COLLATE "C";


-- ------------------------------------------------------------------ hospitals and family health centres

-- Some rows are marked as hospitals but are not ("Mega Şehir"), so the name must also sound like a hospital.
-- Rows within 150 m of each other become one site with the shortest name.
-- Family health centres: three pairs share exactly the same position.
WITH hospital AS (
  SELECT row_no, name, geom, ST_ClusterDBSCAN(geom, 150, 1) OVER (ORDER BY row_no) AS site
  FROM facility
  WHERE category LIKE '%Hastane%'
    AND pg_temp.ascii(name) ~ 'hasta(ha)?ne|hospital|tip fak|universite|saglik.*(uygulama|arastirma)|dogum|egitim ve arastirma'
), site AS (
  (SELECT DISTINCT ON (site) row_no, name, 'hospital' AS kind, geom FROM hospital ORDER BY site, length(name), row_no)
  UNION ALL
  (SELECT DISTINCT ON (geom) row_no, name, 'family_health_centre', geom
   FROM facility WHERE category = 'Aile Sağlığı Merkezi' ORDER BY geom, row_no)
)
INSERT INTO health_facility (name, kind, area_id, geom)
SELECT s.name, s.kind, a.area_id, s.geom
FROM site s
CROSS JOIN LATERAL (SELECT area_id FROM area WHERE level = 'neighbourhood' ORDER BY geom <-> s.geom, area_id LIMIT 1) a
ORDER BY s.kind, s.row_no;


-- ------------------------------------------------------------------ permanent no-fly zones

-- The positions are real, the sizes are my assumption. Closed airports and the seaplane base are left out.
INSERT INTO no_fly_zone (name, colour, reason, valid_from, geom)
SELECT name, 'red', CASE type WHEN 'heliport' THEN 'heliport' ELSE 'airport' END, '2025-01-01 00:00+03',
       ST_Buffer(ST_Transform(ST_Point(longitude, latitude, 4326), 5254),
                 CASE type WHEN 'heliport' THEN 300 WHEN 'small_airport' THEN 1500 ELSE 5000 END)
FROM raw_airport
WHERE type IN ('large_airport', 'medium_airport', 'small_airport', 'heliport')
ORDER BY name COLLATE "C", longitude;

ANALYZE;
