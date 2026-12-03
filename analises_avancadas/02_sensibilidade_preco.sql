-- SENSIBILIDADE: se um ingrediente encarecer X%, quanto cada item perde de margem?
-- Grão: 1 linha por item x ingrediente. No Looker, filtre por ingrediente.
WITH premissa AS (
    SELECT 0.20::NUMERIC AS aumento          -- cenário: +20%
),
partes AS (                  -- custo de cada ingrediente em 1 unidade do item
    SELECT item_name, ing_name,
           SUM(unit_cost * recipe_quantity)::NUMERIC AS custo_ing
    FROM stock1
    WHERE ing_id IS NOT NULL
    GROUP BY item_name, ing_name
),
custos AS (                  -- custo total do item, repetido em cada linha
    SELECT *, SUM(custo_ing) OVER (PARTITION BY item_name) AS custo_total
    FROM partes
),
vendas AS (
    SELECT item_id, SUM(quantity) AS vendidos
    FROM orders
    GROUP BY item_id
)
SELECT
    c.item_name,
    i.item_cat,
    c.ing_name,
    ROUND(c.custo_ing / c.custo_total * 100, 1) AS peso_no_custo_pct,
    ROUND((i.item_price - c.custo_total) / i.item_price * 100, 2) AS margem_atual_pct,
    ROUND((i.item_price - c.custo_total - c.custo_ing * p.aumento) / i.item_price * 100, 2) AS margem_cenario_pct,
    -- impacto em R$ considerando o volume vendido no período
    ROUND(c.custo_ing * p.aumento * v.vendidos, 2) AS perda_reais
FROM custos c
JOIN item i ON i.item_name = c.item_name
JOIN vendas v ON v.item_id = i.item_id
CROSS JOIN premissa p
ORDER BY perda_reais DESC;
