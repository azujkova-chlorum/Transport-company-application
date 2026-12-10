-- Run with psql on an isolated transport_demo or transport_e2e database after Flyway.
\set ON_ERROR_STOP on
\getenv demo_password DEMO_PASSWORD
\if :{?demo_accounts_only}
\else
  \set demo_accounts_only false
\endif

BEGIN;
DO $$
BEGIN
    IF current_database() !~ '^transport_(demo|e2e)(_[a-z0-9_]+)?$' THEN
        RAISE EXCEPTION 'Use an isolated transport_demo or transport_e2e database';
    END IF;
    IF to_regclass('work_orders') IS NULL OR NOT EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_schema = 'public' AND table_name = 'work_orders' AND column_name = 'maint_type'
    ) THEN
        RAISE EXCEPTION 'Initialize the database through Flyway before loading fixtures';
    END IF;
END $$;

\if :{?demo_password}
    SELECT length(:'demo_password') >= 12 AND octet_length(:'demo_password') <= 72 AS password_ok \gset
    \if :password_ok
    \else
        DO $$ BEGIN RAISE EXCEPTION 'DEMO_PASSWORD must be at least 12 characters and at most 72 bytes'; END $$;
    \endif
\else
    DO $$ BEGIN RAISE EXCEPTION 'Set DEMO_PASSWORD in the environment'; END $$;
\endif

CREATE EXTENSION IF NOT EXISTS pgcrypto;

WITH fixture_roles (login, role_name) AS (
    VALUES ('demo-admin', 'ROLE_ADMIN'), ('demo-dispatcher', 'ROLE_DISPATCHER'),
           ('demo-inspector', 'ROLE_INSPECTOR'), ('demo-medic', 'ROLE_MEDIC'),
           ('demo-mechanic', 'ROLE_MECHANIC'), ('demo-device', 'ROLE_DEVICE')
), inserted AS (
    INSERT INTO users(login, password)
    SELECT login, crypt(:'demo_password', gen_salt('bf', 10)) FROM fixture_roles
    RETURNING id, login
)
INSERT INTO user_roles(user_id, role_id)
SELECT inserted.id, roles.id FROM inserted JOIN fixture_roles USING (login)
JOIN roles ON roles.name = fixture_roles.role_name;

\if :demo_accounts_only
\else
    DO $$
    BEGIN
        IF EXISTS (SELECT 1 FROM cars) OR EXISTS (SELECT 1 FROM drivers)
           OR (SELECT is_called FROM cars_id_seq) THEN
            RAISE EXCEPTION 'Load the full demonstration fleet into a fresh database';
        END IF;
    END $$;

    INSERT INTO drivers(last_name, first_name, middle_name, driving_license, license_valid_to)
    SELECT 'Учебный', 'Водитель ' || n, 'Демо', 'DEMO-LIC-' || lpad(n::text, 2, '0'), current_date + 365
    FROM generate_series(1, 10) AS n;

    WITH fleet (n, latitude, longitude) AS (
        VALUES (1, 56.219904, 43.937408), (2, 56.316664, 43.983279), (3, 56.257559, 44.009619),
               (4, 56.352712, 44.057927), (5, 56.288791, 43.892313), (6, 56.309760, 43.768631),
               (7, 56.200315, 43.890134), (8, 56.243411, 44.085328), (9, 56.299817, 44.066605),
               (10, 56.339637, 43.924463)
    )
    INSERT INTO cars(garage_no, license_plate, brand, model, year, vehicle_class, driver_id,
                     kilometrage, avg_kilometrage, normative_to1, normative_to2, normative_kr,
                     fact_to1, fact_to2, fact_kr, km_before_to1, km_before_to2, km_before_kr,
                     latitude, longitude)
    SELECT 'Д-' || lpad(n::text, 2, '0'), 'Д' || lpad(n::text, 3, '0') || 'ДЕ00',
           'Учебный', CASE WHEN n <= 5 THEN 'Автобус' ELSE 'Микроавтобус' END, 2024,
           CASE WHEN n <= 5 THEN 'M3' ELSE 'M2' END, drivers.id,
           1000 + n * 100, 100 + n, 5000, 20000, 400000, 4000, 16000, 320000,
           CASE n WHEN 1 THEN 200.050 WHEN 2 THEN 100 ELSE 2500 END, 12000, 250000,
           fleet.latitude, fleet.longitude
    FROM fleet JOIN drivers ON drivers.driving_license = 'DEMO-LIC-' || lpad(n::text, 2, '0')
    ORDER BY n;

    INSERT INTO history(car_id, h_date, kilometrage)
    SELECT cars.id, current_date - days, avg_kilometrage + CASE days WHEN 1 THEN 10 ELSE -10 END
    FROM cars CROSS JOIN generate_series(1, 2) AS days;
\endif

COMMIT;
