-- Capacidade por item e mix de producao sugerido (heuristica, nao e o otimo)
WITH RECURSIVE
consumo AS (
    SELECT ing_id, SUM(order_weight) AS consumido FROM stock1 WHERE ing_id IS NOT NULL GROUP BY ing_id
),
estoque AS (
    SELECT ing.ing_id, ing.ing_name,
           GREATEST(COALESCE(inv.quantity, 0) * ing.ing_weight - COALESCE(c.consumido, 0), 0) AS disponivel
    FROM ingredient ing
    LEFT JOIN inventory inv ON inv.item_id = ing.ing_id
    LEFT JOIN consumo c ON c.ing_id = ing.ing_id
),
receita AS (
    SELECT recipe_id, ing_id, SUM(quantity) AS qtd FROM recipe GROUP BY recipe_id, ing_id
),
vendas AS (
    SELECT item_id, SUM(quantity)::NUMERIC / (SELECT COUNT(DISTINCT created_at::date) FROM orders) AS vendido
    FROM orders GROUP BY item_id
),
produto AS (
    SELECT i.item_id, i.sku, i.item_name, i.item_cat,
           CEIL(COALESCE(v.vendido, 0)) AS demanda,
           i.item_price - SUM(r.qtd * ing.ing_price / ing.ing_weight) AS margem,
           COALESCE(SUM(r.qtd) FILTER (WHERE ing.ing_name ILIKE '%dough ball%'), 0) AS massa
    FROM item i
    JOIN receita r ON r.recipe_id = i.sku
    JOIN ingredient ing ON ing.ing_id = r.ing_id
    LEFT JOIN vendas v ON v.item_id = i.item_id
    GROUP BY i.item_id, i.sku, i.item_name, i.item_cat, i.item_price, v.vendido
),
fila AS (
    SELECT *, ROW_NUMBER() OVER (
        ORDER BY (massa > 0), margem / COALESCE(NULLIF(massa, 0), 1) DESC, item_id) AS ordem
    FROM produto
),
passo AS (
    SELECT 0::BIGINT AS ordem,
           (SELECT jsonb_object_agg(ing_id, disponivel) FROM estoque) AS saldo,
           0::NUMERIC AS produzir
    UNION ALL
    SELECT f.ordem, p.saldo || baixa.novo, cabe.n
    FROM passo p
    JOIN fila f ON f.ordem = p.ordem + 1
    CROSS JOIN LATERAL (
        SELECT LEAST(f.demanda, MIN(FLOOR((p.saldo ->> r.ing_id)::NUMERIC / r.qtd))) AS n
        FROM receita r WHERE r.recipe_id = f.sku
    ) cabe
    CROSS JOIN LATERAL (
        SELECT jsonb_object_agg(r.ing_id, (p.saldo ->> r.ing_id)::NUMERIC - cabe.n * r.qtd) AS novo
        FROM receita r WHERE r.recipe_id = f.sku
    ) baixa
),
capacidade AS (
    SELECT DISTINCT ON (f.item_id) f.item_id,
           FLOOR(e.disponivel::NUMERIC / r.qtd) AS unidades, e.ing_name
    FROM fila f
    JOIN receita r ON r.recipe_id = f.sku
    JOIN estoque e ON e.ing_id = r.ing_id
    ORDER BY f.item_id, FLOOR(e.disponivel::NUMERIC / r.qtd), e.ing_name
)
SELECT (SELECT MAX(created_at)::date FROM orders) AS data,
       f.item_name, f.item_cat,
       f.demanda AS demanda_diaria,
       p.produzir AS mix_sugerido,
       f.demanda - p.produzir AS nao_atendido,
       ROUND(f.margem * p.produzir, 2) AS margem_do_mix,
       c.unidades AS capacidade_unidades,
       c.ing_name AS ingrediente_limitante
FROM passo p
JOIN fila f ON f.ordem = p.ordem
JOIN capacidade c ON c.item_id = f.item_id
