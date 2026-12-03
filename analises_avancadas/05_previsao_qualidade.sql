-- QUALIDADE DA PREVISÃO: erro nos 28 dias que o modelo não viu (DADOS SIMULADOS).
-- MAE = erro médio em R$. MAPE = erro médio em %.
-- O modelo só vale a pena se errar menos que a referência ingênua.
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
,
comparacao AS (
    SELECT d.receita, p.previsto, p.ingenuo, p.desvio
    FROM previsoes p
    JOIN diario d ON d.data = p.data
    WHERE p.cenario = 'Teste'
)
SELECT 'Tendência + dia da semana' AS modelo,
       ROUND(AVG(ABS(receita - previsto)), 2) AS mae_reais,
       ROUND(AVG(ABS(receita - previsto) / receita) * 100, 2) AS mape_pct,
       ROUND(AVG((ABS(receita - previsto) <= 1.96 * desvio)::INT) * 100, 1) AS dentro_da_faixa_pct
FROM comparacao
UNION ALL
SELECT 'Ingênuo (repete a última semana)',
       ROUND(AVG(ABS(receita - ingenuo)), 2),
       ROUND(AVG(ABS(receita - ingenuo) / receita) * 100, 2),
       NULL
FROM comparacao;
