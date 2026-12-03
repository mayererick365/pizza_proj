-- COMPRAS PARA OS PRÓXIMOS 7 DIAS (usa DADOS SIMULADOS para a demanda).
-- Demanda semanal prevista = média das últimas 8 semanas. Grão: 1 linha por ingrediente.
WITH demanda AS (
    SELECT item_id, SUM(quantidade)::NUMERIC / 8 AS unidades_semana
    FROM vendas_simuladas
    WHERE data > (SELECT MAX(data) - 56 FROM vendas_simuladas)
    GROUP BY item_id
),
necessidade AS (             -- explode cada item na sua receita
    SELECT r.ing_id, SUM(d.unidades_semana * r.quantity) AS necessario
    FROM demanda d
    JOIN item i ON i.item_id = d.item_id
    JOIN recipe r ON r.recipe_id = i.sku
    GROUP BY r.ing_id
),
consumo AS (                 -- já gasto no dia real
    SELECT ing_id, SUM(order_weight) AS consumido
    FROM stock1
    WHERE ing_id IS NOT NULL
    GROUP BY ing_id
),
saldo AS (
    SELECT n.ing_id, n.necessario,
           GREATEST(COALESCE(inv.quantity, 0) * ing.ing_weight - COALESCE(c.consumido, 0), 0) AS disponivel,
           ing.ing_name, ing.ing_meas, ing.ing_weight, ing.ing_price
    FROM necessidade n
    JOIN ingredient ing ON ing.ing_id = n.ing_id
    LEFT JOIN inventory inv ON inv.item_id = n.ing_id
    LEFT JOIN consumo c ON c.ing_id = n.ing_id
)
SELECT
    ing_name,
    ing_meas AS unidade_medida,
    ROUND(necessario, 0) AS necessidade_7_dias,
    disponivel AS estoque_disponivel,
    ROUND(disponivel / NULLIF(necessario / 7, 0), 1) AS dias_cobertura,
    CEIL(GREATEST(necessario - disponivel, 0) / ing_weight) AS embalagens_a_comprar,
    ROUND(CEIL(GREATEST(necessario - disponivel, 0) / ing_weight) * ing_price, 2) AS custo_compra
FROM saldo
ORDER BY custo_compra DESC, dias_cobertura;
