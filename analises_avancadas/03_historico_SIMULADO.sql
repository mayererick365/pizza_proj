-- !!! DADOS SIMULADOS !!!
-- Cria 180 dias FICTÍCIOS de vendas para exercitar previsão.
-- Ponto de partida: o único dia real (quantidade vendida por item).
-- Os padrões abaixo são PREMISSAS inventadas, não observações.
-- Não altera a tabela orders. Rode uma vez no SQL Editor (não vai no Looker).
DROP TABLE IF EXISTS vendas_simuladas;

CREATE TABLE vendas_simuladas AS
WITH base AS (               -- volume real por item no dia observado (quarta-feira)
    SELECT item_id, SUM(quantity) AS qtd_real
    FROM orders
    GROUP BY item_id
),
calendario AS (              -- 180 dias terminando em 10/08/2022
    SELECT d::DATE AS data, (d::DATE - DATE '2022-02-12') AS t
    FROM generate_series(DATE '2022-02-12', DATE '2022-08-10', INTERVAL '1 day') AS d
),
fatores AS (                 -- força de cada dia da semana (quarta = 1,00)
    SELECT * FROM (VALUES
        (1, 0.80), (2, 0.85), (3, 1.00), (4, 1.10),
        (5, 1.45), (6, 1.60), (7, 1.25)      -- 1 = segunda ... 7 = domingo
    ) AS f(dia_semana, fator)
)
SELECT
    c.data,
    b.item_id,
    ROUND(
        b.qtd_real
        * f.fator
        * (0.80 + 0.20 * c.t / 179.0)        -- tendência: cresce de 80% a 100%
        -- ruído entre 0,70 e 1,30. md5 gera o "acaso" de forma repetível
        * (0.70 + 0.60 * (('x' || SUBSTR(MD5(c.data::TEXT || b.item_id), 1, 8))::BIT(32)::BIGINT / 4294967295.0))
    )::INT AS quantidade
FROM base b
CROSS JOIN calendario c
JOIN fatores f ON f.dia_semana = EXTRACT(ISODOW FROM c.data);

-- no Supabase, impede acesso pela API pública; o dono da tabela continua lendo
ALTER TABLE vendas_simuladas ENABLE ROW LEVEL SECURITY;
