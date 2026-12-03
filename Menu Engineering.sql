-- Menu Engineering: margem × popularidade (minha primeira escolha)
-- Você já tem o custo dos ingredientes por pizza na view stock1 e o preço de venda em item. Cruzando os dois, dá para calcular:

-- Margem de contribuição por item: preço − custo dos ingredientes, em R$ e em %.
-- Matriz de Menu Engineering: cada item vai para um quadrante pela popularidade e pela margem:
-- ⭐ Estrela: vende muito e tem margem alta.
-- 🐴 Cavalo de carga: vende muito e tem margem baixa.
-- ❓ Enigma: vende pouco e tem margem alta.
-- 🐶 Cão: vende pouco e tem margem baixa.

WITH base AS (
	SELECT
	order_quantity,
	stock1.item_name,
	SUM(unit_cost*recipe_quantity) AS custo_unitario,
	i.item_price - (SUM(unit_cost*recipe_quantity)) AS margem_contribuicao,
	((i.item_price - (SUM(unit_cost*recipe_quantity)))/ i.item_price)*100 AS percentual_contribuicao
FROM stock1 
LEFT JOIN item i ON stock1.item_name=i.item_name
WHERE i.item_cat = 'Pizza'
GROUP BY stock1.item_name, i.item_price, order_quantity
),

medias_AVG AS (
	SELECT 
			*,
			AVG(order_quantity) OVER () AS AVG_order_quantity,
			AVG(percentual_contribuicao) OVER () AS AVG_percentual_contribuicao
	FROM base
)

SELECT
	order_quantity,
	item_name,
	custo_unitario,
	margem_contribuicao,
	percentual_contribuicao,
	CASE
		WHEN order_quantity > AVG_order_quantity AND percentual_contribuicao > AVG_percentual_contribuicao THEN '⭐'
		WHEN order_quantity > AVG_order_quantity AND percentual_contribuicao < AVG_percentual_contribuicao THEN '🐴' 
		WHEN order_quantity < AVG_order_quantity AND percentual_contribuicao > AVG_percentual_contribuicao THEN '❓'
		WHEN order_quantity < AVG_order_quantity AND percentual_contribuicao < AVG_percentual_contribuicao THEN '🐶'
		ELSE 'isentao'
	END AS CLassificacao
FROM medias_AVG;
