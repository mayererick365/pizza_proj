-- PREVISÃO DE RECEITA (tendência + dia da semana) sobre DADOS SIMULADOS.
-- Requer 03_historico_SIMULADO.sql. Grão: 1 linha por data e série.
WITH diario AS (             -- receita por dia
    SELECT v.data, SUM(v.quantidade * i.item_price)::NUMERIC AS receita
    FROM vendas_simuladas v
    JOIN item i ON i.item_id = v.item_id
    GROUP BY v.data
),
serie AS (                   -- t = número sequencial do dia
    SELECT data, receita,
           (data - MIN(data) OVER ())::INT AS t,
           EXTRACT(ISODOW FROM data)::INT AS dia_semana,
           MAX(data) OVER () AS ultima_data
    FROM diario
),
cenarios AS (                -- 'Teste' esconde os últimos 28 dias; 'Previsão' usa tudo
    SELECT 'Teste' AS cenario, MAX(data) - 28 AS corte, 28 AS horizonte FROM diario
    UNION ALL
    SELECT 'Previsão', MAX(data), 14 FROM diario
),
tendencia AS (               -- passo 1: reta (regressão linear) sobre o treino
    SELECT c.cenario, c.corte, c.horizonte,
           REGR_SLOPE(s.receita, s.t)::NUMERIC AS inclinacao,
           REGR_INTERCEPT(s.receita, s.t)::NUMERIC AS intercepto
    FROM cenarios c
    JOIN serie s ON s.data <= c.corte
    GROUP BY c.cenario, c.corte, c.horizonte
),
sazonal AS (                 -- passo 2: quanto cada dia da semana foge da reta
    SELECT m.cenario, s.dia_semana,
           AVG(s.receita / (m.intercepto + m.inclinacao * s.t)) AS fator
    FROM tendencia m
    JOIN serie s ON s.data <= m.corte
    GROUP BY m.cenario, s.dia_semana
),
erro AS (                    -- passo 3: quanto o modelo erra no treino
    SELECT m.cenario,
           STDDEV_SAMP(s.receita - (m.intercepto + m.inclinacao * s.t) * z.fator) AS desvio
    FROM tendencia m
    JOIN serie s ON s.data <= m.corte
    JOIN sazonal z ON z.cenario = m.cenario AND z.dia_semana = s.dia_semana
    GROUP BY m.cenario
),
previsoes AS (               -- passo 4: reta x fator do dia
    SELECT m.cenario,
           m.corte + h AS data,
           (m.intercepto + m.inclinacao * (m.corte + h - ini.inicio))
               * z.fator AS previsto,
           e.desvio,
           -- referência ingênua: repetir a última semana do treino
           b.receita AS ingenuo
    FROM tendencia m
    CROSS JOIN LATERAL GENERATE_SERIES(1, m.horizonte) AS h
    CROSS JOIN (SELECT MIN(data) AS inicio FROM diario) ini
    JOIN sazonal z ON z.cenario = m.cenario
                  AND z.dia_semana = EXTRACT(ISODOW FROM m.corte + h)
    JOIN erro e ON e.cenario = m.cenario
    JOIN diario b ON b.data = m.corte - 6 + ((h - 1) % 7)
)
SELECT data, 'Histórico' AS serie, ROUND(receita, 2) AS receita_real,
       NULL::NUMERIC AS receita_prevista,
       NULL::NUMERIC AS limite_inferior,
       NULL::NUMERIC AS limite_superior
FROM diario
UNION ALL
SELECT data, cenario, NULL::NUMERIC,
       ROUND(previsto, 2),
       ROUND(previsto - 1.96 * desvio, 2),   -- faixa aproximada de 95%
       ROUND(previsto + 1.96 * desvio, 2)
FROM previsoes
ORDER BY data, serie;
