--Table financial_report_data
--------------------------------------------------------------------
create table financial_report_data
(
    id               serial
        constraint financial_report_data_pkey
            primary key,
    num_working_days integer not null,
    to1_cost         integer not null,
    to2_cost         integer not null,
    kr_cost          integer not null
);

alter table financial_report_data
    owner to postgres;
--------------------------------------------------------------------

--Table drivers
--------------------------------------------------------------------
create table drivers
(
    id              serial
        constraint drivers_pkey
            primary key,
    last_name       varchar not null,
    first_name      varchar not null,
    middle_name     varchar not null,
    driving_license varchar not null
        constraint drivers_driving_license_key
            unique,
    license_valid_to date not null default '2030-01-01'
);

alter table drivers
    owner to postgres;
--------------------------------------------------------------------

create table if not exists correcting_data (
    id serial constraint correcting_data_pkey primary key,
    city_type varchar not null,
    climate_type varchar not null,
    relief_type varchar not null,
    road_type varchar not null
);
alter table correcting_data
    owner to postgres;

INSERT INTO correcting_data VALUES (1, 'SMALL', 'TEMPERATE', 'R1', 'D1');

--Table cars
--------------------------------------------------------------------
create table cars
(
    id               serial
        constraint cars_pkey
            primary key,
    brand            varchar        not null,
    model            varchar        not null,
    year             numeric(4)     not null,
    kilometrage      numeric(11, 3) not null,
    license_plate    varchar        not null
        constraint cars_license_plate_key
            unique,
    normative_to1    numeric(5)     not null,
    normative_to2    numeric(5)     not null,
    normative_kr    numeric(8)     not null,
    fact_to1    numeric(8, 3)     not null,
    fact_to2    numeric(8, 3)     not null,
    fact_kr    numeric(11, 3)     not null,
    km_before_to1 numeric(8, 3)     not null,
    km_before_to2 numeric(8, 3)     not null,
    km_before_kr       numeric(11, 3)     not null,
    latitude         numeric(9, 6)  not null,
    longitude        numeric(9, 6)  not null,
    avg_kilometrage numeric(8, 3),
    garage_no varchar(10)
        constraint cars_garage_no_key
            unique,
    vehicle_class varchar(2) not null default 'M3'
        constraint cars_vehicle_class_check
            check (vehicle_class in ('M2', 'M3')),
    status varchar(10) not null default 'READY'
        constraint cars_status_check
            check (status in ('READY', 'ON_LINE', 'BLOCKED')),
    driver_id        integer
        constraint cars_driver_id_key
            unique
        constraint cars_driver_id_fkey
            references drivers
            on delete restrict
);

alter table cars
    owner to postgres;
--------------------------------------------------------------------



--Table history
--------------------------------------------------------------------
create table history
(
    id          serial
        constraint history_pkey
            primary key,
    car_id      integer       not null
        constraint history_car_id_fkey
            references cars
            on delete cascade,
    h_date      date          not null,
    kilometrage numeric(7, 3) not null
);

alter table history
    owner to postgres;
--------------------------------------------------------------------




--Table log
--------------------------------------------------------------------
create table log
(
    id          serial
        constraint log_pkey
            primary key,
    car_id      integer                             not null
        constraint log_car_id_fkey
            references cars
            on delete cascade,
    latitude    numeric(9, 6)                       not null,
    longitude   numeric(9, 6)                       not null,
    log_time    timestamp default CURRENT_TIMESTAMP not null,
    kilometrage numeric(7, 3)
);

alter table log
    owner to postgres;
--------------------------------------------------------------------



--Table users
--------------------------------------------------------------------
create table users
(
    id       serial
        constraint users_pkey
            primary key,
    login    varchar not null
        constraint users_login_key
            unique,
    password varchar not null
);

alter table users
    owner to postgres;
--------------------------------------------------------------------




--Table roles
--------------------------------------------------------------------
create table roles
(
    id   serial
        constraint roles_pkey
            primary key,
    name varchar not null
        constraint roles_name_key
            unique
);

alter table roles
    owner to postgres;
--------------------------------------------------------------------




--Table user_roles
--------------------------------------------------------------------
create table user_roles
(
    user_id integer not null
        constraint user_roles_user_id_fkey
            references users,
    role_id integer not null
        constraint user_roles_role_id_fkey
            references roles,
    constraint user_roles_user_id_role_id_key
        unique (user_id, role_id)
);

alter table user_roles
    owner to postgres;
--------------------------------------------------------------------




--Function clear_log
--------------------------------------------------------------------
create function clear_log() returns void
    language plpgsql
as
$$
BEGIN

    INSERT INTO history (car_id, h_date, kilometrage)
    SELECT car_id, CAST(log_time AS date), SUM(kilometrage) FROM log GROUP BY(car_id, CAST(log_time AS date));

    DELETE FROM log;

    INSERT INTO log (car_id, latitude, longitude, kilometrage)
    SELECT id, latitude, longitude, 0.0 FROM cars;
    RETURN;
END;
$$;

alter function clear_log() owner to postgres;
--------------------------------------------------------------------




--Function get_distance
--------------------------------------------------------------------
create function get_distance(lat1 numeric, long1 numeric, lat2 numeric, long2 numeric) returns numeric
    language plpgsql
as
$$
DECLARE
    lt1 numeric;
    lg1 numeric;
    lt2 numeric;
    lg2 numeric;
BEGIN
    lt1 = radians(lat1);
    lt2 = radians(lat2);
    lg1 = radians(long1);
    lg2 = radians(long2);
    RETURN round(CAST((2 * 6371 * asin(sqrt(power(sin((lt2-lt1)/2),2) + cos(lt1) * cos(lt2) * power((lg2-lg1)/2,2))))AS numeric),3);
END;
$$;

alter function get_distance(numeric, numeric, numeric, numeric) owner to postgres;
--------------------------------------------------------------------




--Trigger insert_car
--------------------------------------------------------------------
create function insert_car() returns trigger
    language plpgsql
as
$$
BEGIN

    INSERT INTO log (car_id, latitude, longitude, kilometrage)
    VALUES (NEW.id, NEW.latitude, NEW.longitude, 0);
    RETURN NEW;

END;
$$;

alter function insert_car() owner to postgres;
--------------------------------------------------------------------



--Trigger update_position
--------------------------------------------------------------------
create function update_position() returns trigger
    language plpgsql
as
$$
DECLARE
    distance numeric;

BEGIN

    IF OLD.latitude = NEW.latitude AND OLD.longitude = NEW.longitude THEN
        RETURN NEW;
    END IF;

    distance := get_distance(OLD.latitude, OLD.longitude, NEW.latitude, NEW.longitude);

    INSERT INTO log (car_id, latitude, longitude, kilometrage)
    VALUES (NEW.id, NEW.latitude, NEW.longitude, distance);

    UPDATE cars SET
                    kilometrage = OLD.kilometrage + distance,
                    km_before_to1 = OLD.km_before_to1 - distance,
                    km_before_to2 = OLD.km_before_to2 - distance,
                    km_before_kr = OLD.km_before_kr - distance
    WHERE id = OLD.id;

    RETURN NEW;
END;
$$;

alter function update_position() owner to postgres;
--------------------------------------------------------------------

CREATE TRIGGER insert_new_car AFTER INSERT ON public.cars FOR EACH ROW EXECUTE FUNCTION public.insert_car();
CREATE TRIGGER update_car_position AFTER UPDATE OF latitude, longitude ON public.cars FOR EACH ROW EXECUTE FUNCTION public.update_position();


INSERT INTO roles(name) VALUES ('ROLE_ADMIN');
INSERT INTO roles(name) VALUES ('ROLE_DISPATCHER');
INSERT INTO roles(name) VALUES ('ROLE_DEVICE');

INSERT INTO users(login, password) VALUES ('Технический директор', '$2a$10$lvTz1UkNrp1fT8co9vrx3OLNcJ3wKlXf7kx7q.n0KILl9KgxjX0Wu');
INSERT INTO user_roles(user_id, role_id) VALUES (1,1);

INSERT INTO users(login, password) VALUES ('Устройство', '$2a$10$lvTz1UkNrp1fT8co9vrx3OLNcJ3wKlXf7kx7q.n0KILl9KgxjX0Wu');
INSERT INTO user_roles(user_id, role_id) VALUES (2,3);

INSERT INTO users(login, password) VALUES ('Диспетчер', '$2a$10$lvTz1UkNrp1fT8co9vrx3OLNcJ3wKlXf7kx7q.n0KILl9KgxjX0Wu');
INSERT INTO user_roles(user_id, role_id) VALUES (3,2);

INSERT INTO financial_report_data(num_working_days, to1_cost, to2_cost, kr_cost) VALUES (365, 10000, 20000, 150000);

INSERT INTO drivers(last_name, first_name, middle_name, driving_license) VALUES ('Потапов', 'Андрей', 'Фёдорович', '16 15 549854');
INSERT INTO drivers(last_name, first_name, middle_name, driving_license) VALUES ('Иванов', 'Генадий', 'Дмитриевич', '32 02 950856');
INSERT INTO drivers(last_name, first_name, middle_name, driving_license) VALUES ('Кириллов', 'Иван', 'Николаевич', '56 07 303057');
INSERT INTO drivers(last_name, first_name, middle_name, driving_license) VALUES ('Косаткин', 'Александр', 'Алексеевич', '68 48 455310');
INSERT INTO drivers(last_name, first_name, middle_name, driving_license) VALUES ('Воробьев', 'Глеб', 'Генадьевич', '25 06 032930');
INSERT INTO drivers(last_name, first_name, middle_name, driving_license) VALUES ('Бобров', 'Евгений', 'Михайлович', '30 09 775825');
INSERT INTO drivers(last_name, first_name, middle_name, driving_license) VALUES ('Буянов', 'Никита', 'Евгеньевич', '77 59 389747');
INSERT INTO drivers(last_name, first_name, middle_name, driving_license) VALUES ('Воробьев', 'Михаил', 'Константинович', '59 64 829173');
INSERT INTO drivers(last_name, first_name, middle_name, driving_license) VALUES ('Сидоров', 'Роман', 'Васильевич', '64 04 232815');
INSERT INTO drivers(last_name, first_name, middle_name, driving_license) VALUES ('Грязнов', 'Никита', 'Александрович', '18 60 422228');

INSERT INTO cars(brand, model, year, kilometrage, license_plate, normative_to1, normative_to2, normative_kr, fact_to1, fact_to2, fact_kr, km_before_to1, km_before_to2, km_before_kr, latitude, longitude, avg_kilometrage, driver_id) VALUES
    ('ПАЗ', '3205', 2014, 412300, 'Y516YE152', 3500, 14000, 320000, 2800, 11200, 256000, 1850, 9100, 163700, 56.21990417154902, 43.937407852453845, 210, 1);

INSERT INTO cars(brand, model, year, kilometrage, license_plate, normative_to1, normative_to2, normative_kr, fact_to1, fact_to2, fact_kr, km_before_to1, km_before_to2, km_before_kr, latitude, longitude, avg_kilometrage, driver_id) VALUES
    ('ПАЗ', 'Вектор Next', 2019, 236800, 'A007OE152', 3500, 14000, 320000, 2800, 11200, 256000, 640, 5900, 19200, 56.316663891500895, 43.98327933667687, 235, 2);

INSERT INTO cars(brand, model, year, kilometrage, license_plate, normative_to1, normative_to2, normative_kr, fact_to1, fact_to2, fact_kr, km_before_to1, km_before_to2, km_before_kr, latitude, longitude, avg_kilometrage, driver_id) VALUES
    ('ЛиАЗ', '5292', 2017, 318400, 'P666HP152', 3500, 14000, 380000, 2800, 11200, 304000, -120, 2300, -14400, 56.257559444121654, 44.00961905427317, 260, 3);

INSERT INTO cars(brand, model, year, kilometrage, license_plate, normative_to1, normative_to2, normative_kr, fact_to1, fact_to2, fact_kr, km_before_to1, km_before_to2, km_before_kr, latitude, longitude, avg_kilometrage, driver_id) VALUES
    ('ЛиАЗ', '6274 (электробус)', 2021, 142500, 'X228XC152', 5000, 20000, 400000, 4000, 16000, 320000, 3100, 11800, 177500, 56.352712, 44.057927, 190, 4);

INSERT INTO cars(brand, model, year, kilometrage, license_plate, normative_to1, normative_to2, normative_kr, fact_to1, fact_to2, fact_kr, km_before_to1, km_before_to2, km_before_kr, latitude, longitude, avg_kilometrage, driver_id) VALUES
    ('НефАЗ', '5299', 2016, 365200, 'M322AT152', 3500, 14000, 400000, 2800, 11200, 320000, 2700, 10200, 154800, 56.288791, 43.892313, 240, 5);

INSERT INTO cars(brand, model, year, kilometrage, license_plate, normative_to1, normative_to2, normative_kr, fact_to1, fact_to2, fact_kr, km_before_to1, km_before_to2, km_before_kr, latitude, longitude, avg_kilometrage, driver_id) VALUES
    ('ГАЗ', 'ГАЗель NEXT', 2021, 198600, 'B995MK152', 4000, 16000, 250000, 3200, 12800, 200000, 95, 7400, 1400, 56.309760, 43.768631, 280, 6);

INSERT INTO cars(brand, model, year, kilometrage, license_plate, normative_to1, normative_to2, normative_kr, fact_to1, fact_to2, fact_kr, km_before_to1, km_before_to2, km_before_kr, latitude, longitude, avg_kilometrage, driver_id) VALUES
    ('КАМАЗ', '6282 (электробус)', 2022, 96300, 'O762TY152', 5000, 20000, 400000, 4000, 16000, 320000, 2250, 13300, 223700, 56.200315, 43.890134, 180, 7);

INSERT INTO cars(brand, model, year, kilometrage, license_plate, normative_to1, normative_to2, normative_kr, fact_to1, fact_to2, fact_kr, km_before_to1, km_before_to2, km_before_kr, latitude, longitude, avg_kilometrage, driver_id) VALUES
    ('ПАЗ', 'Вектор Next', 2020, 188900, 'C342XC152', 3500, 14000, 320000, 2800, 11200, 256000, 1400, 3600, 67100, 56.243411, 44.085328, 225, 8);

INSERT INTO cars(brand, model, year, kilometrage, license_plate, normative_to1, normative_to2, normative_kr, fact_to1, fact_to2, fact_kr, km_before_to1, km_before_to2, km_before_kr, latitude, longitude, avg_kilometrage, driver_id) VALUES
    ('МАЗ', '203', 2013, 451700, 'P746BT152', 3500, 14000, 400000, 2800, 11200, 320000, 2980, 12400, -61700, 56.299817, 44.066605, 250, 9);

INSERT INTO cars(brand, model, year, kilometrage, license_plate, normative_to1, normative_to2, normative_kr, fact_to1, fact_to2, fact_kr, km_before_to1, km_before_to2, km_before_kr, latitude, longitude, avg_kilometrage, driver_id) VALUES
    ('ГАЗ', 'ГАЗель NEXT Citiline', 2022, 121400, 'T523KT152', 4000, 16000, 250000, 3200, 12800, 200000, 2300, 1500, 128600, 56.339637, 43.924463, 300, 10);

--------------------------------------------------------------------
-- Контроль выпуска на линию: предрейсовый контроль, медосмотры,
-- заявки на ремонт, путевые листы
--------------------------------------------------------------------
CREATE TABLE routes (
    id        serial PRIMARY KEY,
    number    varchar(10)  NOT NULL,
    name      varchar(150) NOT NULL
);

CREATE TABLE check_items (
    id          serial PRIMARY KEY,
    name        varchar(150) NOT NULL,
    is_critical boolean      NOT NULL DEFAULT TRUE
);

CREATE TABLE inspections (
    id           serial PRIMARY KEY,
    car_id       integer   NOT NULL REFERENCES cars ON DELETE CASCADE,
    inspector_id integer   NOT NULL REFERENCES users,
    kind         varchar(4) NOT NULL CHECK (kind IN ('PRE', 'POST')),
    inspected_at timestamp NOT NULL DEFAULT now(),
    passed       boolean
);

CREATE TABLE inspection_results (
    id            serial PRIMARY KEY,
    inspection_id integer NOT NULL REFERENCES inspections ON DELETE CASCADE,
    check_item_id integer NOT NULL REFERENCES check_items,
    ok            boolean NOT NULL,
    comment       text,
    UNIQUE (inspection_id, check_item_id)
);

CREATE TABLE medical_checks (
    id         serial PRIMARY KEY,
    driver_id  integer   NOT NULL REFERENCES drivers ON DELETE CASCADE,
    checked_at timestamp NOT NULL DEFAULT now(),
    admitted   boolean   NOT NULL,
    medic_id   integer   REFERENCES users
);

CREATE TABLE work_orders (
    id          serial PRIMARY KEY,
    car_id      integer     NOT NULL REFERENCES cars ON DELETE CASCADE,
    source      varchar(10) NOT NULL
                CHECK (source IN ('INSPECTION', 'DRIVER', 'PLAN')),
    description text        NOT NULL,
    status      varchar(12) NOT NULL DEFAULT 'OPEN'
                CHECK (status IN ('OPEN', 'IN_PROGRESS', 'CLOSED')),
    created_at  timestamp   NOT NULL DEFAULT now(),
    closed_at   timestamp
);

CREATE TABLE waybills (
    id               serial PRIMARY KEY,
    number           varchar(20) UNIQUE NOT NULL,
    car_id           integer   NOT NULL REFERENCES cars,
    driver_id        integer   NOT NULL REFERENCES drivers,
    route_id         integer   NOT NULL REFERENCES routes,
    inspection_id    integer   REFERENCES inspections,
    medical_check_id integer   REFERENCES medical_checks,
    issued_at        timestamp NOT NULL DEFAULT now(),
    kilometrage_out  numeric(11, 3),
    kilometrage_in   numeric(11, 3),
    closed_at        timestamp
);

CREATE FUNCTION check_release(p_car integer, p_driver integer)
    RETURNS TABLE (reason text)
    LANGUAGE plpgsql
AS
$$
BEGIN
    IF (SELECT status FROM cars WHERE id = p_car) <> 'READY' THEN
        reason := 'ТС заблокировано или уже находится на линии';
        RETURN NEXT;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM inspections
                   WHERE car_id = p_car AND kind = 'PRE' AND passed
                     AND inspected_at::date = current_date) THEN
        reason := 'Не пройден предрейсовый контроль технического состояния';
        RETURN NEXT;
    END IF;

    IF EXISTS (SELECT 1 FROM cars
               WHERE id = p_car
                 AND (km_before_to1 < 0 OR km_before_to2 < 0
                      OR km_before_kr < 0)) THEN
        reason := 'Просрочено техническое обслуживание или ремонт';
        RETURN NEXT;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM medical_checks
                   WHERE driver_id = p_driver AND admitted
                     AND checked_at::date = current_date) THEN
        reason := 'Водитель не допущен по результатам медосмотра';
        RETURN NEXT;
    END IF;

    IF (SELECT license_valid_to FROM drivers WHERE id = p_driver)
           < current_date THEN
        reason := 'Истек срок действия водительского удостоверения';
        RETURN NEXT;
    END IF;
END;
$$;

CREATE FUNCTION finalize_inspection(p_inspection integer)
    RETURNS boolean
    LANGUAGE plpgsql
AS
$$
DECLARE
    v_car     integer;
    v_defects text;
BEGIN
    SELECT string_agg(ci.name || coalesce(': ' || r.comment, ''), '; ')
      INTO v_defects
      FROM inspection_results r
      JOIN check_items ci ON ci.id = r.check_item_id
     WHERE r.inspection_id = p_inspection
       AND NOT r.ok AND ci.is_critical;

    UPDATE inspections SET passed = (v_defects IS NULL)
     WHERE id = p_inspection
    RETURNING car_id INTO v_car;

    IF v_defects IS NOT NULL THEN
        UPDATE cars SET status = 'BLOCKED' WHERE id = v_car;
        INSERT INTO work_orders (car_id, source, description)
        VALUES (v_car, 'INSPECTION', v_defects);
    END IF;

    RETURN v_defects IS NULL;
END;
$$;

CREATE FUNCTION waybill_before_insert() RETURNS trigger
    LANGUAGE plpgsql
AS
$$
DECLARE
    v_reasons text;
BEGIN
    SELECT string_agg(reason, '; ') INTO v_reasons
      FROM check_release(NEW.car_id, NEW.driver_id);

    IF v_reasons IS NOT NULL THEN
        RAISE EXCEPTION 'Выпуск на линию запрещен: %', v_reasons;
    END IF;

    SELECT kilometrage INTO NEW.kilometrage_out
      FROM cars WHERE id = NEW.car_id;
    UPDATE cars SET status = 'ON_LINE' WHERE id = NEW.car_id;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_waybill_release
    BEFORE INSERT ON waybills
    FOR EACH ROW EXECUTE FUNCTION waybill_before_insert();

CREATE FUNCTION waybill_before_close() RETURNS trigger
    LANGUAGE plpgsql
AS
$$
BEGIN
    SELECT kilometrage INTO NEW.kilometrage_in
      FROM cars WHERE id = NEW.car_id;
    UPDATE cars SET status = 'READY'
     WHERE id = NEW.car_id AND status = 'ON_LINE';
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_waybill_close
    BEFORE UPDATE OF closed_at ON waybills
    FOR EACH ROW
    WHEN (OLD.closed_at IS NULL AND NEW.closed_at IS NOT NULL)
    EXECUTE FUNCTION waybill_before_close();

CREATE FUNCTION work_order_after_close() RETURNS trigger
    LANGUAGE plpgsql
AS
$$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM work_orders
                   WHERE car_id = NEW.car_id AND status <> 'CLOSED') THEN
        UPDATE cars SET status = 'READY'
         WHERE id = NEW.car_id AND status = 'BLOCKED';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_work_order_closed
    AFTER UPDATE OF status ON work_orders
    FOR EACH ROW WHEN (NEW.status = 'CLOSED')
    EXECUTE FUNCTION work_order_after_close();

INSERT INTO roles(name) VALUES ('ROLE_INSPECTOR'), ('ROLE_MEDIC'),
                               ('ROLE_MECHANIC');

-- Пользователи: контролер, медицинский работник, мастер
INSERT INTO users(login, password) VALUES ('Контролер', '$2a$10$ro7QWN5Sa37tKPZHZlIdTOogeDxCr9K7QkzYuOEMX27FAWSSrB1A2'),
                                          ('Медик', '$2a$10$ro7QWN5Sa37tKPZHZlIdTOogeDxCr9K7QkzYuOEMX27FAWSSrB1A2'),
                                          ('Мастер', '$2a$10$ro7QWN5Sa37tKPZHZlIdTOogeDxCr9K7QkzYuOEMX27FAWSSrB1A2');
INSERT INTO user_roles(user_id, role_id)
SELECT u.id, r.id FROM users u JOIN roles r
  ON (u.login, r.name) IN (('Контролер', 'ROLE_INSPECTOR'),
                           ('Медик', 'ROLE_MEDIC'),
                           ('Мастер', 'ROLE_MECHANIC'));

-- Маршруты
INSERT INTO routes(number, name) VALUES
    ('Т-45', 'пл. Минина — Верхние Печёры'),
    ('Т-97', 'Московский вокзал — Сортировочный'),
    ('А-2',  'Мещерское озеро — пл. Горького'),
    ('А-40', 'Автозавод — Нижегородская ярмарка'),
    ('Э-12', 'Мещерское озеро — Щербинки (электробус)');

-- Гаражные номера и категории ТС
UPDATE cars SET garage_no = lpad(id::text, 3, '0'),
                vehicle_class = CASE WHEN brand = 'ГАЗ' THEN 'M2' ELSE 'M3' END;

-- У одного водителя истек срок водительского удостоверения (для демонстрации)
UPDATE drivers SET license_valid_to = '2026-11-30' WHERE id = 9;

INSERT INTO check_items(name, is_critical) VALUES
    ('Тормозная система', TRUE),
    ('Рулевое управление', TRUE),
    ('Колеса и шины', TRUE),
    ('Внешние световые приборы', TRUE),
    ('Стеклоочистители и стеклоомыватели', TRUE),
    ('Механизмы управления дверьми', TRUE),
    ('Тахограф и аппаратура ГЛОНАСС', TRUE),
    ('Аптечка, огнетушитель, противооткатные упоры', TRUE),
    ('Чистота салона', FALSE);
