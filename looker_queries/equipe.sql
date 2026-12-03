-- Oferta x demanda por hora, incluindo horas escaladas sem pedido
WITH custo_item AS (
    SELECT r.recipe_id, SUM(r.quantity * ing.ing_price / ing.ing_weight) AS custo
    FROM recipe r
    JOIN ingredient ing ON ing.ing_id = r.ing_id
    GROUP BY r.recipe_id
),
demanda AS (
    SELECT date_trunc('hour', o.created_at) AS data_hora,
           COUNT(DISTINCT o.order_id) AS total_pedidos,
           SUM(o.quantity * i.item_price) AS receita_bruta,
           SUM(o.quantity * c.custo) AS custo_insumos
    FROM orders o
    JOIN item i ON i.item_id = o.item_id
    LEFT JOIN custo_item c ON c.recipe_id = i.sku
    GROUP BY 1
),
oferta AS (
    SELECT h.data_hora,
           SUM(ov.horas) AS horas_trabalhadas,
           SUM(ov.horas * st.hourly_rate) AS custo_mao_de_obra
    FROM rota r
    JOIN shift sh ON sh.shift_id = r.shift_id
    JOIN staff st ON st.staff_id = r.staff_id
    CROSS JOIN LATERAL generate_series(
        date_trunc('hour', r.date::date + sh.start_time),
        r.date::date + sh.end_time - INTERVAL '1 second',
        INTERVAL '1 hour') AS h(data_hora)
    CROSS JOIN LATERAL (
        SELECT EXTRACT(EPOCH FROM (
            LEAST(r.date::date + sh.end_time, h.data_hora + INTERVAL '1 hour')
            - GREATEST(r.date::date + sh.start_time, h.data_hora))) / 3600.0 AS horas
    ) ov
    WHERE r.date::date IN (SELECT created_at::date FROM orders)
    GROUP BY h.data_hora
)
SELECT COALESCE(o.data_hora, d.data_hora) AS data_hora,
       COALESCE(d.total_pedidos, 0) AS total_pedidos,
       COALESCE(d.receita_bruta, 0) AS receita_bruta,
       COALESCE(o.horas_trabalhadas, 0) AS horas_trabalhadas,
       COALESCE(o.custo_mao_de_obra, 0) AS custo_mao_de_obra,
       ROUND(COALESCE(d.custo_insumos, 0)::NUMERIC, 2) AS custo_insumos,
       ROUND((COALESCE(o.custo_mao_de_obra, 0) + COALESCE(d.custo_insumos, 0))::NUMERIC, 2) AS custo_operacional
FROM oferta o
FULL JOIN demanda d ON d.data_hora = o.data_hora
ORDER BY 1
