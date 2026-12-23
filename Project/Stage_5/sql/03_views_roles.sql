-- ======================================================================
-- Этап 5.03 — представления (типовые отчёты) и роли пользователей
-- ======================================================================

DROP VIEW IF EXISTS v_Нагрузка_Менеджеров;
DROP VIEW IF EXISTS v_Долги_Путевок;
DROP VIEW IF EXISTS v_Контроль_Стоимости;

-- нагрузка менеджеров (процесс «Учёт нагрузки менеджеров» из ТЗ)
CREATE VIEW v_Нагрузка_Менеджеров AS
SELECT e.Фамилия || ' ' || e.Имя           AS менеджер,
       COUNT(п.ID_Путевки)                 AS путёвок,
       COALESCE(SUM(п.Общая_Стоимость), 0) AS сумма_продаж
FROM Сотрудник e
LEFT JOIN Путевка п ON п.ID_Сотрудника = e.ID_Сотрудника
GROUP BY e.ID_Сотрудника, e.Фамилия, e.Имя;

-- долг по путёвкам (контроль Б4)
CREATE VIEW v_Долги_Путевок AS
SELECT п.ID_Путевки,
       к.Фамилия || ' ' || к.Имя                      AS клиент,
       п.Статус,
       п.Общая_Стоимость,
       COALESCE(SUM(о.Сумма), 0)                      AS уплачено,
       п.Общая_Стоимость - COALESCE(SUM(о.Сумма), 0)  AS долг
FROM Путевка п
JOIN Клиент к ON к.ID_Клиента = п.ID_Клиента
LEFT JOIN Оплата о ON о.ID_Путевки = п.ID_Путевки
GROUP BY п.ID_Путевки, клиент, п.Статус, п.Общая_Стоимость;

-- контроль Б3: расхождений между стоимостью путёвки и суммой компонентов быть не должно
CREATE VIEW v_Контроль_Стоимости AS
SELECT п.ID_Путевки,
       п.Общая_Стоимость AS стоимость_в_путёвке,
       (SELECT COALESCE(SUM(Цена_На_Момент), 0) FROM Путевка_Отель      по WHERE по.ID_Путевки = п.ID_Путевки) +
       (SELECT COALESCE(SUM(Цена_На_Момент), 0) FROM Путевка_Перелет    пп WHERE пп.ID_Путевки = п.ID_Путевки) +
       (SELECT COALESCE(SUM(Цена_На_Момент), 0) FROM Путевка_Трансфер   пт WHERE пт.ID_Путевки = п.ID_Путевки) +
       (SELECT COALESCE(SUM(Цена_На_Момент), 0) FROM Путевка_Страховка  пс WHERE пс.ID_Путевки = п.ID_Путевки)
         AS сумма_компонентов
FROM Путевка п;

-- ======================================================================
-- Роли пользователей из ТЗ: клиент, менеджер, администратор.
-- Групповые роли без права входа (NOLOGIN): пользователям их выдают
-- через GRANT <роль> TO <пользователь>.
-- ======================================================================

DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'tur_client') THEN
        CREATE ROLE tur_client NOLOGIN;
    END IF;
    IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'tur_manager') THEN
        CREATE ROLE tur_manager NOLOGIN;
    END IF;
    IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'tur_admin') THEN
        CREATE ROLE tur_admin NOLOGIN;
    END IF;
END
$$;

GRANT USAGE ON SCHEMA public TO tur_client, tur_manager, tur_admin;

-- Клиент: читает каталог услуг, регистрируется и платит.
-- Свои путёвки видит (SELECT), менять состав не может.
GRANT SELECT ON Отель, Перелет, Авиакомпания, Трансфер,
                Страховка, Страховая_компания TO tur_client;
GRANT SELECT, INSERT ON Клиент TO tur_client;
GRANT SELECT ON Путевка, Путевка_Отель, Путевка_Перелет,
                Путевка_Трансфер, Путевка_Страховка TO tur_client;
GRANT SELECT, INSERT ON Оплата TO tur_client;
GRANT SELECT ON v_Долги_Путевок TO tur_client;

-- Менеджер: формирует путёвки, меняет их состав и статусы, оформляет оплаты.
GRANT SELECT, INSERT, UPDATE, DELETE ON Путевка, Путевка_Отель, Путевка_Перелет,
                Путевка_Трансфер, Путевка_Страховка, Оплата TO tur_manager;
GRANT SELECT ON Отель, Перелет, Авиакомпания, Трансфер, Страховка,
                Страховая_компания, Клиент, Сотрудник TO tur_manager;
GRANT INSERT ON Клиент TO tur_manager;
GRANT SELECT ON v_Нагрузка_Менеджеров, v_Долги_Путевок TO tur_manager;

-- Администратор: полное управление, включая справочники и персонал.
GRANT ALL ON ALL TABLES IN SCHEMA public TO tur_admin;
