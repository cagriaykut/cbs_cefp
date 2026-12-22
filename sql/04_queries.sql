-- 4. The seven queries. docs/results.md explains the answers.
-- Q1 to Q3 answer the open call for the dispatcher and the pilot. Q4 to Q7 study the whole year for the planner.
-- Drones, calls, flights and volunteers are artificial, so the numbers say nothing about real life in İstanbul.

SET client_encoding = 'UTF8';
SET timezone = 'Europe/Istanbul';


-- Q1. Which ready drone can bring an AED to the open call soonest in a straight line, and in how many minutes?
-- One row for each base in range, nearest first. The answer is the first row where "blocked_by" is empty.
-- Minutes: 80 s until take-off, then the flight, then 62 s to lower the AED.
SELECT r.drone_id, r.base, round(way.metres) AS metres,
       round((80 + way.metres / d.speed_ms::float8 + 62)::numeric / 60, 1) AS minutes,
       (SELECT string_agg(z.name, ', ')
        FROM no_fly_zone z
        WHERE ST_Intersects(z.geom, way.line)
          AND tstzrange(z.valid_from, z.valid_to) && tstzrange(system_now(), system_now() + interval '30 minutes')) AS blocked_by
FROM drone_mission m
JOIN emergency e USING (emergency_id)
CROSS JOIN (SELECT DISTINCT ON (base_id) * FROM drone_readiness WHERE ready ORDER BY base_id, drone_id) r
JOIN drone d ON d.drone_id = r.drone_id
CROSS JOIN LATERAL (SELECT r.geom <-> e.geom AS metres, ST_MakeLine(r.geom, e.geom) AS line) way
WHERE m.status = 'requested'
  AND way.metres <= d.max_range_m / 2
  AND m.wind_ms <= d.max_wind_ms AND NOT m.raining
ORDER BY way.metres;


-- Q2. A zone blocks the nearest drone. What is the shortest way round, and is it quicker than the answer of Q1?
-- I build a small graph. The nodes are the base, the patient and the corners of a line 50 m outside each closed zone.
-- Two nodes are connected if no zone lies between them. Dijkstra's algorithm then finds the shortest path.
DROP TABLE IF EXISTS q2_trip, q2_zone, q2_node, q2_edge;

CREATE TEMP TABLE q2_trip AS
SELECT r.drone_id, r.base, d.speed_ms::float8 AS speed_ms, r.geom AS start, e.geom AS finish
FROM drone_mission m
JOIN emergency e USING (emergency_id)
CROSS JOIN drone_readiness r
JOIN drone d ON d.drone_id = r.drone_id
WHERE m.status = 'requested' AND r.ready
ORDER BY r.geom <-> e.geom, r.drone_id
LIMIT 1;

CREATE TEMP TABLE q2_zone AS
SELECT z.geom
FROM no_fly_zone z
JOIN q2_trip t ON ST_DWithin(z.geom, ST_MakeLine(t.start, t.finish), 3000)     -- a trip of up to 6 km cannot get farther away
WHERE tstzrange(z.valid_from, z.valid_to) && tstzrange(system_now(), system_now() + interval '30 minutes');

CREATE TEMP TABLE q2_node AS
SELECT row_number() OVER (ORDER BY kind) AS id, geom       -- 1 is the base, 2 is the patient
FROM (SELECT 1 AS kind, start AS geom FROM q2_trip
      UNION ALL
      SELECT 2, finish FROM q2_trip
      UNION ALL
      SELECT 3, (ST_DumpPoints(ST_Buffer(geom, 50, 'join=mitre'))).geom FROM q2_zone) n;

CREATE TEMP TABLE q2_edge AS
SELECT row_number() OVER () AS id, a.id AS source, b.id AS target, a.geom <-> b.geom AS cost
FROM q2_node a
JOIN q2_node b ON b.id > a.id
WHERE NOT EXISTS (SELECT 1 FROM q2_zone z WHERE ST_Intersects(z.geom, ST_MakeLine(a.geom, b.geom)));

SELECT t.drone_id, t.base, round(t.start <-> t.finish) AS straight_metres, round(w.metres) AS detour_metres,
       round((80 + w.metres / t.speed_ms + 62)::numeric / 60, 1) AS minutes, ST_AsText(w.route, 0) AS route
FROM q2_trip t
CROSS JOIN (SELECT max(p.agg_cost) AS metres, ST_MakeLine(n.geom ORDER BY p.path_seq) AS route
            FROM pgr_dijkstra('SELECT id, source, target, cost FROM q2_edge', 1, 2, directed => false) p
            JOIN q2_node n ON n.id = p.node) w;


-- Q3. Which volunteers are within 500 m of the open call? They are alerted, nearest first.
-- The caller is alone and has to stay with the patient (R8), so a volunteer should fetch the AED.
SELECT v.volunteer_id, round(v.geom <-> e.geom) AS metres, v.certificate_expires_on
FROM drone_mission m
JOIN emergency e USING (emergency_id)
JOIN volunteer v ON ST_DWithin(v.geom, e.geom, 500)
WHERE m.status = 'requested'
  AND v.active AND v.consent_on <= system_now()::date AND v.certificate_expires_on >= system_now()::date
ORDER BY v.geom <-> e.geom;


-- Q4. Who arrives first in each district, the drone or the ambulance, and by how many minutes?
-- All calls where the drone delivered an AED. Minutes and kilometres are medians, minutes are counted from the call.
-- The totals for city, rural districts and all of İstanbul come first.
SELECT coalesce(d.name, CASE WHEN d.rural THEN 'Rural districts' WHEN NOT d.rural THEN 'City districts' ELSE 'İstanbul' END) AS place,
       count(*) AS deliveries,
       round(100 * avg((t.drone < t.ambulance)::integer)) AS drone_first_pct,
       round(percentile_cont(0.5) WITHIN GROUP (ORDER BY t.drone)::numeric, 1) AS drone_minutes,
       round(percentile_cont(0.5) WITHIN GROUP (ORDER BY t.ambulance)::numeric, 1) AS ambulance_minutes,
       round(percentile_cont(0.5) WITHIN GROUP (ORDER BY t.ambulance - t.drone)::numeric, 1) AS minutes_saved,
       round(percentile_cont(0.5) WITHIN GROUP (ORDER BY ST_Length(m.route))::numeric / 1000, 1) AS flight_km
FROM drone_mission m
JOIN emergency e USING (emergency_id)
JOIN area a USING (area_id)
JOIN district d USING (district_id)
CROSS JOIN LATERAL (SELECT extract(epoch FROM m.delivered_at - e.called_at) / 60 AS drone,
                           extract(epoch FROM min(r.arrived_at) - e.called_at) / 60 AS ambulance
                    FROM ambulance_run r WHERE r.emergency_id = e.emergency_id) t
WHERE m.delivered_at IS NOT NULL
GROUP BY GROUPING SETS ((), (d.rural), (d.rural, d.name))
ORDER BY grouping(d.rural) DESC, grouping(d.name) DESC, minutes_saved DESC;


-- Q5. Which treated arrests could no active base reach within 5 minutes?
-- 5 minutes minus take-off and lowering leave 158 s of flight, which is 2,100 m. The straight path must be clear.
-- It is a view because Q6 needs the same arrests.
CREATE OR REPLACE VIEW unreached_arrest AS
SELECT e.emergency_id, e.called_at, e.geom, a.district_id,
       EXISTS (SELECT 1 FROM no_fly_zone z
               WHERE ST_Intersects(z.geom, e.geom) AND tstzrange(z.valid_from, z.valid_to) @> e.called_at) AS inside_zone
FROM emergency e
JOIN area a USING (area_id)
WHERE e.finding = 'treated_arrest'
  AND NOT EXISTS (SELECT 1
                  FROM drone_base b
                  JOIN health_facility f USING (facility_id)
                  WHERE b.status = 'active' AND ST_DWithin(f.geom, e.geom, 2100)
                    AND NOT EXISTS (SELECT 1 FROM no_fly_zone z
                                    WHERE ST_Intersects(z.geom, ST_MakeLine(f.geom, e.geom))
                                      AND tstzrange(z.valid_from, z.valid_to) @> e.called_at));

SELECT coalesce(d.name, 'İstanbul') AS place, count(*) AS treated_arrests, count(u.emergency_id) AS unreached,
       round(100.0 * count(u.emergency_id) / count(*)) AS unreached_pct,
       count(*) FILTER (WHERE u.inside_zone) AS inside_a_zone,
       count(*) FILTER (WHERE NOT u.inside_zone) AS too_far_or_blocked
FROM emergency e
JOIN area a USING (area_id)
JOIN district d USING (district_id)
LEFT JOIN unreached_arrest u USING (emergency_id)
WHERE e.finding = 'treated_arrest'
GROUP BY GROUPING SETS ((), (d.name))
ORDER BY grouping(d.name) DESC, unreached DESC;


-- Q6. Which family health centres should get the next bases?
-- Two factors from the Scopus paper (Claesson 2016), each scaled from 0 to 1: how many unreached arrests the site would
-- bring within 5 minutes, and how late the ambulance was there. City: 50% and 50%. Rural districts: 20% and 80%.
-- City and rural sites are two lists. A site within 2,100 m of a better one is skipped. A site needs at least 5 such
-- arrests, because the average delay of two or three arrests is only chance.
WITH RECURSIVE unreached AS MATERIALIZED (                 -- worked out once, not again for every site
  SELECT u.emergency_id, u.called_at, u.geom, extract(epoch FROM min(r.arrived_at) - u.called_at)::float8 / 60 AS ambulance_minutes
  FROM unreached_arrest u
  JOIN ambulance_run r USING (emergency_id)
  GROUP BY u.emergency_id, u.called_at, u.geom
), gain AS (
  SELECT f.facility_id, f.name, f.geom, d.name AS district, d.rural, count(*) AS arrests, avg(u.ambulance_minutes) AS ambulance_minutes
  FROM health_facility f
  JOIN area a USING (area_id)
  JOIN district d USING (district_id)
  JOIN unreached u ON ST_DWithin(f.geom, u.geom, 2100)
  WHERE f.kind = 'family_health_centre'
    AND NOT EXISTS (SELECT 1 FROM no_fly_zone z
                    WHERE ST_Intersects(z.geom, ST_MakeLine(f.geom, u.geom)) AND tstzrange(z.valid_from, z.valid_to) @> u.called_at)
  GROUP BY f.facility_id, d.name, d.rural
  HAVING count(*) >= 5
), scaled AS (
  SELECT *, (arrests - min(arrests) OVER w)::float8 / (max(arrests) OVER w - min(arrests) OVER w) AS many,
         (ambulance_minutes - min(ambulance_minutes) OVER w) / (max(ambulance_minutes) OVER w - min(ambulance_minutes) OVER w) AS late
  FROM gain
  WINDOW w AS (PARTITION BY rural)
), score AS (
  SELECT *, CASE WHEN rural THEN 0.2 * many + 0.8 * late ELSE 0.5 * many + 0.5 * late END AS score FROM scaled
), pick AS (                                               -- take the best site, then the best one far enough from it, and so on
  SELECT list.rural, 0 AS place, NULL::bigint AS facility_id, NULL::geometry AS taken FROM (VALUES (true), (false)) AS list(rural)
  UNION ALL
  SELECT p.rural, p.place + 1, s.facility_id, ST_Collect(p.taken, s.geom)
  FROM pick p
  CROSS JOIN LATERAL (SELECT s.facility_id, s.geom FROM score s
                      WHERE s.rural = p.rural AND (p.taken IS NULL OR NOT ST_DWithin(s.geom, p.taken, 2100))
                      ORDER BY s.score DESC, s.facility_id LIMIT 1) s
  WHERE p.place < 10
)
SELECT CASE WHEN s.rural THEN 'rural' ELSE 'city' END AS list, p.place, s.name, s.district, s.arrests,
       round(s.ambulance_minutes::numeric, 1) AS ambulance_minutes, round(s.score::numeric, 2) AS score
FROM pick p
JOIN score s USING (facility_id)
ORDER BY s.rural, p.place;


-- Q7. How large is the cardiac arrest part of SDG 3.4.1 in each district, for women and men?
-- WHO's steps for the eight age groups from 30 to 69: death rate, then the chance of dying within the five years of the
-- group, then 1 minus the chance of surviving all eight. PostgreSQL has no product, so I add logarithms.
-- Only causes on the SDG list count. It is a view because the checks need the same numbers.
CREATE OR REPLACE VIEW sdg_share AS
WITH death AS (
  SELECT a.district_id, e.patient_sex AS sex, e.patient_age / 5 * 5 AS age_from, count(*) AS deaths
  FROM emergency e
  JOIN area a USING (area_id)
  WHERE e.outcome = 'died' AND e.called_at >= '2025-01-01 00:00+03' AND e.called_at < '2026-01-01 00:00+03'
    AND (left(e.cause_icd10, 3) BETWEEN 'I00' AND 'I99' OR left(e.cause_icd10, 3) BETWEEN 'C00' AND 'C97'
         OR left(e.cause_icd10, 3) BETWEEN 'E10' AND 'E14' OR left(e.cause_icd10, 3) BETWEEN 'J30' AND 'J98')
  GROUP BY 1, 2, 3
), rate AS (
  SELECT d.name, p.sex, p.age_from, coalesce(sum(x.deaths), 0) AS deaths,
         coalesce(sum(x.deaths), 0)::float8 / sum(p.residents) AS per_resident
  FROM population_group p
  JOIN district d ON d.district_id = p.area_id
  LEFT JOIN death x ON (x.district_id, x.sex, x.age_from) = (p.area_id, p.sex, p.age_from)
  WHERE p.year = 2025 AND p.age_from BETWEEN 30 AND 65
  GROUP BY GROUPING SETS ((d.name, p.sex, p.age_from), (d.name, p.age_from), (p.sex, p.age_from), (p.age_from))
)
SELECT coalesce(name, 'İstanbul') AS place, coalesce(sex, 'both') AS sex, sum(deaths)::integer AS deaths,
       100 * (1 - exp(sum(ln(1 - 5 * per_resident / (1 + 2.5 * per_resident))))) AS percent
FROM rate
GROUP BY name, sex;

SELECT place,
       round(max(percent) FILTER (WHERE sex = 'female')::numeric, 2) AS women_pct,
       round(max(percent) FILTER (WHERE sex = 'male')::numeric, 2) AS men_pct,
       round(max(percent) FILTER (WHERE sex = 'both')::numeric, 2) AS both_pct,
       max(deaths) FILTER (WHERE sex = 'both') AS deaths,
       string_agg(sex, ', ' ORDER BY sex) FILTER (WHERE deaths < 20) AS uncertain       -- fewer than 20 deaths
FROM sdg_share
GROUP BY place
ORDER BY place = 'İstanbul' DESC, both_pct DESC;
