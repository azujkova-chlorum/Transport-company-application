#!/usr/bin/env bash
# Run with psql connection options for a fresh database migrated by Flyway.
set -euo pipefail

psql_bin=${PSQL:-psql}
connection=("$@")
tmp_dir=$(mktemp -d)
trap 'rm -r "$tmp_dir"' EXIT

run_sql() {
    "$psql_bin" "${connection[@]}" -X -v ON_ERROR_STOP=1 "$@"
}

run_sql --quiet <<'SQL'
DO $$
BEGIN
    ASSERT NOT EXISTS (SELECT 1 FROM cars), 'Use an empty test database';
    ASSERT NOT EXISTS (SELECT 1 FROM drivers), 'Use an empty test database';
END $$;

INSERT INTO drivers (last_name, first_name, middle_name, driving_license)
SELECT 'Тестовый', 'Водитель', 'Конкуренция', 'TEST-CONCURRENT-' || n
FROM generate_series(1, 6) AS n;

INSERT INTO cars (brand, model, year, license_plate,
                  normative_to1, normative_to2, normative_kr, fact_to1, fact_to2, fact_kr,
                  km_before_to1, km_before_to2, km_before_kr, latitude, longitude)
SELECT 'Тест', 'Конкуренция', 2023, 'RACE-' || n, 5000, 20000, 400000, 4000, 16000, 320000,
       4000, 16000, 320000, 56.3, 44.0
FROM generate_series(1, 6) AS n;

INSERT INTO inspections (car_id, inspector_id, kind, passed)
SELECT cars.id, (SELECT id FROM users WHERE login = 'Контролер'), 'PRE', true FROM cars;

INSERT INTO medical_checks (driver_id, admitted) SELECT id, true FROM drivers;
SQL

race() {
    local name=$1 first_car=$2 first_driver=$3 second_car=$4 second_driver=$5 expected=$6
    local fifo="$tmp_dir/$name.fifo" first_log="$tmp_dir/$name.first" second_log="$tmp_dir/$name.second"
    local first_pid second_pid input_fd waiting=false second_status=0
    mkfifo "$fifo"
    exec {input_fd}<>"$fifo"
    run_sql --quiet < "$fifo" > "$first_log" 2>&1 &
    first_pid=$!
    printf 'BEGIN;\nINSERT INTO waybills(car_id, driver_id, route_id) VALUES (%s, %s, 1) RETURNING number;\n\\echo FIRST_INSERTED\n' \
        "$first_car" "$first_driver" >&"$input_fd"

    for ((attempt = 0; attempt < 120; attempt++)); do
        if grep -q '^FIRST_INSERTED$' "$first_log"; then break; fi
        sleep 0.05
    done
    if ! grep -q '^FIRST_INSERTED$' "$first_log"; then
        printf 'ROLLBACK;\n\\q\n' >&"$input_fd"
        wait "$first_pid" || true
        cat "$first_log"
        return 1
    fi

    run_sql --quiet > "$second_log" 2>&1 <<SQL &
\set VERBOSITY verbose
SET application_name = '$name';
SET statement_timeout = '20s';
INSERT INTO waybills(car_id, driver_id, route_id) VALUES ($second_car, $second_driver, 1) RETURNING number;
SQL
    second_pid=$!
    for ((attempt = 0; attempt < 120; attempt++)); do
        if [[ $(run_sql -Atc "SELECT EXISTS (SELECT 1 FROM pg_stat_activity WHERE application_name = '$name' AND wait_event_type = 'Lock')") == t ]]; then
            waiting=true
            break
        fi
        if ! kill -0 "$second_pid" 2>/dev/null; then break; fi
        sleep 0.05
    done

    printf 'COMMIT;\n\\q\n' >&"$input_fd"
    exec {input_fd}>&-
    wait "$first_pid"
    wait "$second_pid" || second_status=$?
    if [[ "$waiting" != true ]]; then
        cat "$first_log" "$second_log"
        return 1
    fi
    if [[ "$expected" == success ]]; then
        test "$second_status" -eq 0
        first_number=$(grep -o 'ПЛ-[0-9]\{8\}-[0-9]\+' "$first_log")
        second_number=$(grep -o 'ПЛ-[0-9]\{8\}-[0-9]\+' "$second_log")
        test "$first_number" != "$second_number"
        printf '%s: both issued, distinct numbers %s and %s\n' "$name" "$first_number" "$second_number"
    else
        test "$second_status" -ne 0
        grep -q 'PT409' "$second_log"
        grep -q "$expected" "$second_log"
        printf '%s: second transaction returned PT409 after waiting\n' "$name"
    fi
}

race same_car 1 1 1 2 'ТС заблокировано или уже находится на линии'
race same_driver 3 3 4 3 'Водитель уже находится на линии'
race independent 5 5 6 6 success

test "$(run_sql -Atc 'SELECT count(*) FROM waybills WHERE closed_at IS NULL')" = 4
test "$(run_sql -Atc 'SELECT count(DISTINCT number) FROM waybills')" = 4
