-- Verify a freshly seeded snapshot after running verify.mjs.
\set ON_ERROR_STOP on
BEGIN READ ONLY;
DO $$
BEGIN
    IF current_database() !~ '^transport_defense(_[a-z0-9]+)*$' THEN
        RAISE EXCEPTION 'Use a dedicated transport_defense database';
    END IF;
    IF (SELECT count(*) FROM users) <> 6 OR (SELECT count(*) FROM user_roles) <> 6
       OR (SELECT count(*) FROM cars) <> 10 OR (SELECT count(*) FROM drivers) <> 12
       OR (SELECT count(*) FROM history) <> 1200
       OR (SELECT count(*) FROM inspections) <> 11
       OR (SELECT count(*) FROM medical_checks) <> 10 THEN
        RAISE EXCEPTION 'Unexpected fixture counts';
    END IF;

    IF EXISTS (SELECT FROM cars WHERE license_plate !~ '^[АВЕКМНОРСТУХ][0-9]{3}[АВЕКМНОРСТУХ]{2}(52|152)$')
       OR EXISTS (SELECT FROM drivers WHERE driving_license !~ '^52 [0-9]{2} [0-9]{6}$')
       OR EXISTS (SELECT FROM cars WHERE fact_to1 <> normative_to1 * 0.8
                   OR fact_to2 <> normative_to2 * 0.8 OR fact_kr <> normative_kr * 0.8
                   OR km_before_to1 > fact_to1 OR km_before_to2 > fact_to2 OR km_before_kr > fact_kr) THEN
        RAISE EXCEPTION 'Inconsistent licence formats or maintenance balance';
    END IF;

    IF EXISTS (
        SELECT FROM cars c JOIN history h ON h.car_id = c.id
        GROUP BY c.id
        HAVING count(*) <> 120
            OR min(h_date) <> current_date - 120 OR max(h_date) <> current_date - 1
            OR sum(h.kilometrage) >= c.kilometrage
            OR c.avg_kilometrage IS NULL
            OR c.avg_kilometrage <> round(avg(h.kilometrage), 3)
    ) THEN
        RAISE EXCEPTION 'History or recalculated daily averages disagree';
    END IF;

    IF EXISTS (
        SELECT FROM waybills w
        JOIN cars c ON c.id = w.car_id
        JOIN inspections i ON i.id = w.inspection_id
        JOIN medical_checks m ON m.id = w.medical_check_id
        JOIN drivers d ON d.id = w.driver_id
        WHERE NOT i.passed OR i.kind <> 'PRE' OR i.car_id <> w.car_id
           OR NOT m.admitted OR m.driver_id <> w.driver_id
           OR i.inspected_at >= w.issued_at OR m.checked_at >= w.issued_at
           OR d.license_valid_to < w.issued_at::date OR w.driver_id <> c.driver_id
           OR w.issued_at::date <> current_date
           OR c.kilometrage <= w.kilometrage_out
           OR (w.closed_at IS NULL AND (c.status <> 'ON_LINE' OR w.kilometrage_in IS NOT NULL))
           OR (w.closed_at IS NOT NULL AND (w.closed_at <= w.issued_at
               OR w.kilometrage_in <= w.kilometrage_out OR w.kilometrage_in <> c.kilometrage))
    ) THEN
        RAISE EXCEPTION 'Invalid waybill, release evidence or odometer ordering';
    END IF;

    IF EXISTS (
        SELECT FROM waybills w JOIN cars c ON c.id = w.car_id
        LEFT JOIN LATERAL (
            SELECT count(*) AS points, sum(l.kilometrage) AS distance
            FROM log l WHERE l.car_id = c.id AND l.kilometrage > 0
              AND l.log_time > w.issued_at AND l.log_time < coalesce(w.closed_at, localtimestamp)
        ) gps ON true
        WHERE gps.points < 20 OR gps.distance < 12
           OR abs(c.kilometrage - w.kilometrage_out - gps.distance) > 0.002
    ) THEN
        RAISE EXCEPTION 'Road points, GPS chronology or odometer increase disagree';
    END IF;

    IF (SELECT count(*) FROM cars WHERE status = 'BLOCKED') <> 1
       OR (SELECT count(*) FROM cars WHERE status = 'ON_LINE') <> 2
       OR (SELECT count(*) FROM waybills WHERE closed_at IS NULL) <> 2
       OR (SELECT count(*) FROM waybills WHERE closed_at IS NOT NULL) <> 2
       OR (SELECT count(*) FROM cars c JOIN work_orders w ON w.car_id = c.id
           WHERE c.garage_no = '426' AND c.km_before_to1 = c.fact_to1
             AND w.maint_type = 'TO1' AND w.closed_reason = 'DONE') <> 1
       OR (SELECT count(*) FROM cars c JOIN work_orders w ON w.car_id = c.id
           WHERE c.garage_no = '519' AND c.fact_to2 - c.km_before_to2 = 14000
             AND w.maint_type = 'TO2' AND w.closed_reason = 'CANCELLED') <> 1 THEN
        RAISE EXCEPTION 'Vehicle, waybill or maintenance states disagree';
    END IF;

    IF EXISTS (SELECT FROM work_orders WHERE closed_at < created_at)
       OR EXISTS (SELECT FROM medical_checks m JOIN users u ON u.id = m.medic_id WHERE u.login <> 'Медик')
       OR EXISTS (SELECT FROM inspections i JOIN users u ON u.id = i.inspector_id
                  WHERE u.login <> 'Контролер' OR i.passed IS NULL) THEN
        RAISE EXCEPTION 'Check author or work-order chronology is invalid';
    END IF;
END $$;

SELECT garage_no, brand, model, status, kilometrage, avg_kilometrage,
       km_before_to1, km_before_to2, km_before_kr
FROM cars ORDER BY garage_no;

SELECT c.garage_no, w.number, r.number AS route, w.closed_at IS NOT NULL AS returned,
       c.kilometrage - w.kilometrage_out AS gps_distance_km
FROM waybills w JOIN cars c ON c.id = w.car_id JOIN routes r ON r.id = w.route_id
ORDER BY c.garage_no;

SELECT source, status, closed_reason, count(*) FROM work_orders
GROUP BY source, status, closed_reason ORDER BY source, status, closed_reason;
COMMIT;
