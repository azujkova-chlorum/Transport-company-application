-- Run with psql after Flyway on a new transport_defense database.
\set ON_ERROR_STOP on
\getenv defense_password DEFENSE_PASSWORD
\if :{?defense_password}
  SELECT length(:'defense_password') >= 12
     AND octet_length(:'defense_password') <= 72 AS password_ok \gset
\else
  \set password_ok false
\endif
\if :password_ok
\else
  DO $$ BEGIN RAISE EXCEPTION 'Set DEFENSE_PASSWORD (12+ characters, at most 72 bytes)'; END $$;
\endif

BEGIN;
DO $$
BEGIN
    IF current_database() !~ '^transport_defense(_[a-z0-9]+)*$' THEN
        RAISE EXCEPTION 'Use a dedicated transport_defense database';
    END IF;
    IF to_regprocedure('public.plan_maintenance_item(integer,text,numeric,numeric)') IS NULL
       OR to_regclass('public.waybill_daily_numbers') IS NULL THEN
        RAISE EXCEPTION 'Apply Flyway migrations V1 and V2 before seeding';
    END IF;
    IF EXISTS (SELECT FROM cars) OR EXISTS (SELECT FROM drivers)
       OR (SELECT is_called FROM cars_id_seq) OR (SELECT is_called FROM drivers_id_seq) THEN
        RAISE EXCEPTION 'The demonstration requires a newly migrated database';
    END IF;
END $$;

CREATE EXTENSION IF NOT EXISTS pgcrypto;
CREATE TEMP TABLE defense_roles (login text PRIMARY KEY, role_name text NOT NULL UNIQUE) ON COMMIT DROP;
INSERT INTO defense_roles VALUES
    ('Технический директор', 'ROLE_ADMIN'), ('Диспетчер', 'ROLE_DISPATCHER'),
    ('Контролер', 'ROLE_INSPECTOR'), ('Медик', 'ROLE_MEDIC'),
    ('Мастер', 'ROLE_MECHANIC'), ('Устройство', 'ROLE_DEVICE');

DO $$
BEGIN
    IF (SELECT count(*) FROM users) <> 6
       OR (SELECT count(*) FROM user_roles) <> 6
       OR (SELECT count(*) FROM defense_roles d JOIN users u USING (login)
           JOIN user_roles ur ON ur.user_id = u.id
           JOIN roles r ON r.id = ur.role_id AND r.name = d.role_name) <> 6 THEN
        RAISE EXCEPTION 'Expected exactly the six original Flyway accounts and roles';
    END IF;
END $$;

UPDATE users u SET password = crypt(:'defense_password', gen_salt('bf', 10))
FROM defense_roles d WHERE u.login = d.login;

-- Category III and temperate climate give a factor of 0.8 for all three intervals.
UPDATE correcting_data SET city_type = 'LARGE', climate_type = 'TEMPERATE',
    relief_type = 'R2', road_type = 'D1' WHERE id = 1;
-- Calendar-day mileage includes idle days, so the annual baseline is 365 days.
UPDATE financial_report_data SET num_working_days = 365,
    to1_cost = 19500, to2_cost = 58000, kr_cost = 690000 WHERE id = 1;

-- All people, plates and licence numbers are fictional demonstration fixtures.
INSERT INTO drivers(last_name, first_name, middle_name, driving_license, license_valid_to)
SELECT last_name, first_name, middle_name,
       '52 ' || lpad(series::text, 2, '0') || ' ' || (910620 + n)::text,
       current_date + valid_days
FROM (VALUES
    (1, 18, 'Лапшин', 'Артём', 'Вадимович', 640),
    (2, 19, 'Нечаева', 'Ирина', 'Андреевна', 880),
    (3, 17, 'Шилов', 'Роман', 'Ильич', 365),
    (4, 21, 'Медведев', 'Сергей', 'Павлович', 1500),
    (5, 20, 'Корнеева', 'Елена', 'Алексеевна', 95),
    (6, 22, 'Беляев', 'Дмитрий', 'Михайлович', 720),
    (7, 16, 'Суворов', 'Илья', 'Олегович', 800),
    (8, 23, 'Журавлёв', 'Максим', 'Антонович', 830),
    (9, 15, 'Тихонов', 'Никита', 'Романович', -19),
    (10, 24, 'Миронова', 'Дарья', 'Викторовна', 730),
    (11, 20, 'Осипов', 'Алексей', 'Геннадьевич', 28),
    (12, 22, 'Быкова', 'Марина', 'Игоревна', 1040)
) AS people(n, series, last_name, first_name, middle_name, valid_days)
ORDER BY n;

CREATE TEMP TABLE defense_fleet (
    n integer PRIMARY KEY, garage_no text, plate text, brand text, model text,
    year integer, vehicle_class text, odometer numeric, weekday_km integer,
    to1 integer, to2 integer, kr integer, left_to1 numeric, left_to2 numeric, left_kr numeric,
    latitude numeric, longitude numeric
) ON COMMIT DROP;

INSERT INTO defense_fleet VALUES
    (1, '101', 'М184НЕ152', 'ПАЗ', '3205', 2014, 'M3', 412380, 238, 3500, 14000, 320000, 1845, 9005, 163695, 56.326946, 44.005897),
    (2, '115', 'К238ВС52', 'ПАЗ', 'Вектор Next', 2021, 'M3', 245780, 275, 5000, 20000, 400000, 128, 9400, 74220, 56.321597, 43.946704),
    (3, '203', 'Т307АК152', 'ЛиАЗ', '5292', 2018, 'M3', 538045, 302, 5000, 20000, 500000, 0, 7800, 261955, 56.315391, 44.056512),
    (4, '227', 'У426МТ52', 'ЛиАЗ', '6274 (электробус)', 2024, 'M3', 119650, 207, 6500, 26000, 480000, 3400, 17000, 264350, 56.344451, 43.944330),
    (5, '304', 'Е534ОР152', 'НЕФАЗ', '5299', 2015, 'M3', 388300, 260, 5000, 20000, 500000, 2370, 12800, 11700, 56.351082, 43.864303),
    (6, '318', 'О621КА52', 'ГАЗ', 'ГАЗель NEXT', 2020, 'M2', 274590, 204, 6000, 24000, 360000, 156, 8200, 13410, 56.284339, 44.016833),
    (7, '417', 'Н714РХ152', 'КАМАЗ', '6282 (электробус)', 2023, 'M3', 161830, 222, 6500, 26000, 480000, 2810, 14200, 222170, 56.243409, 43.865806),
    (8, '426', 'Х803АЕ52', 'ПАЗ', 'Вектор Next', 2022, 'M3', 202070, 252, 5000, 20000, 400000, 90, 10200, 117930, 56.293112, 44.076951),
    (9, '508', 'С916ХЕ152', 'МАЗ', '203', 2014, 'M3', 604100, 298, 5500, 22000, 440000, 3030, 15180, -284, 56.289472, 43.915119),
    (10, '519', 'А581ТО52', 'ГАЗ', 'ГАЗель NEXT Citiline', 2019, 'M2', 319400, 193, 6000, 24000, 360000, 2600, 400, 168600, 56.268881, 43.991841);

-- Keep all daily events within the elapsed part of the current DB day.
-- A fresh load tomorrow gets the same scenario without stale pre-trip checks.
CREATE TEMP TABLE defense_clock ON COMMIT DROP AS
SELECT date_trunc('day', localtimestamp) AS day_start,
       localtimestamp - date_trunc('day', localtimestamp) AS elapsed;

INSERT INTO cars(garage_no, license_plate, brand, model, year, vehicle_class, driver_id,
                 kilometrage, normative_to1, normative_to2, normative_kr,
                 fact_to1, fact_to2, fact_kr, km_before_to1, km_before_to2, km_before_kr,
                 latitude, longitude)
SELECT f.garage_no, f.plate, f.brand, f.model, f.year, f.vehicle_class, d.id,
       f.odometer, f.to1, f.to2, f.kr, f.to1 * 0.8,
       f.to2 * CASE WHEN f.n = 10 THEN 0.6 ELSE 0.8 END, f.kr * 0.8,
       f.left_to1, f.left_to2, f.left_kr, f.latitude, f.longitude
FROM defense_fleet f JOIN drivers d ON right(d.driving_license, 6)::integer = 910620 + f.n
ORDER BY f.n;

INSERT INTO history(car_id, h_date, kilometrage)
SELECT c.id, current_date - s.days_ago,
       CASE
           WHEN extract(isodow FROM current_date - s.days_ago) = 7 AND (f.n + s.days_ago) % 3 = 0 THEN 0
           WHEN (f.n * 11 + s.days_ago * 7) % 41 = 0 THEN 0
           WHEN f.n = 6 AND s.days_ago IN (1, 2) THEN 0
           ELSE round(f.weekday_km * (CASE
                    WHEN extract(isodow FROM current_date - s.days_ago) IN (6, 7) THEN 0.79
                    ELSE 1 END)
                    + ((s.days_ago * 31 + f.n * 19) % 99 - 49)
                    + ((s.days_ago * 17 + f.n) % 100) / 100.0, 3)
       END
FROM cars c JOIN defense_fleet f USING (garage_no)
CROSS JOIN generate_series(1, 120) AS s(days_ago);

UPDATE log l SET log_time = t.day_start + t.elapsed * 0.06 FROM defense_clock t;
UPDATE work_orders w SET created_at = t.day_start + t.elapsed * 0.10 FROM defense_clock t;
UPDATE work_orders w SET status = 'IN_PROGRESS'
FROM cars c WHERE c.id = w.car_id AND (c.garage_no, w.maint_type) = ('304', 'KR');

-- Completed ТО-1 goes through the closing trigger and restores only its interval.
UPDATE work_orders w SET status = 'CLOSED', closed_reason = 'DONE',
    closed_at = t.day_start + t.elapsed * 0.21
FROM cars c CROSS JOIN defense_clock t
WHERE c.id = w.car_id AND (c.garage_no, w.maint_type) = ('426', 'TO1');

-- Widen the previous provisional ТО-2 interval while preserving the travelled 14,000 km.
-- The existing planning trigger must cancel the old plan itself.
UPDATE cars SET fact_to2 = normative_to2 * 0.8,
    km_before_to2 = normative_to2 * 0.8 - (fact_to2 - km_before_to2)
WHERE garage_no = '519';

INSERT INTO medical_checks(driver_id, checked_at, admitted, medic_id)
SELECT d.id, t.day_start + t.elapsed * 0.23,
       (right(d.driving_license, 6)::integer - 910620) NOT IN (3, 11), u.id
FROM drivers d CROSS JOIN defense_clock t JOIN users u ON u.login = 'Медик'
WHERE right(d.driving_license, 6)::integer - 910620 NOT IN (6, 12);

-- Four trip inspections, ready vehicles, and one deliberately failed checklist.
INSERT INTO inspections(car_id, inspector_id, kind, inspected_at)
SELECT c.id, u.id, 'PRE', t.day_start + t.elapsed * 0.27
FROM cars c CROSS JOIN defense_clock t JOIN users u ON u.login = 'Контролер'
WHERE c.garage_no IN ('101', '115', '203', '227', '304', '318', '417', '426', '519');

INSERT INTO inspection_results(inspection_id, check_item_id, ok, comment)
SELECT i.id, ch.id,
       NOT (c.garage_no = '318' AND ch.name = 'Тормозная система'),
       CASE WHEN c.garage_no = '318' AND ch.name = 'Тормозная система'
            THEN 'Нестабильное давление в тормозном контуре' END
FROM inspections i JOIN cars c ON c.id = i.car_id CROSS JOIN check_items ch;

DO $$
DECLARE inspection_id integer;
BEGIN
    FOR inspection_id IN SELECT id FROM inspections ORDER BY id LOOP
        PERFORM finalize_inspection(inspection_id);
    END LOOP;
END $$;

UPDATE work_orders w SET status = 'IN_PROGRESS', created_at = t.day_start + t.elapsed * 0.27
FROM cars c CROSS JOIN defense_clock t
WHERE c.id = w.car_id AND c.garage_no = '318' AND w.source = 'INSPECTION';

INSERT INTO work_orders(car_id, source, description, created_at)
SELECT c.id, 'DRIVER', 'Неустойчивое закрытие задней сервисной двери', t.day_start + t.elapsed * 0.31
FROM cars c CROSS JOIN defense_clock t WHERE c.garage_no = '203';

INSERT INTO work_orders(car_id, source, description, status, created_at, closed_at, closed_reason)
SELECT c.id, 'DRIVER', 'Замена датчика положения передней двери', 'CLOSED',
       t.day_start + t.elapsed * 0.12, t.day_start + t.elapsed * 0.20, 'DONE'
FROM cars c CROSS JOIN defense_clock t WHERE c.garage_no = '227';

-- Geographically aligned links to the route reference already installed by V1.
-- Issue and close through the normal triggers with all release checks enabled.
-- OSM road polylines from OSRM, simplified for a deterministic offline fixture.
CREATE TEMP TABLE defense_trips (garage_no text PRIMARY KEY, route_no text, returned boolean,
    track jsonb NOT NULL) ON COMMIT DROP;
INSERT INTO defense_trips VALUES
    ('101', 'Т-45', false, '[
        [56.326946,44.005897], [56.326383,44.004592], [56.325897,44.005176], [56.32584,44.006376], [56.326596,44.008143],
        [56.325606,44.012207], [56.326821,44.014221], [56.321459,44.040282], [56.319919,44.054713], [56.317639,44.065166],
        [56.316637,44.067868], [56.315506,44.069777], [56.312911,44.072016], [56.307908,44.078445], [56.306089,44.079859],
        [56.299372,44.08015], [56.293582,44.075109], [56.293112,44.076951], [56.293039,44.077667], [56.294089,44.078448],
        [56.294614,44.076108], [56.298737,44.079835], [56.299942,44.080293], [56.30544,44.080066], [56.307441,44.078974],
        [56.312667,44.072317], [56.315726,44.07094], [56.316552,44.069575], [56.319738,44.055555], [56.318672,44.055382],
        [56.319494,44.056421], [56.318753,44.059319], [56.315391,44.056512], [56.313872,44.055552], [56.315537,44.054786],
        [56.31848,44.055277], [56.319494,44.056421], [56.31976,44.05547], [56.321356,44.040886], [56.326821,44.014221],
        [56.325369,44.011613]
    ]'),
    ('115', 'Т-97', true, '[
        [56.321597,43.946704], [56.321165,43.945767], [56.319919,43.945348], [56.321176,43.945947], [56.322276,43.94864],
        [56.323331,43.949256], [56.32358,43.952462], [56.325177,43.950774], [56.324418,43.947725], [56.323355,43.946096],
        [56.321943,43.940391], [56.315125,43.905108], [56.312685,43.840522], [56.307263,43.841125], [56.307007,43.840589],
        [56.307263,43.841125], [56.312512,43.8405], [56.311428,43.81348], [56.304666,43.814213], [56.30311,43.809737],
        [56.301112,43.809894], [56.299385,43.803594], [56.29903,43.799873], [56.300178,43.79845], [56.299096,43.7993],
        [56.29919,43.802876], [56.301112,43.809894], [56.30311,43.809737], [56.304666,43.814213], [56.311357,43.813489],
        [56.314566,43.894115], [56.314528,43.897697], [56.314144,43.899211], [56.314618,43.900175], [56.315153,43.905755],
        [56.322817,43.945641], [56.323151,43.946559], [56.324257,43.947374], [56.325238,43.950401], [56.323462,43.952473],
        [56.322529,43.952508], [56.322301,43.950546]
    ]'),
    ('227', 'Э-12', false, '[
        [56.344451,43.94433], [56.339344,43.961725], [56.335798,43.956791], [56.324952,43.979132], [56.320958,43.979198],
        [56.315242,43.986715], [56.308476,43.983094], [56.306468,43.98499], [56.280317,43.980213], [56.261094,43.973403],
        [56.242293,43.962094], [56.243985,43.963762], [56.237577,44.007724], [56.23266,44.006686], [56.230934,44.012235],
        [56.232278,44.017959], [56.227203,44.024814], [56.22385,44.011784], [56.218729,43.999332], [56.214778,43.995131],
        [56.208533,43.998562], [56.2076,43.990435], [56.208367,43.982262], [56.214915,43.962405], [56.219197,43.936907],
        [56.230738,43.945954], [56.241719,43.963621], [56.266775,43.975173], [56.267862,43.984247], [56.26659,43.986869],
        [56.268881,43.991841], [56.269508,43.994482], [56.275901,43.989138], [56.290642,43.995531], [56.292195,43.982267],
        [56.30917,43.985694], [56.308558,43.983127], [56.315434,43.986847], [56.3211,43.97927], [56.325001,43.979254],
        [56.335934,43.957974], [56.339344,43.961725], [56.342692,43.951539]
    ]'),
    ('417', 'А-40', true, '[
        [56.243409,43.865806], [56.244631,43.867299], [56.244342,43.86993], [56.256933,43.902215], [56.267707,43.915347],
        [56.306383,43.943645], [56.323207,43.94908], [56.324217,43.958447], [56.330463,43.966921], [56.327908,43.963415],
        [56.324164,43.957942], [56.323372,43.949108], [56.321165,43.945767], [56.319126,43.944995], [56.313364,43.93593],
        [56.311571,43.937383], [56.307255,43.936168], [56.301008,43.939492], [56.286784,43.929066], [56.289472,43.915119],
        [56.28045,43.908335], [56.277902,43.901743], [56.267095,43.914171], [56.257104,43.902039], [56.246777,43.87547],
        [56.247373,43.873331], [56.248233,43.875207], [56.248982,43.87407]
    ]');

INSERT INTO waybills(car_id, driver_id, route_id, issued_at)
SELECT c.id, c.driver_id, r.id, t.day_start + t.elapsed * 0.36
FROM defense_trips d JOIN cars c USING (garage_no)
JOIN routes r ON r.number = d.route_no CROSS JOIN defense_clock t
ORDER BY c.garage_no;

-- Apply each waypoint through the existing coordinate trigger. The first point
-- is the starting position already installed by the insert trigger.
DO $$
DECLARE
    point record;
BEGIN
    FOR point IN
        SELECT d.garage_no, waypoint.coords
        FROM defense_trips d
        CROSS JOIN LATERAL jsonb_array_elements(d.track)
          WITH ORDINALITY AS waypoint(coords, sequence_no)
        WHERE waypoint.sequence_no > 1
        ORDER BY d.garage_no, waypoint.sequence_no
    LOOP
        UPDATE cars SET latitude = (point.coords ->> 0)::numeric,
                        longitude = (point.coords ->> 1)::numeric
        WHERE garage_no = point.garage_no;
    END LOOP;
END $$;

WITH movement AS (
    SELECT l.id, d.returned, row_number() OVER trip AS step,
           count(*) OVER (PARTITION BY l.car_id) AS steps
    FROM cars c JOIN defense_trips d USING (garage_no)
    JOIN log l ON l.car_id = c.id
    WHERE l.kilometrage > 0
    WINDOW trip AS (PARTITION BY l.car_id ORDER BY l.id)
)
UPDATE log l
SET log_time = t.day_start + t.elapsed * (
    0.40 + CASE WHEN m.returned THEN 0.28 ELSE 0.47 END * m.step / m.steps
)
FROM movement m CROSS JOIN defense_clock t WHERE l.id = m.id;

UPDATE waybills w SET closed_at = t.day_start + t.elapsed * 0.70
FROM cars c JOIN defense_trips d USING (garage_no) CROSS JOIN defense_clock t
WHERE w.car_id = c.id AND d.returned;

-- One returned vehicle has already received a post-trip and a fresh pre-trip check.
INSERT INTO inspections(car_id, inspector_id, kind, inspected_at)
SELECT c.id, u.id, stage.kind, t.day_start + t.elapsed * stage.slot
FROM cars c JOIN users u ON u.login = 'Контролер'
CROSS JOIN defense_clock t CROSS JOIN (VALUES ('POST', 0.73), ('PRE', 0.79)) AS stage(kind, slot)
WHERE c.garage_no = '115';

INSERT INTO inspection_results(inspection_id, check_item_id, ok)
SELECT i.id, ch.id, true FROM inspections i CROSS JOIN check_items ch
WHERE i.passed IS NULL;

DO $$
DECLARE inspection_id integer;
BEGIN
    FOR inspection_id IN SELECT id FROM inspections WHERE passed IS NULL ORDER BY inspected_at LOOP
        PERFORM finalize_inspection(inspection_id);
    END LOOP;
    IF (SELECT count(*) FROM waybills) <> 4
       OR (SELECT count(*) FROM waybills WHERE closed_at IS NOT NULL) <> 2
       OR (SELECT count(*) FROM work_orders WHERE source = 'PLAN' AND closed_reason IN ('DONE', 'CANCELLED')) <> 2 THEN
        RAISE EXCEPTION 'A fixture scenario did not reach its expected state';
    END IF;
END $$;

COMMIT;
