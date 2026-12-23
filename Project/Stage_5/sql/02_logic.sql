-- ======================================================================
-- Этап 5.02 — логика на уровне БД: триггеры бизнес-правил
-- Реализует правила, которые CHECK-ом не выражаются:
--   Б3: Общая_Стоимость = сумма компонентов (автопересчёт);
--   Б4: платёж не больше текущего долга по путёвке;
--   Б6: статус «Оплачена» — только при полной оплате;
--   Б8: перелёт не может быть вне диапазона дат путёвки.
-- ======================================================================

-- ---------------------------------------------------------------------
-- Б3: пересчёт стоимости путёвки при любом изменении её компонентов
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_recalc_tour_cost() RETURNS trigger AS $$
DECLARE
    v_tour BIGINT := COALESCE(NEW.ID_Путевки, OLD.ID_Путевки);
BEGIN
    UPDATE Путевка
       SET Общая_Стоимость =
             (SELECT COALESCE(SUM(Цена_На_Момент), 0) FROM Путевка_Отель     WHERE ID_Путевки = v_tour)
           + (SELECT COALESCE(SUM(Цена_На_Момент), 0) FROM Путевка_Перелет   WHERE ID_Путевки = v_tour)
           + (SELECT COALESCE(SUM(Цена_На_Момент), 0) FROM Путевка_Трансфер  WHERE ID_Путевки = v_tour)
           + (SELECT COALESCE(SUM(Цена_На_Момент), 0) FROM Путевка_Страховка WHERE ID_Путевки = v_tour)
     WHERE ID_Путевки = v_tour;
    RETURN NULL;  -- AFTER-триггер: результат триггеру не нужен
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_recalc_hotel     ON Путевка_Отель;
DROP TRIGGER IF EXISTS trg_recalc_flight    ON Путевка_Перелет;
DROP TRIGGER IF EXISTS trg_recalc_transfer  ON Путевка_Трансфер;
DROP TRIGGER IF EXISTS trg_recalc_insurance ON Путевка_Страховка;

CREATE TRIGGER trg_recalc_hotel     AFTER INSERT OR UPDATE OR DELETE ON Путевка_Отель
    FOR EACH ROW EXECUTE FUNCTION fn_recalc_tour_cost();
CREATE TRIGGER trg_recalc_flight    AFTER INSERT OR UPDATE OR DELETE ON Путевка_Перелет
    FOR EACH ROW EXECUTE FUNCTION fn_recalc_tour_cost();
CREATE TRIGGER trg_recalc_transfer  AFTER INSERT OR UPDATE OR DELETE ON Путевка_Трансфер
    FOR EACH ROW EXECUTE FUNCTION fn_recalc_tour_cost();
CREATE TRIGGER trg_recalc_insurance AFTER INSERT OR UPDATE OR DELETE ON Путевка_Страховка
    FOR EACH ROW EXECUTE FUNCTION fn_recalc_tour_cost();

-- ---------------------------------------------------------------------
-- Б4: платёж не превышает текущий долг (стоимость − ранее оплаченное).
-- Для отменённых и завершённых путёвок проверка не выполняется:
-- там идут операции возврата и закрытия.
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_check_payment_limit() RETURNS trigger AS $$
DECLARE
    v_tour  Путевка;
    v_paid  NUMERIC;
BEGIN
    SELECT * INTO v_tour FROM Путевка WHERE ID_Путевки = NEW.ID_Путевки;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Путёвка % не найдена', NEW.ID_Путевки;
    END IF;
    IF v_tour.Статус IN ('Отменена', 'Завершена') THEN
        RETURN NEW;
    END IF;
    SELECT COALESCE(SUM(Сумма), 0) INTO v_paid
    FROM Оплата WHERE ID_Путевки = NEW.ID_Путевки;
    IF NEW.Сумма > v_tour.Общая_Стоимость - v_paid THEN
        RAISE EXCEPTION 'Платёж % превышает долг по путёвке %: осталось оплатить %',
            NEW.Сумма, NEW.ID_Путевки, v_tour.Общая_Стоимость - v_paid;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_payment_limit ON Оплата;
CREATE TRIGGER trg_payment_limit BEFORE INSERT OR UPDATE ON Оплата
    FOR EACH ROW EXECUTE FUNCTION fn_check_payment_limit();

-- ---------------------------------------------------------------------
-- Б6: «Оплачена» — только когда сумма платежей покрывает стоимость.
-- Проверка на UPDATE: при загрузке исторических данных путёвка может
-- появиться сразу со статусом «Оплачена» (INSERT проверку не проходит).
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_check_paid_status() RETURNS trigger AS $$
DECLARE
    v_paid NUMERIC;
BEGIN
    IF NEW.Статус = 'Оплачена' AND OLD.Статус <> 'Оплачена' THEN
        SELECT COALESCE(SUM(Сумма), 0) INTO v_paid
        FROM Оплата WHERE ID_Путевки = NEW.ID_Путевки;
        IF v_paid < NEW.Общая_Стоимость THEN
            RAISE EXCEPTION 'Статус «Оплачена» недопустим: оплачено % из %',
                v_paid, NEW.Общая_Стоимость;
        END IF;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_paid_status ON Путевка;
CREATE TRIGGER trg_paid_status BEFORE UPDATE OF Статус ON Путевка
    FOR EACH ROW EXECUTE FUNCTION fn_check_paid_status();

-- ---------------------------------------------------------------------
-- Б8: перелёт не добавляется вне диапазона дат путёвки
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_check_flight_in_tour() RETURNS trigger AS $$
DECLARE
    v_start DATE;
    v_end   DATE;
BEGIN
    SELECT Дата_Начала, Дата_Окончания INTO v_start, v_end
    FROM Путевка WHERE ID_Путевки = NEW.ID_Путевки;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Путёвка % не найдена', NEW.ID_Путевки;
    END IF;
    IF NOT EXISTS (
        SELECT 1 FROM Перелет р
        WHERE р.ID_Рейса = NEW.ID_Рейса
          AND р.Дата_Время_Вылета::date BETWEEN v_start AND v_end
    ) THEN
        RAISE EXCEPTION 'Рейс % не попадает в диапазон дат путёвки %..%',
            NEW.ID_Рейса, v_start, v_end;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_flight_in_tour ON Путевка_Перелет;
CREATE TRIGGER trg_flight_in_tour BEFORE INSERT OR UPDATE OF ID_Рейса ON Путевка_Перелет
    FOR EACH ROW EXECUTE FUNCTION fn_check_flight_in_tour();
