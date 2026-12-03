-- total weight ordered
-- inventory amount
-- inventory remaining per ingredient
SELECT
	s2.ing_name,
	s2.ordered_weight,
	ing.ing_weight*inv.quantity AS total_inv_weight,
	(ing.ing_weight*inv.quantity) - inv.quantity AS inventory_remaining
FROM (SELECT 
	SUM(order_weight) AS ordered_weight, -- total weight ordered
	ing_name,
	ing_id
FROM 
	stock1
GROUP BY ing_name, ing_id) s2

LEFT JOIN inventory inv ON inv.item_id = s2.ing_id
LEFT JOIN ingredient ing ON ing.ing_id = s2.ing_id -- inventory amount