-- =================================================================
-- Учет транспортных средств, пробега и технического обслуживания
-- =================================================================

-- Исходные данные для финансового прогноза
CREATE TABLE financial_report_data (
    id               SERIAL PRIMARY KEY,
    num_working_days INTEGER NOT NULL
                     CHECK (num_working_days BETWEEN 1 AND 366),
    to1_cost         INTEGER NOT NULL CHECK (to1_cost >= 0),
    to2_cost         INTEGER NOT NULL CHECK (to2_cost >= 0),
    kr_cost          INTEGER NOT NULL CHECK (kr_cost >= 0)
);

-- Условия эксплуатации для корректирования нормативов
CREATE TABLE correcting_data (
    id           SERIAL PRIMARY KEY,
    city_type    VARCHAR NOT NULL,
    climate_type VARCHAR NOT NULL,
    relief_type  VARCHAR NOT NULL,
    road_type    VARCHAR NOT NULL
);

CREATE TABLE drivers (
    id               SERIAL PRIMARY KEY,
    last_name        VARCHAR NOT NULL,
    first_name       VARCHAR NOT NULL,
    middle_name      VARCHAR NOT NULL,
    driving_license  VARCHAR NOT NULL UNIQUE,
    license_valid_to DATE    NOT NULL DEFAULT DATE '2030-01-01'
);

CREATE TABLE cars (
    id              SERIAL PRIMARY KEY,
    garage_no       VARCHAR(10) UNIQUE,
    license_plate   VARCHAR     NOT NULL UNIQUE,
    brand           VARCHAR     NOT NULL,
    model           VARCHAR     NOT NULL,
    year            NUMERIC(4)  NOT NULL,
    vehicle_class   VARCHAR(2)  NOT NULL DEFAULT 'M3'
                    CHECK (vehicle_class IN ('M2', 'M3')),
    status          VARCHAR(10) NOT NULL DEFAULT 'READY'
                    CHECK (status IN ('READY', 'ON_LINE', 'BLOCKED')),
    driver_id       INTEGER UNIQUE REFERENCES drivers ON DELETE RESTRICT,
    -- пробег: общий, среднесуточный, нормативы и остатки до воздействий
    kilometrage     NUMERIC(11, 3) NOT NULL DEFAULT 0
                    CHECK (kilometrage >= 0),
    avg_kilometrage NUMERIC(8, 3),
    normative_to1   NUMERIC(5)     NOT NULL,
    normative_to2   NUMERIC(5)     NOT NULL,
    normative_kr    NUMERIC(8)     NOT NULL,
    fact_to1        NUMERIC(8, 3)  NOT NULL,
    fact_to2        NUMERIC(8, 3)  NOT NULL,
    fact_kr         NUMERIC(11, 3) NOT NULL,
    km_before_to1   NUMERIC(8, 3)  NOT NULL,
    km_before_to2   NUMERIC(8, 3)  NOT NULL,
    km_before_kr    NUMERIC(11, 3) NOT NULL,
    -- последнее известное местоположение
    latitude        NUMERIC(9, 6)  NOT NULL
                    CHECK (latitude BETWEEN -90 AND 90),
    longitude       NUMERIC(9, 6)  NOT NULL
                    CHECK (longitude BETWEEN -180 AND 180)
);

-- Журнал координат за текущие сутки
CREATE TABLE log (
    id          SERIAL PRIMARY KEY,
    car_id      INTEGER       NOT NULL REFERENCES cars ON DELETE CASCADE,
    latitude    NUMERIC(9, 6) NOT NULL,
    longitude   NUMERIC(9, 6) NOT NULL,
    log_time    TIMESTAMP     NOT NULL DEFAULT now(),
    kilometrage NUMERIC(7, 3)
);
CREATE INDEX log_car_id_idx ON log (car_id);

-- Суточный пробег: одна строка на транспортное средство и дату
CREATE TABLE history (
    id          SERIAL PRIMARY KEY,
    car_id      INTEGER       NOT NULL REFERENCES cars ON DELETE CASCADE,
    h_date      DATE          NOT NULL,
    kilometrage NUMERIC(7, 3) NOT NULL,
    UNIQUE (car_id, h_date)
);

CREATE TABLE users (
    id       SERIAL PRIMARY KEY,
    login    VARCHAR NOT NULL UNIQUE,
    password VARCHAR NOT NULL          -- bcrypt-хэш
);

CREATE TABLE roles (
    id   SERIAL PRIMARY KEY,
    name VARCHAR NOT NULL UNIQUE
);

CREATE TABLE user_roles (
    user_id INTEGER NOT NULL REFERENCES users ON DELETE CASCADE,
    role_id INTEGER NOT NULL REFERENCES roles,
    PRIMARY KEY (user_id, role_id)
);

-- -----------------------------------------------------------------
-- Расстояние между точками по формуле гаверсинусов, км
-- -----------------------------------------------------------------
CREATE FUNCTION get_distance(lat1 NUMERIC, long1 NUMERIC,
                             lat2 NUMERIC, long2 NUMERIC)
RETURNS NUMERIC
LANGUAGE sql IMMUTABLE STRICT
AS $$
    SELECT round((2 * 6371 * asin(least(1.0, sqrt(
               sin(radians(lat2 - lat1) / 2) ^ 2
             + cos(radians(lat1)) * cos(radians(lat2))
               * sin(radians(long2 - long1) / 2) ^ 2))))::numeric, 3);
$$;

-- -----------------------------------------------------------------
-- Начальная точка журнала для нового транспортного средства
-- -----------------------------------------------------------------
CREATE FUNCTION log_initial_position() RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    INSERT INTO log (car_id, latitude, longitude, kilometrage)
    VALUES (NEW.id, NEW.latitude, NEW.longitude, 0);
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_car_inserted
    AFTER INSERT ON cars
    FOR EACH ROW EXECUTE FUNCTION log_initial_position();

-- -----------------------------------------------------------------
-- Пересчет пробега при поступлении новых координат.
-- Триггер BEFORE изменяет саму обновляемую строку, поэтому
-- повторный UPDATE таблицы cars не нужен.
-- -----------------------------------------------------------------
CREATE FUNCTION update_position() RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    step NUMERIC := get_distance(OLD.latitude, OLD.longitude,
                                 NEW.latitude, NEW.longitude);
BEGIN
    INSERT INTO log (car_id, latitude, longitude, kilometrage)
    VALUES (NEW.id, NEW.latitude, NEW.longitude, step);

    NEW.kilometrage   := OLD.kilometrage   + step;
    NEW.km_before_to1 := OLD.km_before_to1 - step;
    NEW.km_before_to2 := OLD.km_before_to2 - step;
    NEW.km_before_kr  := OLD.km_before_kr  - step;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_car_moved
    BEFORE UPDATE OF latitude, longitude ON cars
    FOR EACH ROW
    WHEN (OLD.latitude  IS DISTINCT FROM NEW.latitude
       OR OLD.longitude IS DISTINCT FROM NEW.longitude)
    EXECUTE FUNCTION update_position();

-- -----------------------------------------------------------------
-- Ежесуточный перенос пробега из журнала в историю.
-- DELETE ... RETURNING переносит строки одной операцией, поэтому
-- координаты, пришедшие во время переноса, не теряются.
-- -----------------------------------------------------------------
CREATE FUNCTION clear_log() RETURNS void
LANGUAGE plpgsql
AS $$
BEGIN
    WITH moved AS (
        DELETE FROM log
        RETURNING car_id, log_time::date AS day,
                  coalesce(kilometrage, 0) AS km
    )
    INSERT INTO history AS h (car_id, h_date, kilometrage)
    SELECT car_id, day, sum(km)
    FROM moved
    GROUP BY car_id, day
    ON CONFLICT (car_id, h_date)
        DO UPDATE SET kilometrage = h.kilometrage + EXCLUDED.kilometrage;

    -- точка отсчета для пробега следующих суток
    INSERT INTO log (car_id, latitude, longitude, kilometrage)
    SELECT id, latitude, longitude, 0 FROM cars;
END;
$$;

-- -----------------------------------------------------------------
-- Начальные данные
-- -----------------------------------------------------------------
INSERT INTO correcting_data
    (city_type, climate_type, relief_type, road_type)
VALUES ('SMALL', 'TEMPERATE', 'R1', 'D1');

INSERT INTO financial_report_data
    (num_working_days, to1_cost, to2_cost, kr_cost)
VALUES (365, 10000, 20000, 150000);

INSERT INTO roles (name)
VALUES ('ROLE_ADMIN'), ('ROLE_DISPATCHER'), ('ROLE_DEVICE');

-- Учетные записи по умолчанию; пароли меняются при вводе в эксплуатацию
INSERT INTO users (login, password)
SELECT login, '$2a$10$lvTz1UkNrp1fT8co9vrx3OLNcJ3wKlXf7kx7q.n0KILl9KgxjX0Wu'
FROM unnest(ARRAY['Технический директор', 'Устройство', 'Диспетчер'])
     WITH ORDINALITY AS t(login, n)
ORDER BY n;

INSERT INTO user_roles (user_id, role_id)
SELECT u.id, r.id
FROM (VALUES ('Технический директор', 'ROLE_ADMIN'),
             ('Устройство',           'ROLE_DEVICE'),
             ('Диспетчер',            'ROLE_DISPATCHER')) AS m(login, role)
JOIN users u ON u.login = m.login
JOIN roles r ON r.name  = m.role;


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
    maint_type  varchar(3)
                CHECK (maint_type IN ('TO1', 'TO2', 'KR')),
    created_at  timestamp   NOT NULL DEFAULT now(),
    closed_at   timestamp,
    -- итог закрытия: DONE - работы выполнены,
    -- CANCELLED - плановая заявка отменена как неактуальная
    closed_reason varchar(9)
                CHECK (closed_reason IN ('DONE', 'CANCELLED')),
    -- вид воздействия указывается только у плановых заявок
    CHECK ((source = 'PLAN') = (maint_type IS NOT NULL)),
    CHECK ((status = 'CLOSED') = (closed_reason IS NOT NULL)),
    CHECK (closed_reason <> 'CANCELLED' OR source = 'PLAN')
);

CREATE INDEX work_orders_open_idx
    ON work_orders (car_id) WHERE status <> 'CLOSED';
-- не более одной открытой плановой заявки каждого вида на ТС
CREATE UNIQUE INDEX work_orders_open_plan_idx
    ON work_orders (car_id, maint_type)
    WHERE source = 'PLAN' AND status <> 'CLOSED';

CREATE TABLE waybills (
    id               serial PRIMARY KEY,
    number           varchar(20) UNIQUE NOT NULL,
    car_id           integer   NOT NULL REFERENCES cars,
    driver_id        integer   NOT NULL REFERENCES drivers,
    route_id         integer   NOT NULL REFERENCES routes,
    inspection_id    integer   NOT NULL REFERENCES inspections,
    medical_check_id integer   NOT NULL REFERENCES medical_checks,
    issued_at        timestamp NOT NULL DEFAULT now(),
    kilometrage_out  numeric(11, 3),
    kilometrage_in   numeric(11, 3),
    closed_at        timestamp
);

-- не более одного открытого путевого листа на ТС и на водителя
CREATE UNIQUE INDEX waybills_open_car_idx
    ON waybills (car_id) WHERE closed_at IS NULL;
CREATE UNIQUE INDEX waybills_open_driver_idx
    ON waybills (driver_id) WHERE closed_at IS NULL;

-- Последний завершенный предрейсовый контроль ТС за текущие сутки
CREATE FUNCTION last_pre_inspection(p_car integer)
    RETURNS inspections
    LANGUAGE sql STABLE
AS
$$
    SELECT * FROM inspections
     WHERE car_id = p_car AND kind = 'PRE' AND passed IS NOT NULL
       AND inspected_at::date = current_date
     ORDER BY inspected_at DESC, id DESC
     LIMIT 1;
$$;

-- Последнее заключение медосмотра водителя за текущие сутки
CREATE FUNCTION last_medical_check(p_driver integer)
    RETURNS medical_checks
    LANGUAGE sql STABLE
AS
$$
    SELECT * FROM medical_checks
     WHERE driver_id = p_driver AND checked_at::date = current_date
     ORDER BY checked_at DESC, id DESC
     LIMIT 1;
$$;

CREATE FUNCTION check_release(p_car integer, p_driver integer)
    RETURNS TABLE (reason text)
    LANGUAGE plpgsql
AS
$$
DECLARE
    v_insp inspections;
BEGIN
    IF (SELECT status FROM cars WHERE id = p_car) <> 'READY' THEN
        reason := 'ТС заблокировано или уже находится на линии';
        RETURN NEXT;
    END IF;

    -- плановые заявки на ТО выпуск не запрещают: срок ТО
    -- контролируется проверкой остатков пробега ниже
    IF EXISTS (SELECT 1 FROM work_orders
               WHERE car_id = p_car AND status <> 'CLOSED'
                 AND source <> 'PLAN') THEN
        reason := 'По ТС есть незакрытые заявки на ремонт';
        RETURN NEXT;
    END IF;

    -- учитывается только последний результат контроля за сутки
    v_insp := last_pre_inspection(p_car);
    IF NOT coalesce(v_insp.passed, false) THEN
        reason := 'Не пройден предрейсовый контроль '
                  || 'технического состояния';
        RETURN NEXT;
    -- после ремонта или возвращения с линии нужен новый контроль
    ELSIF v_insp.inspected_at < (SELECT max(closed_at) FROM work_orders
                                 WHERE car_id = p_car
                                   AND closed_reason = 'DONE')
       OR v_insp.inspected_at < (SELECT max(closed_at) FROM waybills
                                 WHERE car_id = p_car) THEN
        reason := 'Нужен повторный контроль после ремонта '
                  || 'или возвращения с линии';
        RETURN NEXT;
    END IF;

    IF EXISTS (SELECT 1 FROM cars
               WHERE id = p_car
                 AND (km_before_to1 <= 0 OR km_before_to2 <= 0
                      OR km_before_kr <= 0)) THEN
        reason := 'Просрочено техническое обслуживание или ремонт';
        RETURN NEXT;
    END IF;

    -- учитывается только последнее заключение медосмотра за сутки
    IF NOT coalesce((last_medical_check(p_driver)).admitted, false) THEN
        reason := 'Водитель не допущен по результатам медосмотра';
        RETURN NEXT;
    END IF;

    IF EXISTS (SELECT 1 FROM waybills
               WHERE driver_id = p_driver AND closed_at IS NULL) THEN
        reason := 'Водитель уже находится на линии';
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
    v_missing text;
    v_defects text;
BEGIN
    SELECT car_id INTO v_car
      FROM inspections
     WHERE id = p_inspection AND passed IS NULL
       FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Проверка % не найдена или уже завершена',
                        p_inspection;
    END IF;

    -- все критичные пункты чек-листа должны быть заполнены
    SELECT string_agg(ci.name, '; ') INTO v_missing
      FROM check_items ci
     WHERE ci.is_critical
       AND NOT EXISTS (SELECT 1 FROM inspection_results r
                       WHERE r.inspection_id = p_inspection
                         AND r.check_item_id = ci.id);
    IF v_missing IS NOT NULL THEN
        RAISE EXCEPTION 'Не заполнены пункты чек-листа: %', v_missing;
    END IF;

    SELECT string_agg(ci.name || coalesce(': ' || r.comment, ''), '; ')
      INTO v_defects
      FROM inspection_results r
      JOIN check_items ci ON ci.id = r.check_item_id
     WHERE r.inspection_id = p_inspection
       AND NOT r.ok AND ci.is_critical;

    UPDATE inspections SET passed = (v_defects IS NULL)
     WHERE id = p_inspection;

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
    v_reasons    text;
    v_inspection integer;
    v_medical    integer;
BEGIN
    -- блокировка строк ТС и водителя: параллельный запрос на выпуск
    -- дождется завершения этой транзакции и увидит новый статус
    PERFORM 1 FROM cars    WHERE id = NEW.car_id    FOR UPDATE;
    PERFORM 1 FROM drivers WHERE id = NEW.driver_id FOR UPDATE;

    SELECT string_agg(reason, '; ') INTO v_reasons
      FROM check_release(NEW.car_id, NEW.driver_id);

    IF v_reasons IS NOT NULL THEN
        RAISE EXCEPTION 'Выпуск на линию запрещен: %', v_reasons;
    END IF;

    -- путевой лист ссылается на осмотры, по которым разрешен выпуск
    v_inspection := (last_pre_inspection(NEW.car_id)).id;
    v_medical    := (last_medical_check(NEW.driver_id)).id;
    IF (NEW.inspection_id IS NOT NULL
        AND NEW.inspection_id <> v_inspection)
       OR (NEW.medical_check_id IS NOT NULL
           AND NEW.medical_check_id <> v_medical) THEN
        RAISE EXCEPTION
            'Путевой лист ссылается не на действующие результаты контроля';
    END IF;
    NEW.inspection_id    := v_inspection;
    NEW.medical_check_id := v_medical;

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
    -- выполнено плановое воздействие: остаток пробега до него
    -- снова равен скорректированному интервалу;
    -- отмена неактуальной заявки остаток не меняет
    IF NEW.source = 'PLAN' AND NEW.closed_reason = 'DONE' THEN
        UPDATE cars SET
            km_before_to1 = CASE WHEN NEW.maint_type = 'TO1'
                                 THEN fact_to1 ELSE km_before_to1 END,
            km_before_to2 = CASE WHEN NEW.maint_type = 'TO2'
                                 THEN fact_to2 ELSE km_before_to2 END,
            km_before_kr  = CASE WHEN NEW.maint_type = 'KR'
                                 THEN fact_kr  ELSE km_before_kr  END
         WHERE id = NEW.car_id;
    END IF;

    -- плановые заявки транспортное средство не блокируют
    IF NOT EXISTS (SELECT 1 FROM work_orders
                   WHERE car_id = NEW.car_id AND status <> 'CLOSED'
                     AND source <> 'PLAN') THEN
        UPDATE cars SET status = 'READY'
         WHERE id = NEW.car_id AND status = 'BLOCKED';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_work_order_closed
    AFTER UPDATE OF status ON work_orders
    FOR EACH ROW
    WHEN (NEW.status = 'CLOSED' AND OLD.status <> 'CLOSED')
    EXECUTE FUNCTION work_order_after_close();

-- Закрытая заявка не открывается повторно: иначе ее повторное
-- закрытие снова восстановило бы остаток пробега до ТО
CREATE FUNCTION work_order_before_update() RETURNS trigger
    LANGUAGE plpgsql
AS
$$
BEGIN
    IF OLD.status = 'CLOSED' AND NEW.status <> 'CLOSED' THEN
        RAISE EXCEPTION 'Закрытую заявку нельзя открыть повторно';
    END IF;
    -- закрытие мастером означает выполнение работ
    IF NEW.status = 'CLOSED' AND OLD.status <> 'CLOSED' THEN
        NEW.closed_reason := coalesce(NEW.closed_reason, 'DONE');
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_work_order_reopen
    BEFORE UPDATE OF status ON work_orders
    FOR EACH ROW EXECUTE FUNCTION work_order_before_update();

-- Планирование ТО: при остатке пробега меньше 5% интервала
-- мастер получает плановую заявку, после восстановления остатка
-- открытая плановая заявка закрывается автоматически
CREATE FUNCTION plan_maintenance_item(p_car integer, p_type text,
                                      p_left numeric, p_interval numeric)
    RETURNS void
    LANGUAGE plpgsql
AS
$$
DECLARE
    v_name text := CASE p_type WHEN 'TO1' THEN 'ТО-1'
                               WHEN 'TO2' THEN 'ТО-2'
                               ELSE 'капитальный ремонт' END;
BEGIN
    IF p_left < p_interval * 0.05 THEN
        INSERT INTO work_orders (car_id, source, maint_type, description)
        SELECT p_car, 'PLAN', p_type,
               'Плановое воздействие: ' || v_name || CASE
                   WHEN p_left > 0
                   THEN ', остаток пробега ' || round(p_left) || ' км'
                   ELSE ', срок наступил (перепробег '
                        || round(-p_left) || ' км)' END
         WHERE NOT EXISTS (SELECT 1 FROM work_orders
                           WHERE car_id = p_car AND maint_type = p_type
                             AND source = 'PLAN' AND status <> 'CLOSED');
    ELSE
        -- остаток восстановлен до интервала - воздействие отмечено
        -- диспетчером, заявка выполнена; остаток вырос иначе
        -- (увеличен норматив) - заявка отменяется без отметки о ТО
        UPDATE work_orders SET status = 'CLOSED', closed_at = now(),
               closed_reason = CASE WHEN p_left >= p_interval
                                    THEN 'DONE' ELSE 'CANCELLED' END
         WHERE car_id = p_car AND maint_type = p_type
           AND source = 'PLAN' AND status <> 'CLOSED';
    END IF;
END;
$$;

CREATE FUNCTION plan_maintenance() RETURNS trigger
    LANGUAGE plpgsql
AS
$$
BEGIN
    PERFORM plan_maintenance_item(NEW.id, 'TO1',
                                  NEW.km_before_to1, NEW.fact_to1);
    PERFORM plan_maintenance_item(NEW.id, 'TO2',
                                  NEW.km_before_to2, NEW.fact_to2);
    PERFORM plan_maintenance_item(NEW.id, 'KR',
                                  NEW.km_before_kr, NEW.fact_kr);
    RETURN NULL;
END;
$$;

CREATE TRIGGER trg_car_plan_inserted
    AFTER INSERT ON cars
    FOR EACH ROW EXECUTE FUNCTION plan_maintenance();

-- срабатывает и при движении: остатки меняет триггер trg_car_moved
CREATE TRIGGER trg_car_plan_maintenance
    AFTER UPDATE ON cars
    FOR EACH ROW
    WHEN (OLD.km_before_to1 IS DISTINCT FROM NEW.km_before_to1
       OR OLD.km_before_to2 IS DISTINCT FROM NEW.km_before_to2
       OR OLD.km_before_kr  IS DISTINCT FROM NEW.km_before_kr
       OR OLD.fact_to1 IS DISTINCT FROM NEW.fact_to1
       OR OLD.fact_to2 IS DISTINCT FROM NEW.fact_to2
       OR OLD.fact_kr  IS DISTINCT FROM NEW.fact_kr)
    EXECUTE FUNCTION plan_maintenance();

INSERT INTO roles(name) VALUES ('ROLE_INSPECTOR'), ('ROLE_MEDIC'),
                               ('ROLE_MECHANIC');

-- Пользователи: контролер, медицинский работник, мастер
INSERT INTO users (login, password)
SELECT login, '$2a$10$ro7QWN5Sa37tKPZHZlIdTOogeDxCr9K7QkzYuOEMX27FAWSSrB1A2'
FROM unnest(ARRAY['Контролер', 'Медик', 'Мастер'])
     WITH ORDINALITY AS t(login, n)
ORDER BY n;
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
