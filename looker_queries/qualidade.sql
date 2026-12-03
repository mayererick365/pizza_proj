-- DADOS SIMULADOS: erro da previsao
WITH base AS (
    SELECT item_id, SUM(quantity) AS qtd_real
    FROM orders
    GROUP BY item_id
),
calendario AS (
    SELECT d::DATE AS data, (d::DATE - DATE '2022-02-12') AS t
    FROM generate_series(DATE '2022-02-12', DATE '2022-08-10', INTERVAL '1 day') AS d
),
fatores AS (
    SELECT * FROM (VALUES
        (1, 0.80), (2, 0.85), (3, 1.00), (4, 1.10),
        (5, 1.45), (6, 1.60), (7, 1.25)
    ) AS f(dia_semana, fator)
),
vendas_simuladas AS (
SELECT
    c.data,
    b.item_id,
    ROUND(
        b.qtd_real
        * f.fator
        * (0.80 + 0.20 * c.t / 179.0)

        * (0.70 + 0.60 * (('x' || SUBSTR(MD5(c.data::TEXT || b.item_id), 1, 8))::BIT(32)::BIGINT / 4294967295.0))
    )::INT AS quantidade
FROM base b
CROSS JOIN calendario c
JOIN fatores f ON f.dia_semana = EXTRACT(ISODOW FROM c.data)
),
diario AS (
    SELECT v.data, SUM(v.quantidade * i.item_price)::NUMERIC AS receita
    FROM vendas_simuladas v
    JOIN item i ON i.item_id = v.item_id
    GROUP BY v.data
),
serie AS (
    SELECT data, receita,
           (data - MIN(data) OVER ())::INT AS t,
           EXTRACT(ISODOW FROM data)::INT AS dia_semana,
           MAX(data) OVER () AS ultima_data
    FROM diario
),
cenarios AS (
    SELECT 'Teste' AS cenario, MAX(data) - 28 AS corte, 28 AS horizonte FROM diario
    UNION ALL
    SELECT 'Previsão', MAX(data), 14 FROM diario
),
tendencia AS (
    SELECT c.cenario, c.corte, c.horizonte,
           REGR_SLOPE(s.receita, s.t)::NUMERIC AS inclinacao,
           REGR_INTERCEPT(s.receita, s.t)::NUMERIC AS intercepto
    FROM cenarios c
    JOIN serie s ON s.data <= c.corte
    GROUP BY c.cenario, c.corte, c.horizonte
),
sazonal AS (
    SELECT m.cenario, s.dia_semana,
           AVG(s.receita / (m.intercepto + m.inclinacao * s.t)) AS fator
    FROM tendencia m
    JOIN serie s ON s.data <= m.corte
    GROUP BY m.cenario, s.dia_semana
),
erro AS (
    SELECT m.cenario,
           STDDEV_SAMP(s.receita - (m.intercepto + m.inclinacao * s.t) * z.fator) AS desvio
    FROM tendencia m
    JOIN serie s ON s.data <= m.corte
    JOIN sazonal z ON z.cenario = m.cenario AND z.dia_semana = s.dia_semana
    GROUP BY m.cenario
),
previsoes AS (
    SELECT m.cenario,
           m.corte + h AS data,
           (m.intercepto + m.inclinacao * (m.corte + h - ini.inicio))
               * z.fator AS previsto,
           e.desvio,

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
FROM comparacao
