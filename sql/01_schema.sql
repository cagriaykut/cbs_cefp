-- 1. Tables, rules and indexes.
-- The rule numbers (R3, R9, ...) are the ones in docs/design.md, section 4.
-- Every geometry is in EPSG:5254 (TUREF / TM30), so distances and lengths come out in metres.

SET client_encoding = 'UTF8';

CREATE EXTENSION postgis;
CREATE EXTENSION pgrouting;    -- finds the shortest way round a zone (Q2)
CREATE EXTENSION btree_gist;   -- lets one constraint compare a drone and a period of time (R9)

-- The artificial year ends on 31 December 2025, so the clock of this system stands still at noon on the next day.
-- A live system would return now() here.
CREATE FUNCTION system_now() RETURNS timestamptz LANGUAGE sql STABLE
AS $$ SELECT timestamptz '2026-01-01 12:00+03' $$;


-- ------------------------------------------------------------------ real data

CREATE TABLE area (
  area_id      bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  name         text NOT NULL,
  level        text NOT NULL CHECK (level IN ('district', 'neighbourhood')),
  district_id  bigint REFERENCES area,             -- the district of a neighbourhood
  geom         geometry(MultiPolygon, 5254) NOT NULL,
  CHECK ((level = 'neighbourhood') = (district_id IS NOT NULL)),
  UNIQUE NULLS NOT DISTINCT (district_id, name)
);

CREATE TABLE population_group (
  area_id      bigint REFERENCES area,             -- always a district
  year         smallint,
  sex          text CHECK (sex IN ('female', 'male')),
  age_from     smallint CHECK (age_from BETWEEN 0 AND 90 AND age_from % 5 = 0),   -- 30 means 30 to 34, 90 means 90 and older
  residents    integer NOT NULL CHECK (residents >= 0),
  PRIMARY KEY (area_id, year, sex, age_from)
);

-- Districts with their residents. Rural means fewer than 300 residents per km2 (my assumption).
CREATE VIEW district AS
SELECT a.area_id AS district_id, a.name, a.geom, p.residents,
       p.residents / (ST_Area(a.geom) / 1e6) < 300 AS rural
FROM area a
JOIN (SELECT area_id, sum(residents) AS residents
      FROM population_group
      WHERE year = (SELECT max(year) FROM population_group)
      GROUP BY area_id) p USING (area_id);

CREATE TABLE health_facility (
  facility_id  bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  name         text NOT NULL,
  kind         text NOT NULL CHECK (kind IN ('family_health_centre', 'hospital')),
  area_id      bigint NOT NULL REFERENCES area,
  geom         geometry(Point, 5254) NOT NULL
);


-- ------------------------------------------------------------------ drones and closed airspace

CREATE TABLE drone_base (                          -- its position is the position of the health facility
  base_id      bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  facility_id  bigint NOT NULL UNIQUE REFERENCES health_facility,
  status       text NOT NULL CHECK (status IN ('planned', 'active', 'closed')),
  opened_on    date,
  CHECK ((status = 'planned') = (opened_on IS NULL))
);

CREATE TABLE drone (
  drone_id         bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  base_id          bigint NOT NULL REFERENCES drone_base,
  registration_no  text NOT NULL UNIQUE,
  status           text NOT NULL CHECK (status IN ('in_service', 'maintenance', 'retired')),
  battery_pct      smallint NOT NULL CHECK (battery_pct BETWEEN 0 AND 100),
  speed_ms         numeric(4, 1) NOT NULL CHECK (speed_ms > 0),
  max_range_m      integer NOT NULL CHECK (max_range_m > 0),       -- there and back
  max_wind_ms      numeric(4, 1) NOT NULL CHECK (max_wind_ms > 0)
);

CREATE TABLE aed (
  aed_id          bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  drone_id        bigint UNIQUE REFERENCES drone,  -- the drone that carries it now, empty when it is in store
  serial_no       text NOT NULL UNIQUE,
  oednet_no       text NOT NULL UNIQUE,            -- number in the national AED register
  battery_pct     smallint NOT NULL CHECK (battery_pct BETWEEN 0 AND 100),
  pads_expire_on  date NOT NULL,
  last_test_on    date NOT NULL
);

CREATE TABLE no_fly_zone (
  zone_id     bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  name        text NOT NULL,
  colour      text NOT NULL CHECK (colour IN ('red', 'orange')),   -- red: closed, orange: reserved for someone else
  reason      text NOT NULL,
  valid_from  timestamptz NOT NULL,
  valid_to    timestamptz CHECK (valid_to > valid_from),           -- empty: permanent
  geom        geometry(Polygon, 5254) NOT NULL
);


-- ------------------------------------------------------------------ emergencies

CREATE TABLE emergency (                           -- no names and no ID numbers of patients (R11)
  emergency_id   bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  called_at      timestamptz NOT NULL,
  geom           geometry(Point, 5254) NOT NULL,
  area_id        bigint NOT NULL REFERENCES area,  -- filled in by a trigger (R12)
  place          text NOT NULL CHECK (place IN ('home', 'public_area', 'workplace', 'nursing_home', 'other')),
  caller_alone   boolean NOT NULL,
  patient_age    smallint NOT NULL CHECK (patient_age BETWEEN 0 AND 120),
  patient_sex    text NOT NULL CHECK (patient_sex IN ('female', 'male')),
  -- the ambulance crew reports the rest, so it stays empty at first
  finding        text CHECK (finding IN ('treated_arrest', 'dead_on_arrival', 'other_condition')),
  witnessed      boolean,
  bystander_cpr  boolean,
  shockable      boolean,
  outcome        text CHECK (outcome IN ('survived', 'died')),
  cause_icd10    text CHECK (cause_icd10 ~ '^[A-Z][0-9]{2}(\.[0-9])?$'),
  CHECK (cause_icd10 IS NULL OR outcome = 'died'),
  CHECK (finding <> 'dead_on_arrival' OR outcome = 'died')
);

CREATE TABLE drone_mission (                       -- every attempt to send a drone, even if nothing takes off
  mission_id        bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  emergency_id      bigint NOT NULL REFERENCES emergency,
  drone_id          bigint REFERENCES drone,       -- empty when no drone could be chosen
  aed_id            bigint REFERENCES aed,
  status            text NOT NULL CHECK (status IN ('requested', 'awaiting_launch', 'flying_out', 'lowering',
                      'returning', 'recovering', 'completed', 'not_sent', 'aborted')),
  end_reason        text CHECK (end_reason IN ('inside_zone', 'no_route', 'bad_weather', 'technical_fault',
                      'notice_refused', 'cancelled', 'spot_not_clear', 'link_lost')),
  requested_at      timestamptz NOT NULL,
  launched_at       timestamptz,
  delivered_at      timestamptz,
  attached_at       timestamptz,                   -- pads on the patient's chest
  closed_at         timestamptz,
  wind_ms           numeric(4, 1),
  raining           boolean,
  altitude_m        smallint,
  flight_notice_no  text UNIQUE,
  route             geometry(LineString, 5254),
  -- R10: times in order. A missing earlier time counts as "infinity", so no step can be left out.
  CONSTRAINT launch_after_request CHECK (launched_at >= requested_at),
  CONSTRAINT delivery_after_launch CHECK (delivered_at > coalesce(launched_at, 'infinity')),
  CONSTRAINT pads_after_delivery CHECK (attached_at >= coalesce(delivered_at, 'infinity')),
  CONSTRAINT closed_last CHECK (closed_at >= greatest(requested_at, launched_at, delivered_at, attached_at)),
  -- the status has to agree with the times
  CONSTRAINT status_closed CHECK ((closed_at IS NOT NULL) = (status IN ('completed', 'not_sent', 'aborted'))),
  CONSTRAINT status_launched CHECK ((launched_at IS NOT NULL) = (status NOT IN ('requested', 'awaiting_launch', 'not_sent'))),
  CONSTRAINT status_completed CHECK (status <> 'completed' OR delivered_at IS NOT NULL),
  CONSTRAINT reason_if_failed CHECK ((end_reason IS NOT NULL) = (status IN ('not_sent', 'aborted'))),
  -- R5: no take-off without a flight notice, a route, a drone and an AED
  CONSTRAINT notice_before_launch CHECK (launched_at IS NULL OR num_nulls(flight_notice_no, route, drone_id, aed_id) = 0),
  -- R9: one drone, one mission at a time. An open mission has no end yet, so it blocks every later one.
  CONSTRAINT one_mission_at_a_time EXCLUDE USING gist (drone_id WITH =, tstzrange(requested_at, closed_at) WITH &&)
);

CREATE TABLE ambulance_run (
  run_id        bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  emergency_id  bigint NOT NULL REFERENCES emergency,
  vehicle_code  text NOT NULL,
  sent_at       timestamptz NOT NULL,
  arrived_at    timestamptz CHECK (arrived_at > sent_at),
  hospital_id   bigint REFERENCES health_facility, -- empty when the patient is not taken to a hospital
  hospital_at   timestamptz,
  CHECK (hospital_at > coalesce(arrived_at, 'infinity')),
  CHECK (hospital_at IS NULL OR hospital_id IS NOT NULL)
);

CREATE TABLE volunteer (
  volunteer_id            bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  certificate_no          text NOT NULL UNIQUE,
  certificate_expires_on  date NOT NULL,
  consent_on              date,                    -- empty: no consent, so no alerts
  active                  boolean NOT NULL,
  geom                    geometry(Point, 5254) NOT NULL,
  CONSTRAINT rounded_to_100_m CHECK (geom = ST_SnapToGrid(geom, 100))   -- R11
);

CREATE TABLE volunteer_alert (
  emergency_id  bigint REFERENCES emergency,
  volunteer_id  bigint REFERENCES volunteer,
  sent_at       timestamptz NOT NULL,
  response      text CHECK (response IN ('accepted', 'declined', 'no_answer')),   -- empty: still waiting
  arrived_at    timestamptz CHECK (arrived_at > sent_at),
  PRIMARY KEY (emergency_id, volunteer_id),
  CHECK (arrived_at IS NULL OR response = 'accepted')
);


-- ------------------------------------------------------------------ rules that need more than one table

-- R12: the neighbourhood comes from the coordinates.
-- My borders are simplified, so a call at the shore can fall just outside. That is why 500 m are allowed.
CREATE FUNCTION set_emergency_area() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  SELECT area_id INTO NEW.area_id
  FROM area
  WHERE level = 'neighbourhood' AND ST_DWithin(geom, NEW.geom, 500)
  ORDER BY geom <-> NEW.geom, area_id
  LIMIT 1;
  IF NEW.area_id IS NULL THEN
    RAISE EXCEPTION 'This place is outside İstanbul: %', ST_AsText(NEW.geom);
  END IF;
  RETURN NEW;
END $$;

CREATE TRIGGER emergency_area BEFORE INSERT OR UPDATE OF geom, area_id ON emergency
FOR EACH ROW EXECUTE FUNCTION set_emergency_area();

-- R10, first step: a drone cannot be requested before the call. A CHECK sees only its own table.
CREATE FUNCTION check_request_after_call() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
  IF NEW.requested_at < (SELECT called_at FROM emergency WHERE emergency_id = NEW.emergency_id) THEN
    RAISE EXCEPTION 'The drone was requested before the call';
  END IF;
  RETURN NEW;
END $$;

CREATE TRIGGER mission_after_call BEFORE INSERT OR UPDATE OF requested_at, emergency_id ON drone_mission
FOR EACH ROW EXECUTE FUNCTION check_request_after_call();

-- R3: which drones are ready, and everything that is wrong with the others.
-- Wind, rain and range depend on the call, so Q1 and the pilot check them.
CREATE VIEW drone_readiness AS
SELECT d.drone_id, d.registration_no, b.base_id, f.name AS base, f.geom,
       problems = '' AS ready, problems
FROM drone d
JOIN drone_base b USING (base_id)
JOIN health_facility f USING (facility_id)
LEFT JOIN aed a ON a.drone_id = d.drone_id
CROSS JOIN LATERAL concat_ws(', ',
  CASE WHEN b.status <> 'active' THEN 'base is ' || b.status END,
  CASE WHEN d.status <> 'in_service' THEN 'drone is ' || CASE d.status WHEN 'retired' THEN 'retired' ELSE 'in maintenance' END END,
  CASE WHEN d.battery_pct < 80 THEN 'battery at ' || d.battery_pct || '%' END,
  CASE WHEN a.aed_id IS NULL THEN 'no AED'
       WHEN a.pads_expire_on < system_now()::date THEN 'AED pads out of date' END,
  CASE WHEN EXISTS (SELECT 1 FROM drone_mission m WHERE m.drone_id = d.drone_id AND m.closed_at IS NULL)
       THEN 'on a mission' END) AS problems;


-- ------------------------------------------------------------------ indexes

CREATE INDEX ON area USING gist (geom);
CREATE INDEX ON health_facility USING gist (geom);
CREATE INDEX ON no_fly_zone USING gist (geom, tstzrange(valid_from, valid_to));   -- where and when
CREATE INDEX ON emergency USING gist (geom);
CREATE INDEX ON drone_mission USING gist (route);
CREATE INDEX ON volunteer USING gist (geom);

-- PostgreSQL makes no index for a foreign key by itself
CREATE INDEX ON health_facility (area_id);
CREATE INDEX ON drone (base_id);
CREATE INDEX ON emergency (area_id);
CREATE INDEX ON drone_mission (emergency_id);
CREATE INDEX ON drone_mission (aed_id);
CREATE INDEX ON ambulance_run (emergency_id);
CREATE INDEX ON ambulance_run (hospital_id);
CREATE INDEX ON volunteer_alert (volunteer_id);
