-- Uma linha por pedido e grupo (a média e a mediana são calculadas no relatório)
WITH pedidos AS (
    SELECT o.order_id, MIN(o.created_at)::date AS data,
           SUM(o.quantity * i.item_price) AS valor,
           CASE WHEN MIN(o.delivery::int) = 1 THEN 'Entrega'
                WHEN MAX(o.delivery::int) = 0 THEN 'Retirada'
                ELSE 'Misto' END AS tipo
    FROM orders o
    JOIN item i ON i.item_id = o.item_id
    GROUP BY o.order_id
)
SELECT data, order_id, tipo AS grupo, valor FROM pedidos
UNION ALL
SELECT data, order_id, 'Todos', valor FROM pedidos
