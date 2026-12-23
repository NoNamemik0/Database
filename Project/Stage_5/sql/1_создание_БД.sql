-- ======================================================================
-- Этап 5. Скрипт создания БД «Турагентство»
-- Повторный запуск безопасен: в начале удаляем старые таблицы.
-- ======================================================================

DROP TABLE IF EXISTS Оплата, Путевка_Перелет, Путевка_Трансфер, Путевка_Страховка,
    Путевка_Отель, Путевка, Страховка, Перелет, Трансфер, Страховая_компания,
    Авиакомпания, Отель, Сотрудник, Клиент CASCADE;

-- ======================================================================
-- 1. Простые таблицы (без внешних ключей)
-- ======================================================================

CREATE TABLE Клиент (
    ID_Клиента   BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    Фамилия      VARCHAR(50)  NOT NULL,
    Имя          VARCHAR(50)  NOT NULL,
    Паспорт      VARCHAR(20)  NOT NULL UNIQUE,   -- Б5
    Телефон      VARCHAR(20)  NOT NULL UNIQUE,   -- Б5
    Email        VARCHAR(254) NOT NULL UNIQUE    -- Б5
);

CREATE TABLE Сотрудник (
    ID_Сотрудника   INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    Табельный_номер VARCHAR(10) NOT NULL UNIQUE,
    Фамилия         VARCHAR(50) NOT NULL,
    Имя             VARCHAR(50) NOT NULL,
    Должность       VARCHAR(20) NOT NULL
        CHECK (Должность IN ('менеджер', 'администратор'))
);

CREATE TABLE Отель (
    ID_Отеля      INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    Название      VARCHAR(200)  NOT NULL,
    Страна_Город  VARCHAR(120)  NOT NULL,
    Звездность    SMALLINT      NOT NULL CHECK (Звездность BETWEEN 1 AND 5),
    Цена_За_Ночь  NUMERIC(10,2) NOT NULL CHECK (Цена_За_Ночь > 0)
);

-- авиакомпаний может быть несколько, поэтому отдельный справочник
CREATE TABLE Авиакомпания (
    ID_Авиакомпании INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    Название        VARCHAR(100) NOT NULL UNIQUE,
    Код_ИАТА        VARCHAR(2)   NOT NULL UNIQUE CHECK (char_length(Код_ИАТА) = 2)
);

CREATE TABLE Трансфер (
    ID_Трансфера    INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    Тип_Транспорта  VARCHAR(20)   NOT NULL
        CHECK (Тип_Транспорта IN ('автобус', 'микроавтобус', 'автомобиль', 'поезд', 'паром')),
    Маршрут         VARCHAR(200)  NOT NULL,
    Цена_Услуги     NUMERIC(10,2) NOT NULL CHECK (Цена_Услуги > 0)
);

CREATE TABLE Страховая_компания (
    ID_Страховой_компании INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    Название              VARCHAR(100) NOT NULL UNIQUE
);

-- ======================================================================
-- 2. Таблицы с внешними ключами
-- ======================================================================

CREATE TABLE Перелет (
    ID_Рейса          INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    ID_Авиакомпании   INTEGER       NOT NULL REFERENCES Авиакомпания (ID_Авиакомпании)
                                      ON UPDATE CASCADE ON DELETE RESTRICT,  -- Б7
    Номер_Рейса       VARCHAR(10)   NOT NULL,
    Аэропорт_Вылета   VARCHAR(3)    NOT NULL CHECK (char_length(Аэропорт_Вылета) = 3),
    Аэропорт_Прилета  VARCHAR(3)    NOT NULL CHECK (char_length(Аэропорт_Прилета) = 3),
    Дата_Время_Вылета TIMESTAMPTZ   NOT NULL,
    Цена_Билета       NUMERIC(10,2) NOT NULL CHECK (Цена_Билета > 0),
    -- один и тот же номер рейса летает каждый день, поэтому в уникальности участвует дата
    UNIQUE (ID_Авиакомпании, Номер_Рейса, Дата_Время_Вылета)
);

CREATE TABLE Страховка (
    ID_Страховки          INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    ID_Страховой_компании INTEGER       NOT NULL REFERENCES Страховая_компания (ID_Страховой_компании)
                                      ON UPDATE CASCADE ON DELETE RESTRICT,  -- Б7
    Тип_Покрытия          VARCHAR(100)  NOT NULL,
    Цена_В_День           NUMERIC(10,2) NOT NULL CHECK (Цена_В_День > 0)
);

CREATE TABLE Путевка (
    ID_Путевки       BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    ID_Клиента       BIGINT        NOT NULL REFERENCES Клиент (ID_Клиента)
                                   ON UPDATE CASCADE ON DELETE RESTRICT,
    ID_Сотрудника    INTEGER       NOT NULL REFERENCES Сотрудник (ID_Сотрудника)
                                   ON UPDATE CASCADE ON DELETE RESTRICT,
    Дата_Создания    DATE          NOT NULL DEFAULT CURRENT_DATE,
    Дата_Начала      DATE          NOT NULL,
    Дата_Окончания   DATE          NOT NULL,
    Статус           VARCHAR(20)   NOT NULL
        CHECK (Статус IN ('Новая', 'Подтверждена', 'Оплачена', 'Отменена', 'Завершена')),
    Общая_Стоимость  NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (Общая_Стоимость >= 0),  -- Б1
    CHECK (Дата_Начала < Дата_Окончания)  -- Б2
);

-- статус путёвки меняется часто, оставляем место для HOT-обновлений (этап 4)
ALTER TABLE Путевка SET (fillfactor = 85);

CREATE TABLE Оплата (
    ID_Оплаты      BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    ID_Путевки     BIGINT        NOT NULL REFERENCES Путевка (ID_Путевки)
                                 ON UPDATE CASCADE ON DELETE RESTRICT,
    Дата_Оплаты    TIMESTAMPTZ   NOT NULL DEFAULT CURRENT_TIMESTAMP,
    Сумма          NUMERIC(12,2) NOT NULL CHECK (Сумма > 0),  -- Б4 (часть 1)
    Способ_Оплаты  VARCHAR(20)   NOT NULL
        CHECK (Способ_Оплаты IN ('наличные', 'банковская карта', 'перевод'))
);

-- ======================================================================
-- 3. Таблицы связи M:N (состав путёвки)
-- ======================================================================

CREATE TABLE Путевка_Отель (
    ID_Путевки          BIGINT        NOT NULL REFERENCES Путевка (ID_Путевки)
                                      ON UPDATE CASCADE ON DELETE CASCADE,
    ID_Отеля            INTEGER       NOT NULL REFERENCES Отель (ID_Отеля)
                                      ON UPDATE CASCADE ON DELETE RESTRICT,  -- Б7
    Дата_Заезда         DATE          NOT NULL,
    Дата_Выезда         DATE          NOT NULL CHECK (Дата_Заезда < Дата_Выезда),
    Количество_Номеров  SMALLINT      NOT NULL CHECK (Количество_Номеров > 0),
    Цена_На_Момент      NUMERIC(10,2) NOT NULL CHECK (Цена_На_Момент >= 0),
    PRIMARY KEY (ID_Путевки, ID_Отеля)
);

CREATE TABLE Путевка_Перелет (
    ID_Путевки           BIGINT        NOT NULL REFERENCES Путевка (ID_Путевки)
                                       ON UPDATE CASCADE ON DELETE CASCADE,
    ID_Рейса             INTEGER       NOT NULL REFERENCES Перелет (ID_Рейса)
                                       ON UPDATE CASCADE ON DELETE RESTRICT,  -- Б7
    Количество_Билетов   SMALLINT      NOT NULL CHECK (Количество_Билетов > 0),
    Класс_Обслуживания   VARCHAR(20)   NOT NULL
                           CHECK (Класс_Обслуживания IN ('эконом', 'комфорт', 'бизнес')),
    Цена_На_Момент       NUMERIC(10,2) NOT NULL CHECK (Цена_На_Момент >= 0),
    PRIMARY KEY (ID_Путевки, ID_Рейса)
);

CREATE TABLE Путевка_Трансфер (
    ID_Путевки           BIGINT        NOT NULL REFERENCES Путевка (ID_Путевки)
                                       ON UPDATE CASCADE ON DELETE CASCADE,
    ID_Трансфера         INTEGER       NOT NULL REFERENCES Трансфер (ID_Трансфера)
                                       ON UPDATE CASCADE ON DELETE RESTRICT,
    Дата_Услуги          DATE          NOT NULL,
    Количество_Человек   SMALLINT      NOT NULL CHECK (Количество_Человек > 0),
    Цена_На_Момент       NUMERIC(10,2) NOT NULL CHECK (Цена_На_Момент >= 0),
    PRIMARY KEY (ID_Путевки, ID_Трансфера)
);

CREATE TABLE Путевка_Страховка (
    ID_Путевки            BIGINT        NOT NULL REFERENCES Путевка (ID_Путевки)
                                        ON UPDATE CASCADE ON DELETE CASCADE,
    ID_Страховки          INTEGER       NOT NULL REFERENCES Страховка (ID_Страховки)
                                        ON UPDATE CASCADE ON DELETE RESTRICT,
    Дата_Начала           DATE          NOT NULL,
    Дата_Окончания        DATE          NOT NULL CHECK (Дата_Начала < Дата_Окончания),  -- Б2
    Количество_Туристов   SMALLINT      NOT NULL CHECK (Количество_Туристов > 0),
    Цена_На_Момент        NUMERIC(10,2) NOT NULL CHECK (Цена_На_Момент >= 0),
    PRIMARY KEY (ID_Путевки, ID_Страховки)
);

-- ======================================================================
-- 4. Индексы под частые запросы (обоснование каждого — в этапе 4)
-- ======================================================================

CREATE INDEX idx_Путевка_Клиент    ON Путевка (ID_Клиента);
CREATE INDEX idx_Путевка_Сотрудник ON Путевка (ID_Сотрудника);
CREATE INDEX idx_Путевка_Начало    ON Путевка (Дата_Начала);

-- самый горячий запрос: «что сейчас в работе»
CREATE INDEX idx_Путевка_Активные ON Путевка (Дата_Создания)
    WHERE Статус IN ('Новая', 'Подтверждена');

CREATE INDEX idx_Отель_Поиск          ON Отель (Страна_Город, Звездность);
CREATE INDEX idx_Перелет_Маршрут      ON Перелет (Аэропорт_Вылета, Аэропорт_Прилета, Дата_Время_Вылета);
CREATE INDEX idx_Перелет_Авиакомпания ON Перелет (ID_Авиакомпании);
CREATE INDEX idx_Оплата_Путевка       ON Оплата (ID_Путевки);
CREATE INDEX idx_Оплата_Дата          ON Оплата (Дата_Оплаты);

-- индексы по компонентам: нужны СУБД при ON DELETE RESTRICT
CREATE INDEX idx_Проживание_Отель      ON Путевка_Отель (ID_Отеля);
CREATE INDEX idx_ПерелетТура_Рейс      ON Путевка_Перелет (ID_Рейса);
CREATE INDEX idx_ТрансферТура_Трансфер ON Путевка_Трансфер (ID_Трансфера);
CREATE INDEX idx_СтраховкаТура_Страх   ON Путевка_Страховка (ID_Страховки);

-- ======================================================================
-- 5. Представления для типовых отчётов
-- ======================================================================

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
