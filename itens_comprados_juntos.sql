--Análise de cesta de compras (regras de associação)
-- Mostra quais itens são comprados juntos, usando três medidas:

-- Suporte: em quantos % dos pedidos o par aparece.
-- Confiança: P(B | A), ou seja, de quem comprou A, quantos levaram B.
-- Lift: confiança ÷ P(B). Lift > 1 quer dizer que A e B saem juntos mais do que o acaso explicaria.

WITH total_pedidos AS (
    SELECT COUNT(DISTINCT order_id)::NUMERIC AS total_orders
    FROM orders
), -- descobre o total de pedidos
contagem_itens AS (
    SELECT -- descobre quantos itens tem por pedido
        item_id,
        COUNT(DISTINCT order_id)::NUMERIC AS pedidos_item
    FROM orders
    GROUP BY item_id
),
pares_coocorrencia AS (
    SELECT 
		i1.item_name AS item_name_a,
		i2.item_name AS item_name_b,
		o1.item_id AS item_a,
        o2.item_id AS item_b,
        COUNT(DISTINCT o1.order_id)::NUMERIC AS pedidos_juntos
    FROM orders o1
    INNER JOIN orders o2
        ON o1.order_id = o2.order_id
       AND o1.item_id < o2.item_id
	LEFT JOIN item i1 ON o1.item_id=i1.item_id
	LEFT JOIN item i2 ON o2.item_id=i2.item_id
    GROUP BY o1.item_id, o2.item_id, i1.item_name, i2.item_name
)
SELECT 
	p.item_name_a,
    p.item_name_b,
    p.pedidos_juntos,
    -- Suporte (% dos pedidos totais que contêm A e B)
    ROUND(((p.pedidos_juntos / NULLIF(t.total_orders, 0)) * 100.0), 2) AS suporte_pct,
    -- Confiança: P(B | A) = pedidos com A e B / pedidos com A
    ROUND(((p.pedidos_juntos / NULLIF(ca.pedidos_item, 0)) * 100.0), 2) AS confianca_pct,
    -- Lift: P(A e B) / (P(A) * P(B)) = confiança_decimal / suporte_B_decimal
    ROUND(
        (p.pedidos_juntos / NULLIF(ca.pedidos_item, 0)) /
        NULLIF((cb.pedidos_item / NULLIF(t.total_orders, 0)), 0),
        2
    ) AS lift
FROM pares_coocorrencia p
CROSS JOIN total_pedidos t
INNER JOIN contagem_itens ca ON p.item_a = ca.item_id
INNER JOIN contagem_itens cb ON p.item_b = cb.item_id
WHERE p.pedidos_juntos >= 2 -- ajuste mínimo de ocorrências para filtrar ruído
ORDER BY lift DESC, suporte_pct DESC