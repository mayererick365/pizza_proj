-- =====================================================================
-- ESTOQUE: curva ABC, dias de cobertura, ponto de reposição e lote econômico
-- Resultado: UMA LINHA POR INGREDIENTE
-- Raciocínio: quanto gastei -> o que pesa mais no custo -> quanto sobrou
--             -> quanto tempo dura -> quando e quanto comprar
-- =====================================================================

WITH
-- 1. PREMISSAS: valores que não existem no banco. São suposições.
--    Ficam juntos aqui para alterar em um só lugar.
premissas AS (
    SELECT
        2    AS prazo_entrega_dias,     -- dias entre pedir e receber
        1    AS seguranca_dias,         -- folga contra atraso ou pico de vendas
        30.0 AS custo_por_pedido,       -- R$ fixos a cada compra (frete, tempo)
        0.20 AS taxa_armazenagem_anual  -- custo de guardar, em % do preço por ano
),

-- 2. PERÍODO: quantos dias de venda existem, para achar a média diária.
--    Hoje é 1 dia; com mais dados, a conta se ajusta sozinha.
periodo AS (
    SELECT COUNT(DISTINCT created_at::date) AS dias
    FROM orders
),

-- 3. CONSUMO: a stock1 tem uma linha por item x ingrediente.
--    O mesmo ingrediente aparece em várias pizzas, então somo por ingrediente.
consumo AS (
    SELECT
        ing_id,
        SUM(order_weight)    AS peso_consumido,   -- quanto saiu da cozinha
        SUM(ingredient_cost) AS custo_consumido   -- quanto isso vale em R$
    FROM stock1
    WHERE ing_id IS NOT NULL
    GROUP BY ing_id
),

-- 4. BASE: junto o consumo ao cadastro do ingrediente e ao estoque.
base AS (
    SELECT
        ing.ing_id,
        ing.ing_name,
        ing.ing_price,                -- preço de 1 embalagem
        ing.ing_weight,               -- peso de 1 embalagem
        c.custo_consumido,
        -- ::NUMERIC evita divisão inteira, que cortaria as casas decimais
        c.peso_consumido::NUMERIC / p.dias AS consumo_diario,
        -- inventory.quantity conta EMBALAGENS; o consumo está em PESO.
        -- Converto o estoque para peso antes de subtrair.
        -- COALESCE: sem registro no estoque vale zero.
        COALESCE(inv.quantity, 0) * ing.ing_weight - c.peso_consumido AS peso_restante,
		ing.ing_meas
    FROM consumo c
    JOIN ingredient ing ON ing.ing_id = c.ing_id
    LEFT JOIN inventory inv ON inv.item_id = c.ing_id  -- item_id aqui é o ing_id
    CROSS JOIN periodo p                               -- 1 linha, vale para todos
),

-- 5. CURVA ABC (Pareto): ordeno do mais caro ao mais barato e vou acumulando.
--    A ideia: poucos ingredientes concentram a maior parte do custo.
acumulado AS (
    SELECT
        *,
        -- soma corrida dividida pelo total = % acumulado até esta linha
        -- (ing_id no ORDER BY desempata custos iguais)
        SUM(custo_consumido) OVER (ORDER BY custo_consumido DESC, ing_id)
            / SUM(custo_consumido) OVER () AS pct_acumulado,
        -- participação deste ingrediente sozinho
        custo_consumido / SUM(custo_consumido) OVER () AS pct_custo
    FROM base
)

-- 6. DECISÕES
SELECT
    a.ing_name,
    ROUND(a.custo_consumido::NUMERIC, 2)       AS custo_consumido,
    ROUND((a.pct_acumulado)::NUMERIC, 2) AS pct_acumulado,

    -- Classe: olho o acumulado ANTES deste item (acumulado - o próprio),
    -- para o item que cruza os 80% ainda entrar na classe A.
    -- A = controlar de perto | B = atenção média | C = controle simples
    CASE
        WHEN a.pct_acumulado - a.pct_custo < 0.80 THEN 'A'
        WHEN a.pct_acumulado - a.pct_custo < 0.95 THEN 'B'
        ELSE 'C'
    END AS classe_abc,

    ROUND(a.consumo_diario, 0) AS consumo_diario,
    a.peso_restante,

    -- Dias de cobertura: o que sobrou / o que gasto por dia.
    -- NULLIF evita erro de divisão por zero.
    ROUND(a.peso_restante / NULLIF(a.consumo_diario, 0), 1) AS dias_cobertura,

    -- Ponto de reposição: QUANDO comprar.
    -- Preciso ter o bastante para o prazo de entrega mais a folga.
    ROUND(a.consumo_diario * (pr.prazo_entrega_dias + pr.seguranca_dias), 0) AS ponto_reposicao,

    -- A ordem importa: primeiro separo o dado impossível (estoque negativo),
    -- senão ele seria tratado como um simples "Repor".
    CASE
        WHEN a.peso_restante < 0 THEN 'Verificar dado'
        WHEN a.peso_restante <= a.consumo_diario * (pr.prazo_entrega_dias + pr.seguranca_dias) THEN 'Repor'
        ELSE 'OK'
    END AS situacao,

    -- Lote econômico: QUANTO comprar. EOQ = raiz(2 * D * S / H)
    --   D = demanda anual em embalagens (consumo diário * 365 / peso da embalagem)
    --   S = custo de fazer um pedido
    --   H = custo de guardar 1 embalagem por ano
    -- Comprar muito pouco gera muitos pedidos; comprar demais custa para guardar.
    -- A fórmula busca o equilíbrio. CEIL arredonda para embalagens inteiras.
    CEIL(SQRT(
        2 * (a.consumo_diario * 365 / a.ing_weight) * pr.custo_por_pedido
        / (a.ing_price * pr.taxa_armazenagem_anual)
    )) AS lote_economico_embalagens,
	 a.ing_meas AS unidade_medida

FROM acumulado a
CROSS JOIN premissas pr
ORDER BY a.custo_consumido DESC;