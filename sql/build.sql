-- Builds the database "aed_drones" in one go. Run it from the project folder:
--   psql -U postgres -f sql/build.sql
-- To build it again, delete the old one first: DROP DATABASE aed_drones;

\set ON_ERROR_STOP on
\set QUIET on
\pset pager off

CREATE DATABASE aed_drones ENCODING 'UTF8' TEMPLATE template0;
\connect aed_drones
SET client_min_messages = warning;   -- no notes about tables that do not exist yet

\echo '1. Tables, rules and indexes'
\ir 01_schema.sql
\echo '2. Real data'
\ir 02_load_real.sql
\echo '3. Artificial year (about half a minute)'
\ir 03_simulate.sql
\echo '4. Queries'
\ir 04_queries.sql
\echo '5. Checks'
\ir 05_checks.sql
\echo 'The database aed_drones is ready.'
