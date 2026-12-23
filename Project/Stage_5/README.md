# Этап 5. Реализация

Работающая база в PostgreSQL: скрипты развёртывания, триггеры бизнес-правил, роли, тестовые данные, запросы из ТЗ и проверки ограничений. Всё выполнено на PostgreSQL 18.

## SQL-скрипты (выполнять по порядку)

| Скрипт | Содержимое |
|---|---|
| [`sql/01_schema.sql`](sql/01_schema.sql) | 14 таблиц, ограничения, 21 индекс, fillfactor |
| [`sql/02_logic.sql`](sql/02_logic.sql) | Триггеры бизнес-правил: Б3 (автопересчёт стоимости), Б4 (платёж ≤ долга), Б6 («Оплачена» при полной оплате), Б8 (перелёт в датах тура) |
| [`sql/03_views_roles.sql`](sql/03_views_roles.sql) | 3 представления (нагрузка менеджеров, долги, контроль стоимости) + роли klient/manager/admin |
| [`sql/04_seed.sql`](sql/04_seed.sql) | Тестовые данные: отели, авиакомпании, рейсы, 6 путёвок во всех статусах |
| [`sql/05_queries.sql`](sql/05_queries.sql) | Запросы из ТЗ: подбор отелей, состав путёвки, нагрузка менеджеров, долги, топ отелей |
| [`sql/06_constraint_checks.sql`](sql/06_constraint_checks.sql) | 13 проверок ограничений: PK, FK, UNIQUE, CHECK и триггеры — каждая в своей транзакции |
| [`sql/07_dml_export.sql`](sql/07_dml_export.sql) | DML-операции процессов + выгрузка отчётов в CSV |
| [`sql/08_load_test.sql`](sql/08_load_test.sql) | Нагрузочный тест: 2 000 путёвок, EXPLAIN ANALYZE, полный откат |
| [`sql/00_install_all.sql`](sql/00_install_all.sql) | Мастер-скрипт: выполняет всё по порядку |
| [`sql/run_all.sh`](sql/run_all.sh) / `run_all.bat` | Обёртки для запуска |

## Развёртывание

```bash
psql -U postgres -c "CREATE DATABASE turagentstvo ENCODING 'UTF8';"
cd sql
psql -U postgres -d turagentstvo -f 00_install_all.sql
```

Скрипт `06` намеренно выдаёт ошибки (PK/FK/UNIQUE/CHECK) — это ожидаемые результаты проверок; каждая проверка откатывается транзакцией. Нагрузочный тест `08` тоже завершается ROLLBACK.

**Файлы:** [Отчёт этапа 5 (docx)](<Этап 5. Реализация.docx>)
