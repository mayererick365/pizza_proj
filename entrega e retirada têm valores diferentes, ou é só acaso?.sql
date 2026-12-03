-- =====================================================================
-- PERGUNTA: entrega e retirada têm valores diferentes, ou é só acaso?
--
-- IDEIA: coloco todos os pedidos em uma fila única, do menor ao maior.
-- Se não houver diferença, entregas e retiradas ficam misturadas.
-- Se entregas forem maiores, elas se acumulam no fim da fila.
-- Como uso a POSIÇÃO, um pedido gigante é só "o último da fila".
-- =====================================================================

-- ---------- BLOCO 1: uma linha por pedido ----------
WITH pedidos AS (
    SELECT
        o.order_id,
        SUM(o.quantity * i.item_price) AS valor,
        MIN(o.delivery::int) AS min_d,   -- menor marca (0 ou 1)
        MAX(o.delivery::int) AS max_d    -- maior marca (0 ou 1)
    FROM orders o
    JOIN item i ON i.item_id = o.item_id
    GROUP BY o.order_id
),

-- ---------- BLOCO 2: só pedidos sem contradição ----------
puros AS (
    -- min = max significa que todas as linhas dizem a mesma coisa,
    -- então posso usar qualquer um dos dois como o tipo
    SELECT valor, min_d AS entrega      -- 1 = entrega, 0 = retirada
    FROM pedidos
    WHERE min_d = max_d
),

-- ---------- BLOCO 3: montar a fila ----------
ordenados AS (
    SELECT
        *,
        -- numera 1, 2, 3... seguindo o valor
        ROW_NUMBER() OVER (ORDER BY valor) AS posicao
    FROM puros
),

-- ---------- BLOCO 4: tratar empates ----------
-- Ex.: valores 16, 20, 20, 30 ocupam posições 1, 2, 3, 4.
-- Os dois 20 recebem (2+3)/2 = 2,5. Postos: 1, 2.5, 2.5, 4
postos AS (
    SELECT
        *,
        -- OVER (PARTITION BY valor) calcula dentro de cada grupo de
        -- mesmo valor, SEM juntar as linhas (diferente do GROUP BY)
        AVG(posicao) OVER (PARTITION BY valor) AS posto,
        COUNT(*)     OVER (PARTITION BY valor) AS empates
    FROM ordenados
),

-- ---------- BLOCO 5: somar ----------
soma AS (
    SELECT
        COUNT(*) FILTER (WHERE entrega = 1)::NUMERIC AS n1,  -- nº entregas
        COUNT(*) FILTER (WHERE entrega = 0)::NUMERIC AS n2,  -- nº retiradas
        COUNT(*)::NUMERIC AS n,                              -- total
        -- soma das posições ocupadas pelas entregas
        SUM(posto) FILTER (WHERE entrega = 1) AS soma_postos_entrega,
        -- ajuste para empates. Um grupo de t iguais tem t linhas,
        -- cada uma somando (t² - 1), o que totaliza t³ - t.
        -- Sem empate (t = 1) soma zero.
        SUM(empates * empates - 1)::NUMERIC AS correcao_empates
    FROM postos
),

-- ---------- BLOCO 6: estatística U ----------
teste AS (
    SELECT
        n1,
        n2,
        -- n1(n1+1)/2 é a menor soma possível (entregas nas primeiras
        -- posições). Tirando isso, U = em quantos pares
        -- (entrega, retirada) a entrega é maior; empate vale meio.
        soma_postos_entrega - n1 * (n1 + 1) / 2 AS u,
        -- quanto U costuma variar só por acaso
        SQRT(
            n1 * n2 / 12 * ((n + 1) - correcao_empates / (n * (n - 1)))
        ) AS desvio_u
    FROM soma
)

-- ---------- BLOCO 7: conclusão ----------
SELECT
    n1 AS pedidos_entrega,
    n2 AS pedidos_retirada,
    u,

    -- n1*n2/2 é o U esperado se não houvesse diferença.
    -- z = distância entre o observado e o esperado, medida em desvios.
    -- z positivo: entregas tendem a ser maiores. Negativo: menores.
    ROUND((u - n1 * n2 / 2) / desvio_u, 3) AS z,

    -- 1,96 é o corte para 5% de significância: se não houvesse
    -- diferença, um |z| maior que isso surgiria em só 5% das vezes.
    -- ABS ignora o sinal, pois a diferença pode ser para qualquer lado
    CASE
        WHEN ABS((u - n1 * n2 / 2) / desvio_u) > 1.96
            THEN 'Diferença significativa (5%)'
        ELSE 'Sem evidência de diferença'
    END AS conclusao

FROM teste;