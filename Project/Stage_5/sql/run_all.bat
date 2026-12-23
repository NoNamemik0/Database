@echo off
rem Запуск всего SQL-набора на БД turagentstvo
set PGPASSWORD=%1
"C:\Program Files\PostgreSQL8in\psql.exe" -h 127.0.0.1 -p 5433 -U postgres -d turagentstvo -f 00_install_all.sql
pause
