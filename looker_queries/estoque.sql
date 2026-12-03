-- Estoque por dia: custo do dia (curva ABC) e saldo acumulado até a data
WITH premissas AS (
    SELECT 2 AS prazo_dias, 1 AS seguranca_dias, 30.0 AS custo_pedido, 0.20 AS taxa_armazenagem
),
consumo AS (
    SELECT o.created_at::date AS data, r.ing_id,
           SUM(o.quantity * r.quantity) AS peso,
           SUM(o.quantity * r.quantity * ing.ing_price / ing.ing_weight) AS custo
    FROM orders o
    JOIN item i ON i.item_id = o.item_id
    JOIN recipe r ON r.recipe_id = i.sku
    JOIN ingredient ing ON ing.ing_id = r.ing_id
    GROUP BY 1, 2
),
grade AS (
    SELECT d.data, u.ing_id
    FROM (SELECT DISTINCT data FROM consumo) d
    CROSS JOIN (SELECT DISTINCT ing_id FROM consumo) u
),
serie AS (
    SELECT g.data, g.ing_id,
           COALESCE(c.custo, 0) AS custo,
           SUM(COALESCE(c.peso, 0)) OVER w AS peso_acumulado,
           COUNT(*) OVER w AS dias
    FROM grade g
    LEFT JOIN consumo c ON c.data = g.data AND c.ing_id = g.ing_id
    WINDOW w AS (PARTITION BY g.ing_id ORDER BY g.data)
),
base AS (
    SELECT s.data, ing.ing_id, ing.ing_name, ing.ing_meas, ing.ing_price, ing.ing_weight, s.custo,
           s.peso_acumulado::NUMERIC / s.dias AS consumo_diario,
           COALESCE(inv.quantity, 0) * ing.ing_weight - s.peso_acumulado AS peso_restante
    FROM serie s
    JOIN ingredient ing ON ing.ing_id = s.ing_id
    LEFT JOIN inventory inv ON inv.item_id = s.ing_id
),
pareto AS (
    SELECT *,
           SUM(custo) OVER (PARTITION BY data ORDER BY custo DESC, ing_id)
               / NULLIF(SUM(custo) OVER (PARTITION BY data), 0) AS pct_acumulado,
           custo / NULLIF(SUM(custo) OVER (PARTITION BY data), 0) AS pct_custo
    FROM base
)
SELECT a.data, a.ing_name,
       ROUND(a.custo::NUMERIC, 2) AS custo_consumido,
       ROUND(a.pct_acumulado::NUMERIC, 2) AS pct_acumulado,
       CASE WHEN a.pct_acumulado - a.pct_custo < 0.80 THEN 'A'
            WHEN a.pct_acumulado - a.pct_custo < 0.95 THEN 'B'
            ELSE 'C' END AS classe_abc,
       ROUND(a.consumo_diario, 0) AS consumo_diario,
       a.peso_restante,
       ROUND(a.peso_restante / NULLIF(a.consumo_diario, 0), 1) AS dias_cobertura,
       ROUND(a.consumo_diario * (p.prazo_dias + p.seguranca_dias), 0) AS ponto_reposicao,
       CASE WHEN a.peso_restante < 0 THEN 'Verificar dado'
            WHEN a.peso_restante <= a.consumo_diario * (p.prazo_dias + p.seguranca_dias) THEN 'Repor'
            ELSE 'OK' END AS situacao,
       CEIL(SQRT(2 * (a.consumo_diario * 365 / a.ing_weight) * p.custo_pedido
                 / (a.ing_price * p.taxa_armazenagem))) AS lote_economico_embalagens,
       a.ing_meas AS unidade_medida
FROM pareto a
CROSS JOIN premissas p
