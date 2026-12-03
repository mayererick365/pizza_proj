-- essa view esta a nivel de ingrediente. entao ela vai trazer varios orders pois esta ordenada pelos ingredientes
CREATE OR REPLACE VIEW stock1 AS
	SELECT
	s1.item_name,
	s1.ing_id,
	s1.ing_name,
	s1.ing_weight,
	s1.ing_price,
	s1.recipe_quantity,
	s1.order_quantity,
	s1.order_quantity*s1.recipe_quantity AS order_weight, -- isso e a quantidade de ingredientes que eu vou precisar para atender a demanda de pedidos, ou seja, se eu vender 10 pizzas de calabresa, e cada pizza precisa de 100g de calabresa, vai me retornar 1000g
	s1.ing_price/s1.ing_weight AS unit_cost, -- quanto custa 1g do ingrediente, ou seja, se eu comprar 1kg de calabresa por R$20,00, vai me retornar R$0,02 na tabela recipe a quantiti pode ser  1,4567g por isso eu preciso ter isso definido, para que eu possa multiplicar a quantidade de ingredientes que eu vou precisar para atender a demanda de pedidos pelo custo unitario do ingrediente e assim saber quanto vai me custar atender a demanda de pedidos
	(s1.order_quantity*s1.recipe_quantity)*(s1.ing_price/s1.ing_weight) AS ingredient_cost -- quanto custa atender a demanda de pedidos, ou seja, se eu vender 10 pizzas de calabresa, e cada pizza precisa de 100g de calabresa, e o custo unitario da calabresa é R$0,02, vai me retornar R$20,00
	FROM (SELECT --aqui dentro deu praticamente criei uma estrutura de tabela conectando tudo oq eu precisava para de fato começar a responder a pergunta
		o.item_id,
		i.sku,
		i.item_name,
		r.ing_id,
		r.quantity AS recipe_quantity,
		ing.ing_name,
		ing.ing_weight,
		ing.ing_price,
		SUM(o.quantity) AS order_quantity -- isso e a quantidade de itens somados por pedido, ou seja, se eu vender 10 pizzas de calabresa, vai me retornar 10, e se eu vender 5 pizzas de calabresa e 5 de frango, vai me retornar 10 tambem
	
	FROM 
		orders o
		LEFT JOIN item i ON o.item_id=i.item_id
		LEFT JOIN recipe r ON i.sku=recipe_id
		LEFT JOIN ingredient ing ON ing.ing_id=r.ing_id
	GROUP BY i.item_name, o.item_id, i.sku, r.ing_id, r.quantity, ing.ing_name, ing,ing_weight, ing.ing_price) s1
