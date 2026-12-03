-- Eficiência da equipe: oferta × demanda por hora
-- Você tem os turnos (rota + shift) e os pedidos por hora. Cruzando os dois, dá para calcular:

-- Vendas por hora trabalhada e pedidos por funcionário por hora.
-- Custo de mão de obra como % da receita: R$ 575,88 ÷ R$ 5,97K ≈ 9,6%.
-- Horários com gente demais ou de menos. Seu gráfico mostra uma queda forte por volta das 14h–18h, e o turno do almoço termina às 14h30.

WITH custo_item AS (
    SELECT
        r.recipe_id,
        SUM(r.quantity * ing.ing_price / ing.ing_weight) AS custo_unitario
    FROM recipe r
    JOIN ingredient ing ON ing.ing_id = r.ing_id
    GROUP BY r.recipe_id
),
demanda AS (
    SELECT
        o.created_at::date                   AS data,
        EXTRACT(HOUR FROM o.created_at)::INT AS hora,
        COUNT(DISTINCT o.order_id)           AS total_pedidos,
        SUM(o.quantity * i.item_price)       AS receita_bruta,
        SUM(o.quantity * c.custo_unitario)   AS custo_insumos
    FROM orders o
    JOIN item i ON i.item_id = o.item_id
    LEFT JOIN custo_item c ON c.recipe_id = i.sku
    GROUP BY 1, 2
),
oferta AS (
    SELECT
        d.data,
        d.hora,
        SUM(ov.horas)                  AS horas_trabalhadas,
        SUM(ov.horas * st.hourly_rate) AS custo_mao_de_obra
    FROM demanda d
    JOIN rota r   ON r.date::date = d.data
    JOIN shift sh ON sh.shift_id = r.shift_id
    JOIN staff st ON st.staff_id = r.staff_id
    CROSS JOIN LATERAL (
        SELECT EXTRACT(EPOCH FROM (
            LEAST(sh.end_time - TIME '00:00', (d.hora + 1) * INTERVAL '1 hour') -
            GREATEST(sh.start_time - TIME '00:00', d.hora * INTERVAL '1 hour')
        )) / 3600.0 AS horas
    ) ov
    WHERE ov.horas > 0
    GROUP BY d.data, d.hora
)
SELECT
    d.data + d.hora * INTERVAL '1 hour' AS data_hora,
    d.total_pedidos,
    d.receita_bruta,
    o.horas_trabalhadas,
    o.custo_mao_de_obra,
    ROUND(d.custo_insumos::NUMERIC, 2) AS custo_insumos,
    ROUND((COALESCE(o.custo_mao_de_obra, 0) + COALESCE(d.custo_insumos, 0))::NUMERIC, 2) AS custo_operacional
FROM demanda d
LEFT JOIN oferta o ON o.data = d.data AND o.hora = d.hora
ORDER BY data_hora