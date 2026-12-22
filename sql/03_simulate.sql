-- 3. One artificial year, 2025: bases, drones, AEDs, volunteers, closed zones, calls, ambulances and flights.
-- Run it from the project folder, after 02_load_real.sql.
-- docs/design.md, section 9, says where every number comes from. [1] is Schierbeck 2023, [3] is Şener 2024.

SET client_encoding = 'UTF8';
SET timezone = 'Europe/Istanbul';


-- ------------------------------------------------------------------ random numbers

-- A random number from 0 to 1 that depends only on a row number and a label ("2025" is my seed).
-- random() would depend on the order in which the rows are read. This way every run gives the same data.
CREATE FUNCTION rnd(id bigint, what text) RETURNS float8 LANGUAGE sql IMMUTABLE AS $$
  SELECT (hashtextextended('2025 ' || what, id) & 4503599627370495) / 4503599627370496::float8 $$;

-- Normal distribution with mean 0 and standard deviation 1 (Box-Muller method).
CREATE FUNCTION rnd_normal(id bigint, what text) RETURNS float8 LANGUAGE sql IMMUTABLE AS $$
  SELECT sqrt(-2 * ln(1 - rnd(id, what || ' a'))) * cos(2 * pi() * rnd(id, what || ' b')) $$;

-- A time or speed with this median and these quartiles, the way the papers report them.
-- Log-normal, because times have a long tail. Cut at 2.5 standard deviations, so there are no absurd values.
CREATE FUNCTION rnd_spread(median float8, q1 float8, q3 float8, id bigint, what text) RETURNS float8 LANGUAGE sql IMMUTABLE AS $$
  SELECT median * exp(ln(q3 / q1) / 1.349 * greatest(-2.5, least(2.5, rnd_normal(id, what)))) $$;

-- The difference I plant on purpose: each district has a hidden risk from 0.7 to 1.3. Q7 has to find it again.
CREATE FUNCTION planted_risk(district_id bigint) RETURNS float8 LANGUAGE sql IMMUTABLE AS $$
  SELECT 0.7 + 0.6 * rnd(district_id, 'risk') $$;


-- ------------------------------------------------------------------ random places

-- Pharmacies stand where people live, so places near them do not end up in a forest or in the sea.
CREATE TEMP TABLE raw_pharmacy (name text, category text, district text, neighbourhood text, longitude float8, latitude float8);
\copy raw_pharmacy FROM 'data/health_facilities.csv' WITH (FORMAT csv, HEADER)

CREATE TEMP TABLE pharmacy AS
SELECT d.district_id, p.geom, count(*) OVER (PARTITION BY d.district_id) AS total,
       row_number() OVER (PARTITION BY d.district_id ORDER BY ST_X(p.geom), ST_Y(p.geom)) AS nr
FROM (SELECT ST_Transform(ST_Point(longitude, latitude, 4326), 5254) AS geom FROM raw_pharmacy WHERE category = 'Eczane') p
JOIN district d ON ST_Contains(d.geom, p.geom);
CREATE INDEX ON pharmacy (district_id, nr);

-- A line from 0 to 1 for each sex and age group. Every district gets a piece as long as its residents times its risk.
-- The group "all" ignores age, sex and risk. It places volunteers and temporary zones.
CREATE TEMP TABLE piece AS
SELECT sex, age_from, district_id,
       sum(weight) OVER (PARTITION BY sex, age_from ORDER BY district_id) / sum(weight) OVER (PARTITION BY sex, age_from) AS upto
FROM (SELECT sex, age_from, area_id AS district_id, residents * planted_risk(area_id) AS weight FROM population_group WHERE year = 2025
      UNION ALL
      SELECT 'all', 0, district_id, residents FROM district) w;
CREATE INDEX ON piece (sex, age_from, upto);

CREATE FUNCTION pg_temp.random_district(s text, age_group integer, u float8) RETURNS bigint LANGUAGE sql STABLE AS $$
  SELECT district_id FROM piece WHERE sex = s AND age_from = age_group AND upto > u ORDER BY upto LIMIT 1 $$;

-- A spot within this radius of a random pharmacy. If it falls outside the district, I draw again.
CREATE FUNCTION pg_temp.random_spot(district bigint, radius float8, id bigint, what text) RETURNS geometry LANGUAGE plpgsql STABLE AS $$
DECLARE
  spot  geometry;
  label text;
BEGIN
  FOR attempt IN 1..50 LOOP
    label := what || attempt;
    SELECT ST_Translate(p.geom, r * cos(a), r * sin(a)) INTO spot
    FROM pharmacy p, (SELECT radius * sqrt(rnd(id, label || ' r')) AS r, 2 * pi() * rnd(id, label || ' a') AS a) q
    WHERE p.district_id = district AND p.nr = 1 + floor(rnd(id, label || ' p') * p.total);
    IF (SELECT ST_Contains(geom, spot) FROM area WHERE area_id = district) THEN
      RETURN spot;
    END IF;
  END LOOP;
  RAISE EXCEPTION 'No spot found in district %', district;
END $$;


-- ------------------------------------------------------------------ bases, drones, AEDs

-- Bases stand at family health centres outside the permanent zones. "nr" numbers the centres of a district at random.
CREATE TEMP TABLE site AS
SELECT h.facility_id, h.geom, row_number() OVER (PARTITION BY a.district_id ORDER BY rnd(h.facility_id, 'base')) AS nr
FROM health_facility h
JOIN area a USING (area_id)
WHERE h.kind = 'family_health_centre' AND NOT EXISTS (SELECT 1 FROM no_fly_zone z WHERE ST_Intersects(z.geom, h.geom));

-- 80 active bases, at least 1.5 km from each other: first one in every district, then at random.
DO $$
DECLARE
  s record;
BEGIN
  FOR s IN SELECT * FROM site ORDER BY nr > 1, rnd(facility_id, 'base') LOOP
    IF NOT EXISTS (SELECT 1 FROM drone_base JOIN site b USING (facility_id) WHERE ST_DWithin(b.geom, s.geom, 1500)) THEN
      INSERT INTO drone_base (facility_id, status, opened_on)
      VALUES (s.facility_id, 'active', date '2023-01-01' + (rnd(s.facility_id, 'opened') * 700)::integer);
    END IF;
    EXIT WHEN (SELECT count(*) FROM drone_base) = 80;
  END LOOP;
END $$;

-- 25 closed and 100 planned bases at other centres.
INSERT INTO drone_base (facility_id, status, opened_on)
SELECT facility_id, CASE WHEN n <= 25 THEN 'closed' ELSE 'planned' END,
       CASE WHEN n <= 25 THEN date '2020-01-01' + (rnd(facility_id, 'opened') * 700)::integer END
FROM (SELECT facility_id, row_number() OVER (ORDER BY rnd(facility_id, 'other base')) AS n
      FROM site WHERE facility_id NOT IN (SELECT facility_id FROM drone_base)) s
WHERE n <= 125
ORDER BY n;

-- Drones 1 to 195 stand at the active bases, two or three at each. The last 25 are old ones at the closed bases.
-- Speed, range and wind limit are those of the drone in [1].
INSERT INTO drone (base_id, registration_no, status, battery_pct, speed_ms, max_range_m, max_wind_ms)
SELECT b.base_id, 'TR-AED-' || lpad(n::text, 3, '0'),
       CASE WHEN n > 195 THEN 'retired' WHEN rnd(n, 'maintenance') < 0.06 THEN 'maintenance' ELSE 'in_service' END,
       CASE WHEN rnd(n, 'charging') < 0.08 THEN 20 + 60 * rnd(n, 'battery') ELSE 80 + 20 * rnd(n, 'battery') END,
       13.3, 12000, 8
FROM generate_series(1, 220) n
JOIN (SELECT base_id, status, row_number() OVER (PARTITION BY status ORDER BY base_id) AS nr FROM drone_base) b
  ON (b.status, b.nr) = (CASE WHEN n <= 195 THEN 'active' ELSE 'closed' END, CASE WHEN n <= 195 THEN 1 + (n - 1) % 80 ELSE n - 195 END)
ORDER BY n;

-- AED number n belongs to the same base as drone number n would. Most of the first 195 are fitted to that drone,
-- the other AEDs are in store. The dates are seen from system_now().
INSERT INTO aed (drone_id, serial_no, oednet_no, battery_pct, pads_expire_on, last_test_on)
SELECT CASE WHEN n <= 195 AND rnd(n, 'fitted') < 0.95 THEN n END,
       'SN-' || lpad((100000 + 900000 * rnd(n, 'serial'))::integer::text, 6, '0') || '-' || n, 'OED-34-' || lpad(n::text, 5, '0'),
       70 + 30 * rnd(n, 'aed battery'),
       date '2025-12-01' + (rnd(n, 'pads') * 750)::integer,
       date '2025-12-31' - (rnd(n, 'test') * 30)::integer
FROM generate_series(1, 260) n
ORDER BY n;


-- ------------------------------------------------------------------ volunteers and temporary zones

INSERT INTO volunteer (certificate_no, certificate_expires_on, consent_on, active, geom)
SELECT 'IY-' || lpad(n::text, 5, '0'),
       date '2025-03-01' + (rnd(n, 'expires') * 1000)::integer,
       CASE WHEN rnd(n, 'no consent') > 0.03 THEN date '2024-01-01' + (rnd(n, 'consent') * 450)::integer END,
       rnd(n, 'active') < 0.95,
       ST_SnapToGrid(pg_temp.random_spot(pg_temp.random_district('all', 0, rnd(n, 'volunteer')), 500, n, 'volunteer'), 100)
FROM generate_series(1, 2000) n
ORDER BY n;

-- 40% last 3 to 8 hours, 60% last 1 to 30 days. Orange means that the airspace is reserved for someone else.
INSERT INTO no_fly_zone (name, colour, reason, valid_from, valid_to, geom)
SELECT 'Temporary zone ' || n, CASE WHEN NOT short AND kind < 3 THEN 'orange' ELSE 'red' END,
       CASE WHEN short THEN (ARRAY['football match', 'concert', 'official visit'])[kind]
            ELSE (ARRAY['flights of another operator', 'aerial photography', 'security operation'])[kind] END,
       starts, starts + CASE WHEN short THEN (3 + 5 * length) * interval '1 hour' ELSE (1 + 29 * length) * interval '1 day' END,
       ST_Buffer(pg_temp.random_spot(pg_temp.random_district('all', 0, rnd(n, 'zone')), 1500, n, 'zone'), 300 + 1200 * rnd(n, 'zone size'))
FROM (SELECT n, rnd(n, 'zone short') < 0.4 AS short, rnd(n, 'zone length') AS length, 1 + floor(3 * rnd(n, 'zone kind'))::integer AS kind,
             date_trunc('hour', timestamptz '2025-01-01' + rnd(n, 'zone start') * interval '365 days') AS starts
      FROM generate_series(1, 300) n) z
ORDER BY n;


-- ------------------------------------------------------------------ calls

-- Causes of cardiac arrest in [3], added up from top to bottom. The study does not say what "others" are,
-- so I use three diseases that are not on the SDG list.
CREATE TEMP TABLE cause (upto float8, icd10 text);
INSERT INTO cause VALUES
  (0.463, 'I24.9'), (0.514, 'E87.8'), (0.557, 'I26.9'), (0.573, 'J45.9'),   -- coronary, electrolytes, lung embolism, asthma
  (0.589, 'W74'), (0.598, 'X49'), (0.607, 'I64'), (0.610, 'W87'),           -- drowning, poisoning, stroke, electric current
  (0.612, 'T78.2'), (0.614, 'I97.8'), (0.616, 'I97.1'),                     -- allergic shock, after stent, after bypass
  (0.663, 'A41.9'), (0.710, 'K92.2'), (0.756, 'N18.9'),                     -- others: blood poisoning, bleeding, kidney disease
  (1.001, 'R99');                                                           -- unknown

-- 56 treated arrests per 100,000 residents are 35% of all calls: 8,822 / 0.35 = 25,206 calls. Numbered in order of time.
CREATE TEMP TABLE call AS
SELECT id, called_at,
       least(100, greatest(18, round(67 + 15.2 * rnd_normal(id, 'age'))))::integer AS age,
       CASE WHEN rnd(id, 'sex') < 0.611 THEN 'male' ELSE 'female' END AS sex,
       CASE WHEN rnd(id, 'finding') < 0.35 THEN 'treated_arrest'
            WHEN rnd(id, 'finding') < 0.675 THEN 'dead_on_arrival' ELSE 'other_condition' END AS finding,
       rnd(id, 'survival') < 0.044 AS lucky
FROM (SELECT row_number() OVER (ORDER BY called_at) AS id, called_at
      FROM (SELECT timestamptz '2025-01-01' + rnd(n, 'time') * interval '365 days' AS called_at FROM generate_series(1, 25206) n) t) c;

-- Rows are inserted in order, so emergency_id is the number of the call.
INSERT INTO emergency (called_at, geom, place, caller_alone, patient_age, patient_sex,
                       finding, witnessed, bystander_cpr, shockable, outcome, cause_icd10)
SELECT c.called_at,
       pg_temp.random_spot(pg_temp.random_district(sex, least(90, age / 5 * 5), rnd(id, 'district')), 500, id, 'call'),
       CASE WHEN p < 0.613 THEN 'home' WHEN p < 0.735 THEN 'public_area' WHEN p < 0.750 THEN 'workplace'
            WHEN p < 0.787 THEN 'nursing_home' ELSE 'other' END,
       rnd(id, 'alone') < 0.5,
       age, sex, finding,
       CASE WHEN finding = 'treated_arrest' THEN rnd(id, 'witnessed') < 0.839 END,
       CASE WHEN finding = 'treated_arrest' THEN rnd(id, 'cpr') < 0.029 END,
       CASE WHEN finding = 'treated_arrest' THEN rnd(id, 'shockable') < 0.108 END,
       o.outcome,
       CASE WHEN o.outcome = 'died' THEN (SELECT icd10 FROM cause WHERE upto > rnd(id, 'cause') ORDER BY upto LIMIT 1) END
FROM call c
CROSS JOIN LATERAL (SELECT rnd(id, 'place') AS p,
                           CASE WHEN finding = 'other_condition' THEN NULL
                                WHEN finding = 'treated_arrest' AND lucky THEN 'survived' ELSE 'died' END AS outcome) o
ORDER BY id;


-- ------------------------------------------------------------------ ambulances

-- The nearest hospital decides where the patient goes. Its distance also makes the ambulance later in remote places.
-- The constants give medians of 7.5 minutes from call to arrival in the city and 20 in the rural districts.
CREATE TEMP TABLE ride AS
SELECT e.emergency_id AS id, e.called_at, e.finding, h.facility_id AS hospital_id,
       (CASE WHEN d.rural THEN 15.7 + 1.0 * h.km ELSE 3.8 + 2.2 * h.km END) * interval '1 minute' AS usual_ride
FROM emergency e
JOIN area a USING (area_id)
JOIN district d USING (district_id)
CROSS JOIN LATERAL (SELECT f.facility_id, (f.geom <-> e.geom) / 1000 AS km
                    FROM health_facility f WHERE f.kind = 'hospital'
                    ORDER BY f.geom <-> e.geom, f.facility_id LIMIT 1) h;

-- One ambulance for every call (R1), and a second one for 3% of them. A person who is already dead is not taken to hospital.
INSERT INTO ambulance_run (emergency_id, vehicle_code, sent_at, arrived_at, hospital_id, hospital_at)
SELECT id, 'AMB-' || lpad((1 + floor(300 * rnd(id, 'vehicle' || k)))::text, 3, '0'),
       t.sent_at, t.sent_at + t.ride, t.hospital_id,
       CASE WHEN t.hospital_id IS NOT NULL THEN t.sent_at + 2 * t.ride + rnd_spread(18, 14, 23, id, 'on scene') * interval '1 minute' END
FROM ride r
CROSS JOIN generate_series(1, CASE WHEN rnd(id, 'second ambulance') < 0.03 THEN 2 ELSE 1 END) k
CROSS JOIN LATERAL (SELECT r.called_at + rnd_spread(117, 81, 154, id, 'ambulance') * interval '1 second' + (k - 1) * interval '3 minutes' AS sent_at,
                           r.usual_ride * rnd_spread(1, 0.85, 1.18, id, 'ride' || k) AS ride,
                           CASE WHEN r.finding <> 'dead_on_arrival' AND k = 1 THEN r.hospital_id END AS hospital_id) t
ORDER BY id, k;


-- ------------------------------------------------------------------ drone requests

-- What would happen to each request if a drone is found. Weather is drawn per hour, so calls in the same hour share it.
-- The chances are set so that, of all calls, 17% end with bad weather, 12% are cancelled and 7% have a technical fault [1].
CREATE TEMP TABLE request AS
SELECT q.*, rnd(hour, 'rain') < 0.12 AS raining, round((5.385 * sqrt(-ln(1 - rnd(hour, 'wind'))))::numeric, 1) AS wind_ms,
       requested_at + rnd_spread(80, 77, 86, id, 'take-off') * interval '1 second' AS launch_at,
       least(60, rnd_spread(48, 43, 57, id, 'speed')) / 3.6 AS speed_ms,        -- the drone in [1] flies at most 60 km/h
       rnd_spread(62, 52, 74, id, 'lowering') AS lowering_s,
       rnd(id, 'before take-off') AS before_takeoff,
       rnd(id, 'after take-off') < 0.19 AS stopped,
       0.2 + 0.8 * rnd(id, 'turned back') AS turned_back,                       -- share of the way when the drone turns back
       tstzrange(requested_at, requested_at + interval '30 minutes') AS busy    -- no mission takes longer than this
FROM (SELECT r.*, extract(epoch FROM requested_at)::bigint / 3600 AS hour
      FROM (SELECT emergency_id AS id, geom, called_at + rnd_spread(119, 78, 206, emergency_id, 'request') * interval '1 second' AS requested_at
            FROM emergency) r) q;

ALTER TABLE request ADD COLUMN inside_zone boolean;
UPDATE request r SET inside_zone = EXISTS (
  SELECT 1 FROM no_fly_zone z WHERE ST_Intersects(z.geom, r.geom) AND tstzrange(z.valid_from, z.valid_to) && r.busy);
CREATE INDEX ON request (id);
ANALYZE request;

-- Straight paths from every active base in range (6 km out, 6 km back). A path is blocked if it crosses a closed zone.
CREATE TEMP TABLE leg AS
SELECT r.id, b.base_id, b.geom AS start, r.geom AS finish, r.busy, ST_MakeLine(b.geom, r.geom) AS route, b.geom <-> r.geom AS metres,
       EXISTS (SELECT 1 FROM no_fly_zone z
               WHERE ST_Intersects(z.geom, ST_MakeLine(b.geom, r.geom)) AND tstzrange(z.valid_from, z.valid_to) && r.busy) AS blocked
FROM request r
JOIN (SELECT base_id, geom FROM drone_base JOIN health_facility USING (facility_id) WHERE status = 'active') b ON ST_DWithin(b.geom, r.geom, 6000)
WHERE NOT r.inside_zone;


-- ------------------------------------------------------------------ ways round a zone

-- A detour is worth a try only if the base is nearer than the best base with a clear path. limit_m is that distance.
CREATE TEMP TABLE blocked_leg AS
SELECT row_number() OVER (ORDER BY l.id, l.base_id) * 1000 AS nr, l.id, l.base_id, l.start, l.finish, l.route, l.busy, c.limit_m
FROM leg l
JOIN (SELECT id, coalesce(min(metres) FILTER (WHERE NOT blocked), 6000) AS limit_m FROM leg GROUP BY id) c USING (id)
WHERE l.blocked AND l.metres < c.limit_m;

CREATE TEMP TABLE obstacle AS
SELECT b.nr, z.geom
FROM blocked_leg b
JOIN no_fly_zone z ON ST_DWithin(z.geom, b.route, b.limit_m / 2) AND tstzrange(z.valid_from, z.valid_to) && b.busy;

-- Nodes of a small graph for each blocked path: the base, the patient, and the corners of a line 50 m outside each zone.
CREATE TEMP TABLE node AS
SELECT nr AS node_id, nr, start AS geom, 0::float8 AS from_start, start <-> finish AS to_finish FROM blocked_leg
UNION ALL
SELECT nr + 1, nr, finish, start <-> finish, 0 FROM blocked_leg
UNION ALL
SELECT c.nr + 1 + row_number() OVER (PARTITION BY c.nr ORDER BY ST_X(c.geom), ST_Y(c.geom)), c.nr, c.geom, b.start <-> c.geom, c.geom <-> b.finish
FROM (SELECT DISTINCT o.nr, (ST_DumpPoints(ST_Buffer(o.geom, 50, 'join=mitre'))).geom FROM obstacle o) c
JOIN blocked_leg b USING (nr)
WHERE (b.start <-> c.geom) + (c.geom <-> b.finish) < b.limit_m;
CREATE INDEX ON node (nr);
CREATE INDEX ON obstacle (nr);
ANALYZE node, obstacle, blocked_leg;

-- Edges: pairs of nodes that see each other past every zone.
CREATE TEMP TABLE edge AS
SELECT row_number() OVER () AS id, a.node_id AS source, b.node_id AS target, a.geom <-> b.geom AS cost
FROM blocked_leg k
JOIN node a ON a.nr = k.nr
JOIN node b ON b.nr = k.nr AND b.node_id > a.node_id
WHERE (a.geom <-> b.geom) + least(a.from_start + b.to_finish, b.from_start + a.to_finish) < k.limit_m
  AND NOT EXISTS (SELECT 1 FROM obstacle o WHERE o.nr = k.nr AND ST_Intersects(o.geom, ST_MakeLine(a.geom, b.geom)));

-- Every way in which a drone could reach a call: clear straight paths and the shortest detours.
CREATE TEMP TABLE way AS
SELECT id, base_id, route, metres FROM leg WHERE NOT blocked
UNION ALL
SELECT b.id, b.base_id, ST_MakeLine(n.geom ORDER BY p.path_seq), max(p.agg_cost)
FROM pgr_dijkstra('SELECT id, source, target, cost FROM edge',
                  'SELECT nr AS source, nr + 1 AS target FROM blocked_leg', directed => false) p
JOIN node n ON n.node_id = p.node
JOIN blocked_leg b ON b.nr = p.start_vid
GROUP BY b.id, b.base_id;
CREATE INDEX ON way (id);
ANALYZE way;


-- ------------------------------------------------------------------ choosing the drone

-- Call by call, because a drone that is busy cannot be chosen (R9). The quickest free drone with an AED flies (R2).
-- After landing, a technician needs one hour to fit a new AED and to charge the battery. A delivered AED is back
-- after one day. Both times are my assumptions.
CREATE TEMP TABLE aed_home AS
SELECT a.aed_id, d.base_id FROM aed a JOIN drone d ON d.drone_id = 1 + (a.aed_id - 1) % 80;
CREATE TEMP TABLE chosen (id bigint PRIMARY KEY, drone_id bigint, aed_id bigint, route geometry, metres float8, landed_at timestamptz);

DO $$
DECLARE
  drone_free timestamptz[] := array_fill(timestamptz '2025-01-01', ARRAY[220]);   -- since when each drone is free
  aed_free   timestamptz[] := array_fill(timestamptz '2025-01-01', ARRAY[260]);
  r          record;
  c          record;
  launched   boolean;
  landed     timestamptz;
BEGIN
  FOR r IN SELECT * FROM request WHERE NOT inside_zone ORDER BY requested_at, id LOOP
    SELECT w.route, w.metres, d.drone_id, a.aed_id INTO c
    FROM way w
    JOIN drone d ON d.base_id = w.base_id AND drone_free[d.drone_id] <= r.requested_at
    JOIN aed_home a ON a.base_id = w.base_id AND aed_free[a.aed_id] <= r.requested_at
    WHERE w.id = r.id
    ORDER BY w.metres, drone_free[d.drone_id], d.drone_id, aed_free[a.aed_id], a.aed_id
    LIMIT 1;
    CONTINUE WHEN NOT FOUND;

    launched := NOT r.raining AND r.wind_ms <= 8 AND r.before_takeoff >= 0.30;
    landed := r.launch_at + CASE WHEN NOT launched THEN 0
                                 WHEN r.stopped THEN 2 * r.turned_back * c.metres / r.speed_ms
                                 ELSE 2 * c.metres / r.speed_ms + r.lowering_s END * interval '1 second';
    INSERT INTO chosen VALUES (r.id, c.drone_id, c.aed_id, c.route, c.metres, landed);
    drone_free[c.drone_id] := landed + CASE WHEN launched THEN interval '1 hour' ELSE interval '0' END;
    aed_free[c.aed_id] := landed + CASE WHEN launched AND NOT r.stopped THEN interval '1 day'
                                        WHEN launched THEN interval '1 hour' ELSE interval '0' END;
  END LOOP;
END $$;

-- What happened to each request. The first problem that comes up is the reason (the states are in the state diagram).
CREATE TEMP TABLE result AS
SELECT r.*, c.drone_id, c.aed_id, c.route, c.landed_at, r.launch_at + (c.metres / r.speed_ms + r.lowering_s) * interval '1 second' AS drop_at,
       CASE WHEN r.inside_zone THEN 'inside_zone'
            WHEN c.id IS NULL THEN 'no_route'
            WHEN r.raining OR r.wind_ms > 8 THEN 'bad_weather'
            WHEN r.before_takeoff < 0.19 THEN 'cancelled'
            WHEN r.before_takeoff < 0.30 THEN 'technical_fault' END AS not_sent,
       CASE WHEN r.stopped THEN CASE WHEN rnd(r.id, 'link') < 3 / 14.0 THEN 'link_lost' ELSE 'cancelled' END END AS turned_back_because
FROM request r
LEFT JOIN chosen c USING (id);

INSERT INTO drone_mission (emergency_id, drone_id, aed_id, status, end_reason, requested_at, launched_at, delivered_at, attached_at,
                           closed_at, wind_ms, raining, altitude_m, flight_notice_no, route)
SELECT r.id, r.drone_id, r.aed_id,
       CASE WHEN not_sent IS NOT NULL THEN 'not_sent' WHEN stopped THEN 'aborted' ELSE 'completed' END,
       coalesce(not_sent, turned_back_because),
       requested_at,
       CASE WHEN not_sent IS NULL THEN launch_at END,
       CASE WHEN not_sent IS NULL AND NOT stopped THEN drop_at END,
       attached_at,
       greatest(coalesce(landed_at, requested_at), attached_at),
       wind_ms, raining,
       CASE WHEN drone_id IS NOT NULL THEN 65 END,                               -- flight height in [1]
       CASE WHEN drone_id IS NOT NULL THEN 'IHA-2025-' || lpad(r.id::text, 6, '0') END,
       route
FROM result r
JOIN emergency e ON e.emergency_id = r.id
CROSS JOIN LATERAL (SELECT min(arrived_at) AS ambulance_at FROM ambulance_run WHERE emergency_id = r.id) a
-- In [1] a bystander used the AED in one third of the treated arrests where the drone came first.
CROSS JOIN LATERAL (SELECT CASE WHEN not_sent IS NULL AND NOT stopped AND e.finding = 'treated_arrest' AND drop_at < ambulance_at
                                 AND rnd(r.id, 'attached') < 1 / 3.0
                                THEN drop_at + least(interval '90 seconds', 0.8 * (ambulance_at - drop_at)) END AS attached_at) t
ORDER BY r.id;


-- ------------------------------------------------------------------ volunteer alerts

-- Everyone within 500 m who has a valid certificate and has given consent (R7). 35% accept: my assumption.
-- They walk fast (2 m/s), and the way on foot is 1.4 times the straight line.
INSERT INTO volunteer_alert (emergency_id, volunteer_id, sent_at, response, arrived_at)
SELECT r.id, v.volunteer_id, r.requested_at, a.response,
       CASE WHEN a.response = 'accepted' THEN r.requested_at + (60 + 1.4 * (v.geom <-> r.geom) / 2) * interval '1 second' END
FROM request r
JOIN volunteer v ON ST_DWithin(v.geom, r.geom, 500)
                AND v.active AND v.consent_on <= r.requested_at::date AND v.certificate_expires_on >= r.requested_at::date
CROSS JOIN LATERAL (SELECT CASE WHEN u < 0.35 THEN 'accepted' WHEN u < 0.60 THEN 'declined' ELSE 'no_answer' END AS response
                    FROM (SELECT rnd(r.id * 10000 + v.volunteer_id, 'response') AS u) x) a
ORDER BY r.id, v.volunteer_id;


-- ------------------------------------------------------------------ one open call

-- A call that has just come in, seen from system_now(). Q1, Q2 and Q3 answer it, so it still waits for a drone.
-- I chose a place where a closed zone lies between the patient and the nearest base.
WITH new_call AS (
  INSERT INTO emergency (called_at, geom, place, caller_alone, patient_age, patient_sex)
  VALUES (system_now() - interval '2 minutes', ST_Transform(ST_Point(28.7643, 40.9936, 4326), 5254), 'home', true, 58, 'male')
  RETURNING emergency_id
), ambulance AS (
  INSERT INTO ambulance_run (emergency_id, vehicle_code, sent_at)
  SELECT emergency_id, 'AMB-117', system_now() FROM new_call
)
INSERT INTO drone_mission (emergency_id, status, requested_at, wind_ms, raining)
SELECT emergency_id, 'requested', system_now(), 4.2, false FROM new_call;

ANALYZE;
