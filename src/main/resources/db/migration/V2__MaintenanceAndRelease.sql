-- Восстановление планового ТО и контроля выпуска без изменения V1.
ALTER TABLE work_orders ADD COLUMN maint_type varchar(3);
ALTER TABLE work_orders ADD COLUMN closed_reason varchar(9);

-- В V1 тип внешней плановой заявки не записывался. Не угадываем его.
DO $$
BEGIN
    IF EXISTS (SELECT 1 FROM work_orders WHERE source = 'PLAN') THEN
        RAISE EXCEPTION 'У существующих плановых заявок V1 отсутствует вид обслуживания';
    END IF;
END;
$$;

UPDATE work_orders SET closed_reason = 'DONE' WHERE status = 'CLOSED';

ALTER TABLE work_orders
    ADD CONSTRAINT work_orders_maint_type_check CHECK (maint_type IN ('TO1', 'TO2', 'KR')),
    ADD CONSTRAINT work_orders_closed_reason_check CHECK (closed_reason IN ('DONE', 'CANCELLED')),
    ADD CONSTRAINT work_orders_plan_type_check CHECK ((source = 'PLAN') = (maint_type IS NOT NULL)),
    ADD CONSTRAINT work_orders_closed_state_check CHECK ((status = 'CLOSED') = (closed_reason IS NOT NULL)),
    ADD CONSTRAINT work_orders_cancel_plan_check CHECK (closed_reason <> 'CANCELLED' OR source = 'PLAN');

CREATE INDEX work_orders_open_idx ON work_orders (car_id) WHERE status <> 'CLOSED';
CREATE UNIQUE INDEX work_orders_open_plan_idx ON work_orders (car_id, maint_type)
    WHERE source = 'PLAN' AND status <> 'CLOSED';

CREATE OR REPLACE FUNCTION work_order_after_close() RETURNS trigger
    LANGUAGE plpgsql
AS $$
BEGIN
    IF NEW.source = 'PLAN' AND NEW.closed_reason = 'DONE' THEN
        UPDATE cars SET
            km_before_to1 = CASE WHEN NEW.maint_type = 'TO1' THEN fact_to1 ELSE km_before_to1 END,
            km_before_to2 = CASE WHEN NEW.maint_type = 'TO2' THEN fact_to2 ELSE km_before_to2 END,
            km_before_kr = CASE WHEN NEW.maint_type = 'KR' THEN fact_kr ELSE km_before_kr END
        WHERE id = NEW.car_id;
    END IF;

    IF NEW.source <> 'PLAN' AND NOT EXISTS (
        SELECT 1 FROM work_orders WHERE car_id = NEW.car_id
          AND status <> 'CLOSED' AND source <> 'PLAN'
    ) THEN
        UPDATE cars SET status = 'READY' WHERE id = NEW.car_id AND status = 'BLOCKED';
    END IF;
    RETURN NEW;
END;
$$;

DROP TRIGGER trg_work_order_closed ON work_orders;
CREATE TRIGGER trg_work_order_closed
    AFTER UPDATE OF status ON work_orders
    FOR EACH ROW WHEN (NEW.status = 'CLOSED' AND OLD.status <> 'CLOSED')
    EXECUTE FUNCTION work_order_after_close();

CREATE FUNCTION work_order_before_update() RETURNS trigger
    LANGUAGE plpgsql
AS $$
BEGIN
    IF OLD.status = 'CLOSED' THEN
        IF NEW.status <> 'CLOSED' THEN
            RAISE EXCEPTION 'Закрытую заявку нельзя открыть повторно' USING ERRCODE = '23514';
        END IF;
        NEW.closed_at := OLD.closed_at;
        NEW.closed_reason := OLD.closed_reason;
    ELSIF NEW.status = 'CLOSED' THEN
        NEW.closed_reason := coalesce(NEW.closed_reason, 'DONE');
        NEW.closed_at := coalesce(NEW.closed_at, clock_timestamp());
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_work_order_reopen
    BEFORE UPDATE ON work_orders
    FOR EACH ROW EXECUTE FUNCTION work_order_before_update();

CREATE FUNCTION plan_maintenance_item(p_car integer, p_type text, p_left numeric, p_interval numeric)
    RETURNS void LANGUAGE plpgsql
AS $$
DECLARE
    v_name text := CASE p_type WHEN 'TO1' THEN 'ТО-1' WHEN 'TO2' THEN 'ТО-2' ELSE 'капитальный ремонт' END;
BEGIN
    IF p_left < p_interval * 0.05 THEN
        INSERT INTO work_orders (car_id, source, maint_type, description)
        SELECT p_car, 'PLAN', p_type, 'Плановое воздействие: ' || v_name ||
            CASE WHEN p_left > 0 THEN ', остаток пробега ' || round(p_left) || ' км'
                 ELSE ', срок наступил (перепробег ' || round(-p_left) || ' км)' END
        WHERE NOT EXISTS (SELECT 1 FROM work_orders
            WHERE car_id = p_car AND maint_type = p_type AND source = 'PLAN' AND status <> 'CLOSED')
        ON CONFLICT (car_id, maint_type) WHERE source = 'PLAN' AND status <> 'CLOSED' DO NOTHING;
    ELSE
        -- Выполнение явно фиксируется операцией ТО или мастером. Рост остатка
        -- при пересчете норматива отменяет заявку даже при полном остатке.
        UPDATE work_orders SET status = 'CLOSED', closed_reason = 'CANCELLED'
        WHERE car_id = p_car AND maint_type = p_type AND source = 'PLAN' AND status <> 'CLOSED';
    END IF;
END;
$$;

CREATE FUNCTION plan_maintenance() RETURNS trigger
    LANGUAGE plpgsql
AS $$
BEGIN
    PERFORM plan_maintenance_item(NEW.id, 'TO1', NEW.km_before_to1, NEW.fact_to1);
    PERFORM plan_maintenance_item(NEW.id, 'TO2', NEW.km_before_to2, NEW.fact_to2);
    PERFORM plan_maintenance_item(NEW.id, 'KR', NEW.km_before_kr, NEW.fact_kr);
    RETURN NULL;
END;
$$;

CREATE TRIGGER trg_car_plan_inserted
    AFTER INSERT ON cars FOR EACH ROW EXECUTE FUNCTION plan_maintenance();

CREATE TRIGGER trg_car_plan_maintenance
    AFTER UPDATE ON cars FOR EACH ROW
    WHEN (OLD.km_before_to1 IS DISTINCT FROM NEW.km_before_to1
       OR OLD.km_before_to2 IS DISTINCT FROM NEW.km_before_to2
       OR OLD.km_before_kr IS DISTINCT FROM NEW.km_before_kr
       OR OLD.fact_to1 IS DISTINCT FROM NEW.fact_to1
       OR OLD.fact_to2 IS DISTINCT FROM NEW.fact_to2
       OR OLD.fact_kr IS DISTINCT FROM NEW.fact_kr)
    EXECUTE FUNCTION plan_maintenance();

-- Восстановление активных планов для уже существующего парка.
DO $$
DECLARE vehicle cars;
BEGIN
    FOR vehicle IN SELECT * FROM cars LOOP
        PERFORM plan_maintenance_item(vehicle.id, 'TO1', vehicle.km_before_to1, vehicle.fact_to1);
        PERFORM plan_maintenance_item(vehicle.id, 'TO2', vehicle.km_before_to2, vehicle.fact_to2);
        PERFORM plan_maintenance_item(vehicle.id, 'KR', vehicle.km_before_kr, vehicle.fact_kr);
    END LOOP;
END;
$$;

-- Оба пути закрытия берут блокировку ТС до строки заявки.
CREATE FUNCTION set_work_order_status(p_id integer, p_status text) RETURNS boolean
    LANGUAGE plpgsql
AS $$
DECLARE v_car integer;
BEGIN
    IF p_status IS NULL OR p_status NOT IN ('OPEN', 'IN_PROGRESS', 'CLOSED') THEN
        RAISE EXCEPTION 'Неизвестный статус заявки' USING ERRCODE = '23514';
    END IF;
    SELECT car_id INTO v_car FROM work_orders WHERE id = p_id;
    IF NOT FOUND THEN
        RETURN false;
    END IF;
    PERFORM 1 FROM cars WHERE id = v_car FOR UPDATE;
    UPDATE work_orders SET status = p_status WHERE id = p_id;
    RETURN FOUND;
END;
$$;

CREATE FUNCTION perform_maintenance(p_car integer, p_type text) RETURNS boolean
    LANGUAGE plpgsql
AS $$
BEGIN
    IF p_type IS NULL OR p_type NOT IN ('TO1', 'TO2', 'KR') THEN
        RAISE EXCEPTION 'Неизвестный вид обслуживания' USING ERRCODE = '23514';
    END IF;
    PERFORM 1 FROM cars WHERE id = p_car FOR UPDATE;
    IF NOT FOUND THEN
        RETURN false;
    END IF;
    UPDATE work_orders SET status = 'CLOSED', closed_reason = 'DONE'
    WHERE car_id = p_car AND maint_type = p_type AND source = 'PLAN' AND status <> 'CLOSED';
    IF NOT FOUND THEN
        UPDATE cars SET
            km_before_to1 = CASE WHEN p_type = 'TO1' THEN fact_to1 ELSE km_before_to1 END,
            km_before_to2 = CASE WHEN p_type = 'TO2' THEN fact_to2 ELSE km_before_to2 END,
            km_before_kr = CASE WHEN p_type = 'KR' THEN fact_kr ELSE km_before_kr END
        WHERE id = p_car;
    END IF;
    RETURN true;
END;
$$;

CREATE OR REPLACE FUNCTION check_release(p_car integer, p_driver integer)
    RETURNS TABLE (reason text)
    LANGUAGE plpgsql
AS
$$
DECLARE
    v_insp inspections;
BEGIN
    IF (SELECT status FROM cars WHERE id = p_car) <> 'READY'
       OR EXISTS (SELECT 1 FROM waybills WHERE car_id = p_car AND closed_at IS NULL) THEN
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
    ELSIF v_insp.inspected_at <= (SELECT max(closed_at) FROM work_orders
                                 WHERE car_id = p_car
                                   AND closed_reason = 'DONE')
       OR v_insp.inspected_at <= (SELECT max(closed_at) FROM waybills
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

-- Отдельный счетчик на дату с учетом номеров, выданных до миграции.
CREATE TABLE waybill_daily_numbers (
    issue_day varchar(8) PRIMARY KEY,
    last_number integer NOT NULL CHECK (last_number > 0)
);

INSERT INTO waybill_daily_numbers (issue_day, last_number)
SELECT issue_day, max(issued_number)
FROM (
    SELECT substring(number from 4 for 8) AS issue_day,
           CASE WHEN number ~ '^ПЛ-[0-9]{8}-[0-9]+$' THEN substring(number from 13)::integer END AS issued_number
    FROM waybills
) issued
WHERE issued_number > 0
GROUP BY issue_day;

CREATE FUNCTION next_waybill_number(p_issued_at timestamp) RETURNS text
    LANGUAGE plpgsql
AS $$
DECLARE
    v_day text := to_char(p_issued_at, 'YYYYMMDD');
    v_number text;
BEGIN
    INSERT INTO waybill_daily_numbers AS counter (issue_day, last_number)
    VALUES (v_day, 1)
    ON CONFLICT (issue_day) DO UPDATE SET last_number = counter.last_number + 1
    RETURNING last_number::text INTO v_number;
    RETURN 'ПЛ-' || v_day || '-' || lpad(v_number, greatest(length(v_number), 3), '0');
END;
$$;

CREATE OR REPLACE FUNCTION waybill_before_insert() RETURNS trigger
    LANGUAGE plpgsql
AS
$$
DECLARE
    v_reasons    text[];
    v_inspection integer;
    v_medical    integer;
BEGIN
    -- блокировка строк ТС и водителя: параллельный запрос на выпуск
    -- дождется завершения этой транзакции и увидит новый статус
    PERFORM 1 FROM cars    WHERE id = NEW.car_id    FOR UPDATE;
    PERFORM 1 FROM drivers WHERE id = NEW.driver_id FOR UPDATE;

    SELECT array_agg(reason) INTO v_reasons
      FROM check_release(NEW.car_id, NEW.driver_id);

    IF v_reasons IS NOT NULL THEN
        RAISE EXCEPTION 'Выпуск на линию запрещен: %', array_to_string(v_reasons, '; ')
            USING ERRCODE = 'PT409', DETAIL = array_to_string(v_reasons, E'\n');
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
    IF NEW.number IS NULL THEN
        NEW.number := next_waybill_number(NEW.issued_at);
    END IF;
    NEW.inspection_id    := v_inspection;
    NEW.medical_check_id := v_medical;

    SELECT kilometrage INTO NEW.kilometrage_out
      FROM cars WHERE id = NEW.car_id;
    UPDATE cars SET status = 'ON_LINE' WHERE id = NEW.car_id;
    RETURN NEW;
END;
$$;

