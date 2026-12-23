#!/usr/bin/env bash
# Запуск всего SQL-набора: ./run_all.sh [пароль postgres]
export PGPASSWORD="${1:-demo}"
PSQL="/c/Program Files/PostgreSQL/18/bin/psql.exe"
"$PSQL" -h 127.0.0.1 -p 5433 -U postgres -d turagentstvo -f 00_install_all.sql
