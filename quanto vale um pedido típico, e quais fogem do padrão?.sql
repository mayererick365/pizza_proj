-- =====================================================================
-- PERGUNTA: quanto vale um pedido típico, e quais fogem do padrão?
-- Caminho: linhas -> 1 linha por pedido -> grupos -> quartis -> resumo
--
-- Cada bloco "nome AS (...)" é uma CTE: uma tabela temporária que só
-- existe durante a consulta e pode ser usada pelos blocos seguintes.
-- =====================================================================

-- ---------- BLOCO 1: uma linha por pedido ----------
WITH pedidos AS (
    SELECT
        o.order_id,

        -- quantidade x preço = valor da linha; SUM junta as linhas do pedido
        SUM(o.quantity * i.item_price) AS valor,

        -- delivery é verdadeiro/falso; ::int transforma em 1/0
        -- para poder usar MIN e MAX
        CASE
            -- se até o MENOR valor é 1, todas as linhas são entrega
            WHEN MIN(o.delivery::int) = 1 THEN 'Entrega'
            -- se até o MAIOR valor é 0, todas as linhas são retirada
            WHEN MAX(o.delivery::int) = 0 THEN 'Retirada'
            -- sobrou: há 0 e 1 no mesmo pedido (dado inconsistente)
            ELSE 'Misto'
        END AS tipo

    FROM orders o
    -- orders não tem preço; busco em item pela chave item_id
    JOIN item i ON i.item_id = o.item_id
    -- "faça as contas acima separadamente para cada pedido"
    GROUP BY o.order_id
),

-- ---------- BLOCO 2: empilhar os grupos ----------
grupos AS (
    -- primeira cópia: cada pedido com o seu tipo
    SELECT tipo AS grupo, valor FROM pedidos

    -- UNION ALL cola um resultado embaixo do outro sem remover repetidos.
    -- (UNION sozinho apagaria pedidos de mesmo valor e erraria a conta)
    UNION ALL

    -- segunda cópia: todos os pedidos com o rótulo 'Todos'
    SELECT 'Todos', valor FROM pedidos
),

-- ---------- BLOCO 3: quartis ----------
-- Imagine os valores em fila, do menor ao maior:
--   Q1      = ponto que deixa 25% abaixo
--   mediana = ponto do meio (50%)
--   Q3      = ponto que deixa 75% abaixo
quartis AS (
    SELECT
        grupo,
        -- PERCENTILE_CONT calcula o ponto pedido; se cair entre dois
        -- pedidos, interpola um valor intermediário.
        -- WITHIN GROUP (ORDER BY ...) diz como montar a fila.
        PERCENTILE_CONT(0.25) WITHIN GROUP (ORDER BY valor) AS q1,
        PERCENTILE_CONT(0.50) WITHIN GROUP (ORDER BY valor) AS mediana,
        PERCENTILE_CONT(0.75) WITHIN GROUP (ORDER BY valor) AS q3
    FROM grupos
    GROUP BY grupo
)

-- ---------- BLOCO 4: o resumo ----------
SELECT
    g.grupo,

    COUNT(*) AS pedidos,                          -- linhas do grupo

    -- média: soma / quantidade. Um pedido enorme puxa para cima
    ROUND(AVG(g.valor), 2) AS media,

    -- mediana: não se move por causa de um pedido enorme
    ROUND(q.mediana::NUMERIC, 2) AS mediana,

    -- desvio padrão: o quanto os valores se afastam da média.
    -- _SAMP = trato os dados como AMOSTRA de um período maior
    ROUND(STDDEV_SAMP(g.valor), 2) AS desvio_padrao,

    -- ::NUMERIC porque ROUND com casas decimais exige esse tipo
    ROUND(q.q1::NUMERIC, 2) AS q1,
    ROUND(q.q3::NUMERIC, 2) AS q3,

    -- REGRA DE TUKEY
    --   (q3 - q1) = amplitude interquartil: onde estão os 50% do meio
    --   limite = q3 + 1,5 x essa amplitude
    ROUND((q.q3 + 1.5 * (q.q3 - q.q1))::NUMERIC, 2) AS limite_superior,

    -- FILTER conta só as linhas que atendem à condição
    COUNT(*) FILTER (
        WHERE g.valor > q.q3 + 1.5 * (q.q3 - q.q1)   -- alto demais
           OR g.valor < q.q1 - 1.5 * (q.q3 - q.q1)   -- baixo demais
    ) AS outliers

FROM grupos g
-- trago os quartis para cada linha do respectivo grupo
JOIN quartis q ON q.grupo = g.grupo
-- q1, mediana e q3 entram aqui porque aparecem no SELECT sem agregação
GROUP BY g.grupo, q.q1, q.mediana, q.q3
ORDER BY pedidos DESC;