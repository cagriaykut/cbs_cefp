-- 5. Checks. The last table lists every check. If one of them fails, the script ends with an error.
-- Run it after 04_queries.sql, because it uses the view sdg_share. It changes nothing in the database.

SET client_encoding = 'UTF8';
SET timezone = 'Europe/Istanbul';

DROP TABLE IF EXISTS check_result;
CREATE TEMP TABLE check_result (nr integer GENERATED ALWAYS AS IDENTITY, what text, found text, ok boolean);


-- ------------------------------------------------------------------ size

INSERT INTO check_result (what, found, ok)
SELECT 'at least 200 rows in ' || name, n::text, n >= 200
FROM (VALUES ('area', (SELECT count(*) FROM area)), ('population_group', (SELECT count(*) FROM population_group)),
             ('health_facility', (SELECT count(*) FROM health_facility)), ('drone_base', (SELECT count(*) FROM drone_base)),
             ('drone', (SELECT count(*) FROM drone)), ('aed', (SELECT count(*) FROM aed)),
             ('no_fly_zone', (SELECT count(*) FROM no_fly_zone)), ('emergency', (SELECT count(*) FROM emergency)),
             ('drone_mission', (SELECT count(*) FROM drone_mission)), ('ambulance_run', (SELECT count(*) FROM ambulance_run)),
             ('volunteer', (SELECT count(*) FROM volunteer)), ('volunteer_alert', (SELECT count(*) FROM volunteer_alert))) t(name, n);

INSERT INTO check_result (what, found, ok)
SELECT 'residents in 2025 add up to 15,754,053', sum(residents)::text, sum(residents) = 15754053 FROM population_group WHERE year = 2025;


-- ------------------------------------------------------------------ rules: how many rows break them

INSERT INTO check_result (what, found, ok)
SELECT what, n || ' wrong', n = 0
FROM (VALUES
  ('R1: every emergency has an ambulance',
   (SELECT count(*) FROM emergency e WHERE NOT EXISTS (SELECT 1 FROM ambulance_run r WHERE r.emergency_id = e.emergency_id))),
  ('every emergency has a drone mission, even if nothing flew',
   (SELECT count(*) FROM emergency e WHERE NOT EXISTS (SELECT 1 FROM drone_mission m WHERE m.emergency_id = e.emergency_id))),
  ('R2: no route crosses a zone that was closed during the mission',
   (SELECT count(*) FROM drone_mission m JOIN no_fly_zone z
    ON ST_Intersects(z.geom, m.route) AND tstzrange(z.valid_from, z.valid_to) && tstzrange(m.requested_at, m.closed_at, '[]'))),
  ('every route starts at the base of the drone and ends at the patient',
   (SELECT count(*) FROM drone_mission m JOIN emergency e USING (emergency_id) JOIN drone d USING (drone_id)
    JOIN drone_base b USING (base_id) JOIN health_facility f USING (facility_id)
    WHERE NOT ST_Equals(ST_StartPoint(m.route), f.geom) OR NOT ST_Equals(ST_EndPoint(m.route), e.geom) OR b.status <> 'active')),
  ('R3: no launch in rain, in too much wind or out of range',
   (SELECT count(*) FROM drone_mission m JOIN drone d USING (drone_id)
    WHERE m.launched_at IS NOT NULL AND (m.raining OR m.wind_ms > d.max_wind_ms OR 2 * ST_Length(m.route) > d.max_range_m))),
  ('R7: alerts only within 500 m, with a valid certificate and consent',
   (SELECT count(*) FROM volunteer_alert l JOIN volunteer v USING (volunteer_id) JOIN emergency e USING (emergency_id)
    WHERE NOT ST_DWithin(v.geom, e.geom, 500) OR v.certificate_expires_on < l.sent_at::date OR v.consent_on IS NULL OR v.consent_on > l.sent_at::date)),
  ('one AED is never on two missions at once',
   (SELECT count(*) FROM drone_mission a JOIN drone_mission b ON a.aed_id = b.aed_id AND a.mission_id < b.mission_id
    AND tstzrange(a.requested_at, a.closed_at) && tstzrange(b.requested_at, b.closed_at))),
  ('R12: every emergency lies in its own neighbourhood',
   (SELECT count(*) FROM emergency e JOIN area a USING (area_id) WHERE a.level <> 'neighbourhood' OR NOT ST_Intersects(a.geom, e.geom)))
) t(what, n);


-- ------------------------------------------------------------------ rules: does the database refuse wrong data

-- Runs a statement and always takes it back. Returns the rule that refused it, or "accepted".
CREATE OR REPLACE FUNCTION pg_temp.try(statement text) RETURNS text LANGUAGE plpgsql AS $$
DECLARE
  rule text;
BEGIN
  EXECUTE statement;
  RAISE EXCEPTION 'accepted';
EXCEPTION WHEN OTHERS THEN
  GET STACKED DIAGNOSTICS rule = CONSTRAINT_NAME;
  RETURN coalesce(nullif(rule, ''), SQLERRM);
END $$;

INSERT INTO check_result (what, found, ok)
SELECT 'refused: ' || what, answer, answer LIKE rule
FROM (VALUES
  ('R9, a second mission while the drone is still on one', 'one_mission_at_a_time',
   'INSERT INTO drone_mission (emergency_id, drone_id, status, requested_at)
    SELECT emergency_id, drone_id, ''awaiting_launch'', launched_at FROM drone_mission WHERE status = ''completed'' ORDER BY mission_id LIMIT 1'),
  ('R10, a drone requested before the call', 'The drone was requested before the call',
   'UPDATE drone_mission SET requested_at = requested_at - interval ''1 day'' WHERE mission_id = 1'),
  ('R10, a take-off before the request', 'launch_after_request',
   'UPDATE drone_mission SET launched_at = requested_at - interval ''1 second'' WHERE mission_id = (SELECT min(mission_id) FROM drone_mission WHERE status = ''completed'')'),
  ('R10, a delivery before the take-off', 'delivery_after_launch',
   'UPDATE drone_mission SET delivered_at = launched_at - interval ''1 second'' WHERE mission_id = (SELECT min(mission_id) FROM drone_mission WHERE status = ''completed'')'),
  ('R10, pads attached before the delivery', 'pads_after_delivery',
   'UPDATE drone_mission SET attached_at = delivered_at - interval ''1 second'' WHERE mission_id = (SELECT min(mission_id) FROM drone_mission WHERE status = ''completed'')'),
  ('R10, a mission closed before the delivery', 'closed_last',
   'UPDATE drone_mission SET closed_at = delivered_at - interval ''1 second'' WHERE mission_id = (SELECT min(mission_id) FROM drone_mission WHERE status = ''completed'')'),
  ('R5, a take-off without a flight notice', 'notice_before_launch',
   'UPDATE drone_mission SET flight_notice_no = NULL WHERE mission_id = (SELECT min(mission_id) FROM drone_mission WHERE status = ''completed'')'),
  ('R11, the exact place of a volunteer', 'rounded_to_100_m',
   'UPDATE volunteer SET geom = ST_Translate(geom, 7, 0) WHERE volunteer_id = 1'),
  ('R12, a call from Ankara', 'This place is outside%',
   'UPDATE emergency SET geom = ST_Transform(ST_Point(32.85, 39.93, 4326), 5254) WHERE emergency_id = 1')
) t(what, rule, statement)
CROSS JOIN LATERAL (SELECT pg_temp.try(statement) AS answer) a;

-- R12 the other way round: a wrong neighbourhood is corrected. R3: a drone that is sent out is no longer ready.
DO $$
DECLARE
  own    bigint;
  after  bigint;
  before boolean;
  answer text;
BEGIN
  SELECT area_id INTO own FROM emergency WHERE emergency_id = 1;
  SELECT ready INTO before FROM drone_readiness WHERE drone_id = 17;
  BEGIN
    UPDATE emergency SET area_id = 1 WHERE emergency_id = 1 RETURNING area_id INTO after;
    UPDATE drone_mission SET drone_id = 17, status = 'awaiting_launch' WHERE status = 'requested';
    SELECT problems INTO answer FROM drone_readiness WHERE drone_id = 17;
    RAISE EXCEPTION 'take it back';
  EXCEPTION WHEN raise_exception THEN
    NULL;
  END;
  INSERT INTO check_result (what, found, ok) VALUES
    ('R12: a neighbourhood typed by hand is corrected', format('stays %s', after), after = own),
    ('R3: drone 17 is ready until it is sent out', format('ready: %s, then: %s', before, answer), before AND answer = 'on a mission');
END $$;


-- ------------------------------------------------------------------ does the artificial year follow its sources

INSERT INTO check_result (what, found, ok)
SELECT format('%s: %s expected', what, target), round(found::numeric, 1)::text, abs(found - target) <= tolerance
FROM (
  SELECT 'treated arrests per 100,000 residents' AS what, 56 AS target,
         100000.0 * count(*) / (SELECT sum(residents) FROM district) AS found, 2 AS tolerance FROM emergency WHERE finding = 'treated_arrest'
  UNION ALL SELECT 'men, %', 61.1, 100 * avg((patient_sex = 'male')::integer), 1 FROM emergency
  UNION ALL SELECT 'mean age', 67, avg(patient_age), 0.5 FROM emergency
  UNION ALL SELECT 'arrests at home, %', 61.3, 100 * avg((place = 'home')::integer), 1 FROM emergency
  UNION ALL SELECT 'arrests with a witness, %', 83.9, 100 * avg(witnessed::integer), 1.5 FROM emergency
  UNION ALL SELECT 'CPR by a bystander, %', 2.9, 100 * avg(bystander_cpr::integer), 0.6 FROM emergency
  UNION ALL SELECT 'rhythm that a shock can treat, %', 10.8, 100 * avg(shockable::integer), 1 FROM emergency
  UNION ALL SELECT 'survivors among treated arrests, %', 4.4, 100 * avg((outcome = 'survived')::integer), 0.7 FROM emergency WHERE finding = 'treated_arrest'
  UNION ALL SELECT 'deaths from a coronary cause, %', 46.3, 100 * avg((cause_icd10 = 'I24.9')::integer), 1.5 FROM emergency WHERE outcome = 'died'
  UNION ALL SELECT 'not sent because of the weather, %', 17, 100 * avg((end_reason = 'bad_weather')::integer), 1 FROM (SELECT coalesce(end_reason, '') AS end_reason FROM drone_mission) m
  UNION ALL SELECT 'cancelled before take-off, %', 12, 100 * avg((status = 'not_sent' AND coalesce(end_reason, '') = 'cancelled')::integer), 1 FROM drone_mission
  UNION ALL SELECT 'technical fault before take-off, %', 7, 100 * avg((coalesce(end_reason, '') = 'technical_fault')::integer), 1 FROM drone_mission
  UNION ALL SELECT 'stopped after take-off, % of launches', 19, 100 * avg((status = 'aborted')::integer), 1.5 FROM drone_mission WHERE launched_at IS NOT NULL
  UNION ALL SELECT 'median seconds from call to request', 119, percentile_cont(0.5) WITHIN GROUP (ORDER BY extract(epoch FROM requested_at - called_at)), 3 FROM drone_mission JOIN emergency USING (emergency_id)
  UNION ALL SELECT 'median seconds from request to take-off', 80, percentile_cont(0.5) WITHIN GROUP (ORDER BY extract(epoch FROM launched_at - requested_at)), 1 FROM drone_mission
  UNION ALL SELECT 'alerts that volunteers accept, %', 35, 100 * avg((response = 'accepted')::integer), 1 FROM volunteer_alert
  UNION ALL SELECT CASE WHEN rural THEN 'median minutes to the ambulance, rural' ELSE 'median minutes to the ambulance, city' END,
                   CASE WHEN rural THEN 20 ELSE 7.5 END,
                   percentile_cont(0.5) WITHIN GROUP (ORDER BY extract(epoch FROM first_at - called_at) / 60), CASE WHEN rural THEN 1 ELSE 0.2 END
            FROM (SELECT emergency_id, min(arrived_at) AS first_at FROM ambulance_run GROUP BY emergency_id) r
            JOIN emergency USING (emergency_id) JOIN area USING (area_id) JOIN district USING (district_id) GROUP BY rural
) s;

-- Q7 has to find the district risks that I planted. With about 130 deaths in a district some noise is left.
INSERT INTO check_result (what, found, ok)
SELECT 'Q7 finds the planted district risks (correlation at least 0.8)', round(corr(s.percent, planted_risk(d.district_id))::numeric, 2)::text,
       corr(s.percent, planted_risk(d.district_id)) >= 0.8
FROM sdg_share s
JOIN district d ON d.name = s.place
WHERE s.sex = 'both';


SELECT nr, what, found, CASE WHEN ok THEN 'ok' ELSE 'FAILED' END AS result FROM check_result ORDER BY nr;

DO $$
BEGIN
  IF EXISTS (SELECT 1 FROM check_result WHERE ok IS NOT TRUE) THEN
    RAISE EXCEPTION 'At least one check failed';
  END IF;
END $$;
