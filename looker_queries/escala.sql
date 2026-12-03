-- Fonte "PostgreSQL - 1" (custo da equipe por turno)
-- O WHERE mantem so os dias da escala que tem pedidos, para o custo
-- ser comparavel com as vendas quando nenhum filtro de data esta aplicado.
SELECT
    r.date,
    s.first_name,
    s.last_name,
    s.hourly_rate,
    sh.start_time,
    sh.end_time,
    (
        EXTRACT(HOUR FROM (sh.end_time - sh.start_time)) * 60 +
        EXTRACT(MINUTE FROM (sh.end_time - sh.start_time))
    ) / 60.0 AS hours_in_shift,
    (
        (
            EXTRACT(HOUR FROM (sh.end_time - sh.start_time)) * 60 +
            EXTRACT(MINUTE FROM (sh.end_time - sh.start_time))
        ) / 60.0
    ) * s.hourly_rate AS staff_cost
FROM
    rota r
LEFT JOIN staff s ON r.staff_id = s.staff_id
LEFT JOIN shift sh ON r.shift_id = sh.shift_id
WHERE r.date IN (SELECT created_at::date FROM orders);
