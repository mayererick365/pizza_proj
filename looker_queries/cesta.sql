-- Itens comprados juntos, por dia
WITH linhas AS (
    SELECT DISTINCT created_at::date AS data, order_id, item_id
    FROM orders
),
total AS (
    SELECT data, COUNT(DISTINCT order_id)::NUMERIC AS pedidos
    FROM linhas GROUP BY data
),
por_item AS (
    SELECT data, item_id, COUNT(DISTINCT order_id)::NUMERIC AS pedidos
    FROM linhas GROUP BY data, item_id
),
pares AS (
    SELECT a.data, a.item_id AS item_a, b.item_id AS item_b,
           COUNT(DISTINCT a.order_id)::NUMERIC AS pedidos_juntos
    FROM linhas a
    JOIN linhas b ON b.data = a.data AND b.order_id = a.order_id AND a.item_id < b.item_id
    GROUP BY a.data, a.item_id, b.item_id
)
SELECT p.data, ia.item_name AS item_name_a, ib.item_name AS item_name_b, p.pedidos_juntos,
       ROUND(p.pedidos_juntos / t.pedidos * 100, 2) AS suporte_pct,
       ROUND(p.pedidos_juntos / ca.pedidos * 100, 2) AS confianca_pct,
       ROUND((p.pedidos_juntos / ca.pedidos) / (cb.pedidos / t.pedidos), 2) AS lift
FROM pares p
JOIN total t ON t.data = p.data
JOIN por_item ca ON ca.data = p.data AND ca.item_id = p.item_a
JOIN por_item cb ON cb.data = p.data AND cb.item_id = p.item_b
JOIN item ia ON ia.item_id = p.item_a
JOIN item ib ON ib.item_id = p.item_b
