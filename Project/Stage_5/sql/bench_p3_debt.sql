-- Бенчмарк П3/П4: контроль долга по путёвке (индекс Оплата(ID_Путевки))
EXPLAIN (ANALYZE, BUFFERS)
SELECT COALESCE(SUM(Сумма), 0) AS уплачено
FROM Оплата
WHERE ID_Путевки = 1;
