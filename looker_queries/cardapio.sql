-- Menu Engineering por dia (margem em R$)
WITH custo AS (
    SELECT item_name, SUM(unit_cost * recipe_quantity) AS custo_unitario
    FROM stock1
    GROUP BY item_name
),
vendas AS (
    SELECT o.created_at::date AS data, i.item_name, i.item_price, SUM(o.quantity) AS order_quantity
    FROM orders o
    JOIN item i ON i.item_id = o.item_id
    WHERE i.item_cat = 'Pizza'
    GROUP BY 1, 2, 3
),
base AS (
    SELECT v.data, v.order_quantity, v.item_name, c.custo_unitario,
           v.item_price - c.custo_unitario AS margem_contribuicao,
           (v.item_price - c.custo_unitario) / v.item_price AS percentual_contribuicao
    FROM vendas v
    JOIN custo c ON c.item_name = v.item_name
),
medias AS (
    SELECT *,
           AVG(order_quantity) OVER (PARTITION BY data) AS media_qtd,
           AVG(margem_contribuicao) OVER (PARTITION BY data) AS media_margem
    FROM base
)
SELECT data, order_quantity, item_name, custo_unitario, margem_contribuicao, percentual_contribuicao,
       CASE
           WHEN order_quantity >= media_qtd AND margem_contribuicao >= media_margem THEN '⭐'
           WHEN order_quantity >= media_qtd THEN '🐴'
           WHEN margem_contribuicao >= media_margem THEN '❓'
           ELSE '🐶'
       END AS classificacao,
       margem_contribuicao * order_quantity AS margem_total
FROM medias
