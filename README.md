# Transport-company-application

Серверная часть информационной системы для автоматизации технического
обслуживания и контроля выпуска на линию подвижного состава маршрутных такси
и автобусов (выпускная квалификационная работа, ННГУ им. Н. И. Лобачевского).

Клиентская часть: [Transport-company-application-UI](https://github.com/azujkova-chlorum/Transport-company-application-UI).

## Возможности

- учет пробега по координатам от бортовых устройств и остатков пробега до ТО-1, ТО-2 и КР;
- корректирование нормативов ТО с учетом условий эксплуатации;
- прогноз дат технических воздействий и затрат на обслуживание;
- предрейсовый контроль по чек-листу, медосмотр водителей, заявки на ремонт;
- оформление путевых листов с автоматической проверкой допуска к выпуску.

Правила допуска к выпуску реализованы в базе данных (функции и триггеры
PostgreSQL), поэтому соблюдаются независимо от клиентского приложения.

## Структура

| Путь | Содержимое |
|---|---|
| `src/main/java` | приложение Spring Boot (Controller → Service → Repository → Model) |
| `src/main/resources/db/migration` | схема, функции, триггеры и начальные данные (Flyway) |
| `src/test/java` | модульные тесты сервисов и контроллеров |
| `db-tests/test_release.sql` | сценарии учета пробега, ТО и контроля выпуска |
| `db-tests/test_concurrency.sh` | конкурентный выпуск в независимых сеансах PostgreSQL |
| `simulation/simulate.js` | имитация бортовых устройств для демонстрации |

## Требования

- JDK 8 или новее, Maven 3;
- PostgreSQL 12 или новее;
- Node.js 18 или новее — только для скрипта моделирования.

## Запуск с нуля

1. Установите PostgreSQL 16, Maven 3 и JDK. Сборка проверена на JDK 8
   и JDK 21. На JDK новее 8 добавляйте `-Dmaven.compiler.release=8`.
2. Создайте пустую базу от имени пользователя, который будет выполнять
   миграции. Пример для локальной БД и пользователя `postgres`.

   ```sh
   createdb -h 127.0.0.1 -U postgres transport_demo
   export SPRING_DATASOURCE_URL=jdbc:postgresql://127.0.0.1:5432/transport_demo
   export SPRING_DATASOURCE_USERNAME=postgres
   read -rsp 'Пароль PostgreSQL: ' DB_PASSWORD; echo
   export DB_PASSWORD
   export JWT_SECRET="$(openssl rand -hex 32)"
   ```

3. Запустите приложение. Flyway применит V1 и V2.

   ```sh
   mvn spring-boot:run
   # На JDK 21: mvn -Dmaven.compiler.release=8 spring-boot:run
   ```

API будет доступен по адресу `http://localhost:8080/api`. Для клиентского
запуска используйте ту же ветку и соответствующий порт API. [Инструкция Vue](https://github.com/azujkova-chlorum/Transport-company-application-UI/blob/thesis-recovery/README.md)

Если PostgreSQL запускается через Docker, вместо ручного создания базы
можно инициализировать её в новом контейнере. Задайте `DB_PASSWORD` до
выполнения команды:

```sh
export POSTGRES_PASSWORD="$DB_PASSWORD"
docker run -d --name transport-pg -e POSTGRES_PASSWORD -e POSTGRES_DB=transport_demo \
  -p 127.0.0.1:5432:5432 postgres:16
```

## Демонстрационные данные

Для показа на защите используйте [отдельный демонстрационный стенд](demo/defense/README.md)
с реалистичным автопарком, рабочими сценариями и скриншотами 1920×1080.

На отдельной пустой базе `transport_demo` после миграций выполните:

```sh
read -rsp 'Пароль синтетических учётных записей: ' DEMO_PASSWORD; echo
export DEMO_PASSWORD
psql -h 127.0.0.1 -U postgres -d transport_demo -f demo/prepare.sql
```

Задайте пароль длиной не менее 12 символов и не более 72 байт.
Скрипт создаёт учебных водителей, транспорт с ID 1–10 для симулятора,
историю пробега и шесть учётных записей с этим паролем. Логины —
`demo-admin`, `demo-dispatcher`, `demo-inspector`, `demo-medic`,
`demo-mechanic` и `demo-device`. Для автоматизированного прогона создайте
отдельную пустую базу `transport_e2e` и загрузите только учётные записи
параметром `-v demo_accounts_only=true`. Фикстуры требуют доступного
расширения PostgreSQL `pgcrypto`.

## Обновление базы

Flyway применяет `V2__MaintenanceAndRelease.sql` после V1 из
`thesis-db-update`. Для базы, инициализированной Maven-плагином Flyway 4.0.3,
укажите `SPRING_FLYWAY_TABLE=schema_version` после проверки существующей
таблицы истории и контрольной суммы V1. Обычный запуск использует
`flyway_schema_history`.

Если в истории записана V1 из `main`, требуется отдельная миграция
со старой схемы. Если обнаружены старые заявки `PLAN` без вида обслуживания,
определите их соответствие ТО-1, ТО-2 или КР при подготовке перехода.
V2 останавливается в этом случае, чтобы не восстанавливать ошибочный остаток.

## Тесты

Модульные тесты:

```sh
mvn test -Dmaven.compiler.release=8
```

Для двух наборов сценариев подготовьте две пустые базы, например `tc_test`
и `tc_concurrency`. Примените миграции запуском Spring Boot для каждой базы
с соответствующим `SPRING_DATASOURCE_URL`, затем остановите тестовый сервер.

```sh
psql -h 127.0.0.1 -U postgres -d tc_test -v ON_ERROR_STOP=1 -f db-tests/test_release.sql
bash db-tests/test_concurrency.sh -h 127.0.0.1 -U postgres -d tc_concurrency
```

Первый скрипт выводит результаты 22 сценариев. Второй запускает параллельный
выпуск одной машины, одного водителя и двух независимых пар.

## Передача координат

Для демонстрации без внешнего сервиса маршрутизации отправьте учебные точки
двух подготовленных машин через настоящий API.

```sh
API_URL=http://localhost:8080/api node demo/send-points.mjs
```

Для маршрутов по дорогам симулятору дополнительно нужен действующий
`MAPBOX_TOKEN` и Node.js 18 или новее. Задайте ключ Mapbox в окружении,
затем запустите из корня сервера:

```sh
DEVICE_LOGIN=demo-device DEVICE_PASSWORD="$DEMO_PASSWORD" node simulation/simulate.js
```

`API_URL` задаёт адрес API, по умолчанию `http://localhost:8080/api`.
`STEP_MS` задаёт интервал отправки координат, по умолчанию 2000 мс.
Карта в Vue использует OpenStreetMap и обходится без ключа Mapbox.

[Итоговая матрица соответствия ВКР](docs/conformance.md) · [Сценарий защиты](docs/defense.md)
