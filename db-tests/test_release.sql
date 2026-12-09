-- Сценарные тесты логики учета пробега и контроля выпуска на линию.
-- Запуск на пустой базе после миграций Flyway:
--   psql -d <база> -v ON_ERROR_STOP=1 -f test_release.sql
-- При ошибке скрипт останавливается на первой непройденной проверке.

\set QUIET on
\pset footer off

-- служебная функция: причины запрета выпуска одной строкой
CREATE FUNCTION pg_temp.reasons(p_car integer, p_driver integer)
RETURNS text LANGUAGE sql AS $$
    SELECT coalesce(string_agg(reason, '; '), '') FROM check_release(p_car, p_driver);
$$;

-- служебная функция: провести контроль ТС; p_bad — неисправный пункт или NULL
CREATE FUNCTION pg_temp.inspect(p_car integer, p_bad text)
RETURNS boolean LANGUAGE plpgsql AS $$
DECLARE v_id integer;
BEGIN
    INSERT INTO inspections (car_id, inspector_id, kind, inspected_at)
    VALUES (p_car, (SELECT id FROM users WHERE login = 'Контролер'), 'PRE', clock_timestamp())
    RETURNING id INTO v_id;
    INSERT INTO inspection_results (inspection_id, check_item_id, ok, comment)
    SELECT v_id, id, name IS DISTINCT FROM p_bad,
           CASE WHEN name = p_bad THEN 'неисправность' END
    FROM check_items;
    RETURN finalize_inspection(v_id);
END $$;

INSERT INTO drivers (last_name, first_name, middle_name, driving_license)
VALUES ('Тестовый', 'Первый', 'Сценарий', 'TEST-SQL-01'),
       ('Тестовый', 'Второй', 'Сценарий', 'TEST-SQL-02');
INSERT INTO cars (brand, model, year, kilometrage, license_plate,
                  normative_to1, normative_to2, normative_kr,
                  fact_to1, fact_to2, fact_kr,
                  km_before_to1, km_before_to2, km_before_kr,
                  latitude, longitude, garage_no, driver_id)
VALUES ('ПАЗ', '3204', 2020, 1000, 'А001АА52', 5000, 20000, 400000,
        4000, 16000, 320000, 0.5, 100, 1000, 56.3, 44.0, '101', 1),
       ('ЛиАЗ', '5292', 2021, 0, 'А002АА52', 5000, 20000, 400000,
        4000, 16000, 320000, 4000, 16000, 320000, 56.3, 44.0, '102', 2);

DO $$
DECLARE
    v_km  numeric;
    v_ok  boolean;
    v_wb  waybills;
    v_plan integer;
    v_closed_at timestamp;
BEGIN
    -- 1. Пробег по координатам
    UPDATE cars SET latitude = 56.3009 WHERE id = 1;
    UPDATE cars SET latitude = 56.3009 WHERE id = 1;          -- те же координаты
    SELECT kilometrage INTO v_km FROM cars WHERE id = 1;
    ASSERT v_km = 1000.100, 'пробег: ' || v_km;
    ASSERT (SELECT count(*) FROM log WHERE car_id = 1) = 2, 'журнал координат';
    ASSERT (SELECT km_before_to1 FROM cars WHERE id = 1) = 0.400, 'остаток до ТО-1';
    RAISE NOTICE 'OK 1: пробег и остатки до ТО пересчитываются по координатам';

    -- 2. Без медосмотра и контроля — две причины
    ASSERT pg_temp.reasons(1, 1) =
        'Не пройден предрейсовый контроль технического состояния; '
        'Водитель не допущен по результатам медосмотра', pg_temp.reasons(1, 1);
    RAISE NOTICE 'OK 2: без контроля и медосмотра выпуск запрещен';

    -- 3. Незаполненный чек-лист завершить нельзя
    INSERT INTO inspections (car_id, inspector_id, kind) VALUES (1, 1, 'PRE');
    BEGIN
        PERFORM finalize_inspection(currval('inspections_id_seq')::integer);
        RAISE EXCEPTION 'пустой чек-лист принят';
    EXCEPTION WHEN raise_exception THEN
        ASSERT SQLERRM LIKE 'Не заполнены пункты чек-листа:%', SQLERRM;
    END;
    DELETE FROM inspections WHERE id = currval('inspections_id_seq');
    RAISE NOTICE 'OK 3: незаполненный чек-лист отклоняется';

    -- 4. Неисправность тормозов: блокировка и заявка
    v_ok := pg_temp.inspect(1, 'Тормозная система');
    ASSERT NOT v_ok;
    ASSERT (SELECT status FROM cars WHERE id = 1) = 'BLOCKED';
    ASSERT (SELECT count(*) FROM work_orders
            WHERE car_id = 1 AND source = 'INSPECTION' AND status = 'OPEN') = 1;
    INSERT INTO medical_checks (driver_id, admitted) VALUES (1, true);
    BEGIN
        INSERT INTO waybills (number, car_id, driver_id, route_id)
        VALUES ('W-1', 1, 1, 1);
        RAISE EXCEPTION 'выпуск заблокированного ТС';
    EXCEPTION WHEN SQLSTATE 'PT409' THEN
        ASSERT SQLERRM LIKE 'Выпуск на линию запрещен:%ТС заблокировано%', SQLERRM;
    END;
    RAISE NOTICE 'OK 4: неисправность блокирует ТС и создает заявку';

    -- 5. Повторно завершить проверку нельзя
    BEGIN
        PERFORM finalize_inspection(currval('inspections_id_seq')::integer);
        RAISE EXCEPTION 'проверка завершена дважды';
    EXCEPTION WHEN raise_exception THEN
        ASSERT SQLERRM LIKE '%уже завершена%', SQLERRM;
    END;
    RAISE NOTICE 'OK 5: завершенную проверку нельзя завершить повторно';

    -- 6. Закрытие заявки снимает блокировку
    UPDATE work_orders SET status = 'CLOSED' WHERE car_id = 1 AND source = 'INSPECTION';
    ASSERT (SELECT status FROM cars WHERE id = 1) = 'READY';
    RAISE NOTICE 'OK 6: после ремонта блокировка снята';

    -- 7. Открытая заявка от водителя запрещает выпуск, даже если статус READY
    v_ok := pg_temp.inspect(1, NULL);
    ASSERT v_ok;
    INSERT INTO work_orders (car_id, source, description)
    VALUES (1, 'DRIVER', 'стучит подвеска');
    ASSERT pg_temp.reasons(1, 1) = 'По ТС есть незакрытые заявки на ремонт',
        pg_temp.reasons(1, 1);
    UPDATE work_orders SET status = 'CLOSED' WHERE car_id = 1 AND source = 'DRIVER';
    ASSERT pg_temp.reasons(1, 1) LIKE '%Нужен повторный контроль%';
    v_ok := pg_temp.inspect(1, NULL);
    ASSERT v_ok;
    RAISE NOTICE 'OK 7: незакрытая заявка на ремонт запрещает выпуск';

    -- 8. Учитывается последнее заключение медосмотра
    INSERT INTO medical_checks (driver_id, admitted, checked_at)
    VALUES (1, false, now() + interval '1 second');
    ASSERT pg_temp.reasons(1, 1) = 'Водитель не допущен по результатам медосмотра',
        pg_temp.reasons(1, 1);
    INSERT INTO medical_checks (driver_id, admitted, checked_at)
    VALUES (1, true, now() + interval '2 second');
    ASSERT pg_temp.reasons(1, 1) = '', pg_temp.reasons(1, 1);
    RAISE NOTICE 'OK 8: отказ на повторном медосмотре отменяет допуск';

    -- 9. Ссылка на чужой осмотр отклоняется
    BEGIN
        INSERT INTO waybills (number, car_id, driver_id, route_id, medical_check_id)
        VALUES ('W-2', 1, 1, 1, 1);
        RAISE EXCEPTION 'принят путевой лист с устаревшим медосмотром';
    EXCEPTION WHEN raise_exception THEN
        ASSERT SQLERRM LIKE 'Путевой лист ссылается не на действующие%', SQLERRM;
    END;
    RAISE NOTICE 'OK 9: путевой лист нельзя привязать к чужому осмотру';

    -- 10. Выпуск: ссылки на осмотры заполняются автоматически
    INSERT INTO waybills (number, car_id, driver_id, route_id)
    VALUES ('W-3', 1, 1, 1) RETURNING * INTO v_wb;
    ASSERT v_wb.inspection_id = (last_pre_inspection(1)).id;
    ASSERT v_wb.medical_check_id = (last_medical_check(1)).id;
    ASSERT v_wb.kilometrage_out = 1000.100;
    ASSERT (SELECT status FROM cars WHERE id = 1) = 'ON_LINE';
    RAISE NOTICE 'OK 10: путевой лист оформлен, ТС на линии';

    -- 11. Водитель на линии не может получить второй путевой лист
    v_ok := pg_temp.inspect(2, NULL);
    ASSERT pg_temp.reasons(2, 1) = 'Водитель уже находится на линии',
        pg_temp.reasons(2, 1);
    RAISE NOTICE 'OK 11: второй путевой лист водителю не выдается';

    -- 12. Возврат с линии
    UPDATE cars SET latitude = 56.3109 WHERE id = 1;
    UPDATE waybills SET closed_at = clock_timestamp() WHERE number = 'W-3';
    SELECT * INTO v_wb FROM waybills WHERE number = 'W-3';
    ASSERT v_wb.kilometrage_in > v_wb.kilometrage_out;
    ASSERT (SELECT status FROM cars WHERE id = 1) = 'READY';
    RAISE NOTICE 'OK 12: при возврате фиксируется пробег, ТС снова готово';

    -- 13. Просрочка ТО запрещает выпуск
    ASSERT (SELECT km_before_to1 FROM cars WHERE id = 1) < 0;
    ASSERT pg_temp.reasons(1, 1) LIKE '%Просрочено техническое обслуживание%',
        pg_temp.reasons(1, 1);
    RAISE NOTICE 'OK 13: при просрочке ТО выпуск запрещен';

    -- 14. Перенос журнала в историю
    PERFORM clear_log();
    PERFORM clear_log();
    ASSERT (SELECT count(*) FROM history WHERE car_id = 1) = 1;
    ASSERT (SELECT kilometrage FROM history WHERE car_id = 1)
         = (SELECT kilometrage - 1000 FROM cars WHERE id = 1);
    ASSERT (SELECT count(*) FROM log) = 2;
    RAISE NOTICE 'OK 14: суточный пробег перенесен в историю без дублей';

    ASSERT pg_temp.reasons(1, 1) LIKE '%Нужен повторный контроль%';
    v_ok := pg_temp.inspect(1, NULL);
    ASSERT v_ok;
    UPDATE cars SET km_before_to1 = 0 WHERE id = 1;
    ASSERT pg_temp.reasons(1, 1) = 'Просрочено техническое обслуживание или ремонт';
    RAISE NOTICE 'OK 15: возврат требует нового контроля, нулевой остаток запрещает выпуск';

    UPDATE cars SET fact_to1 = 2800, km_before_to1 = 140 WHERE id = 2;
    ASSERT NOT EXISTS (SELECT 1 FROM work_orders WHERE car_id = 2 AND source = 'PLAN' AND status <> 'CLOSED');
    UPDATE cars SET km_before_to1 = 139 WHERE id = 2;
    SELECT id INTO STRICT v_plan FROM work_orders WHERE car_id = 2 AND maint_type = 'TO1' AND status = 'OPEN';
    UPDATE cars SET km_before_to1 = 138 WHERE id = 2;
    ASSERT (SELECT count(*) FROM work_orders WHERE car_id = 2 AND maint_type = 'TO1' AND status = 'OPEN') = 1;
    RAISE NOTICE 'OK 16: заявка создается только при остатке ниже 5 процентов';

    BEGIN
        INSERT INTO work_orders (car_id, source, description, maint_type)
        VALUES (2, 'PLAN', 'дубль', 'TO1');
        RAISE EXCEPTION 'дублирующая заявка принята';
    EXCEPTION WHEN unique_violation THEN
        NULL;
    END;
    RAISE NOTICE 'OK 17: уникальный индекс блокирует дубль при прямой вставке';

    ASSERT set_work_order_status(v_plan, 'IN_PROGRESS');
    ASSERT set_work_order_status(v_plan, 'CLOSED');
    ASSERT (SELECT km_before_to1 FROM cars WHERE id = 2) = 2800;
    ASSERT (SELECT km_before_to2 FROM cars WHERE id = 2) = 16000;
    SELECT closed_at INTO v_closed_at FROM work_orders WHERE id = v_plan AND closed_reason = 'DONE';
    ASSERT v_closed_at IS NOT NULL;
    RAISE NOTICE 'OK 18: мастер закрывает заявку и восстанавливает только нужный остаток';

    UPDATE cars SET km_before_to1 = 2500 WHERE id = 2;
    ASSERT set_work_order_status(v_plan, 'CLOSED');
    ASSERT (SELECT km_before_to1 FROM cars WHERE id = 2) = 2500;
    ASSERT (SELECT closed_at FROM work_orders WHERE id = v_plan) = v_closed_at;
    BEGIN
        PERFORM set_work_order_status(v_plan, 'OPEN');
        RAISE EXCEPTION 'закрытая заявка открыта повторно';
    EXCEPTION WHEN check_violation THEN
        ASSERT SQLERRM LIKE 'Закрытую заявку нельзя%';
    END;
    RAISE NOTICE 'OK 19: повторное закрытие не восстанавливает остаток, повторное открытие запрещено';

    UPDATE cars SET km_before_to2 = 10, km_before_kr = 10 WHERE id = 2;
    ASSERT perform_maintenance(2, 'TO2');
    ASSERT (SELECT km_before_to2 FROM cars WHERE id = 2) = 16000;
    ASSERT (SELECT km_before_kr FROM cars WHERE id = 2) = 10;
    ASSERT EXISTS (SELECT 1 FROM work_orders WHERE car_id = 2 AND maint_type = 'TO2' AND closed_reason = 'DONE');
    RAISE NOTICE 'OK 20: отметка диспетчера закрывает заявку и сохраняет ограничение для ТО-2';

    INSERT INTO medical_checks (driver_id, admitted) VALUES (2, true);
    v_ok := pg_temp.inspect(2, NULL);
    ASSERT v_ok;
    INSERT INTO waybills (car_id, driver_id, route_id) VALUES (2, 2, 1) RETURNING * INTO v_wb;
    ASSERT v_wb.number = 'ПЛ-' || to_char(current_date, 'YYYYMMDD') || '-001';
    ASSERT EXISTS (SELECT 1 FROM work_orders WHERE car_id = 2 AND maint_type = 'KR' AND status = 'OPEN');
    UPDATE waybills SET closed_at = clock_timestamp() WHERE id = v_wb.id;
    RAISE NOTICE 'OK 21: открытая плановая заявка не препятствует оформлению путевого листа';

    UPDATE cars SET km_before_to1 = 100 WHERE id = 2;
    SELECT id INTO STRICT v_plan FROM work_orders WHERE car_id = 2 AND maint_type = 'TO1' AND status = 'OPEN';
    v_ok := pg_temp.inspect(2, NULL);
    ASSERT v_ok;
    UPDATE cars SET fact_to1 = 3150, km_before_to1 = 450 WHERE id = 2;
    ASSERT (SELECT closed_reason FROM work_orders WHERE id = v_plan) = 'CANCELLED';
    ASSERT (SELECT fact_to1 - km_before_to1 FROM cars WHERE id = 2) = 2700;
    ASSERT pg_temp.reasons(2, 2) = '', pg_temp.reasons(2, 2);
    RAISE NOTICE 'OK 22: корректирование сохраняет пройденный пробег и отменяет заявку без повторного контроля';

    RAISE NOTICE 'ВСЕ ПРОВЕРКИ ПРОЙДЕНЫ';
END $$;
