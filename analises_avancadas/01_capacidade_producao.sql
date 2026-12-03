-- CAPACIDADE DE PRODUÇÃO: quantas unidades de cada item o estoque ainda permite,
-- e qual ingrediente limita. Grão final: 1 linha por item.
-- Atenção: cada linha supõe que TODO o ingrediente vai para aquele item. Não some.
WITH consumo AS (            -- quanto já foi usado de cada ingrediente
    SELECT ing_id, SUM(order_weight) AS consumido
    FROM stock1
    WHERE ing_id IS NOT NULL
    GROUP BY ing_id
),
saldo AS (                   -- estoque em peso/unidade menos o consumido
    SELECT
        ing.ing_id,
        ing.ing_name,
        -- GREATEST: estoque negativo (erro de dado) vira zero
        GREATEST(COALESCE(inv.quantity, 0) * ing.ing_weight - COALESCE(c.consumido, 0), 0) AS disponivel
    FROM ingredient ing
    LEFT JOIN inventory inv ON inv.item_id = ing.ing_id
    LEFT JOIN consumo c ON c.ing_id = ing.ing_id
),
receita AS (                 -- quanto 1 unidade do item usa de cada ingrediente
    SELECT recipe_id, ing_id, SUM(quantity) AS qtd
    FROM recipe
    GROUP BY recipe_id, ing_id
),
possivel AS (                -- por ingrediente: quantas unidades ele permite
    SELECT
        i.item_name,
        i.item_cat,
        s.ing_name,
        FLOOR(s.disponivel::NUMERIC / r.qtd) AS unidades,
        -- posição 1 = o ingrediente que permite MENOS unidades (o gargalo)
        ROW_NUMBER() OVER (
            PARTITION BY i.item_id
            ORDER BY FLOOR(s.disponivel::NUMERIC / r.qtd), s.ing_name
        ) AS posicao
    FROM item i
    JOIN receita r ON r.recipe_id = i.sku
    JOIN saldo s ON s.ing_id = r.ing_id
)
SELECT
    item_name,
    item_cat,
    unidades AS capacidade_unidades,
    ing_name AS ingrediente_limitante
FROM possivel
WHERE posicao = 1
ORDER BY capacidade_unidades, item_name;
