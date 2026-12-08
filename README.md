# 🍕 Projeto Pizza: da modelagem do banco ao dashboard

Projeto de estudo em análise de dados sobre uma pizzaria: modelagem do banco, consultas SQL, publicação na nuvem e dashboards de negócio.

**Stack:** PostgreSQL · SQL · Supabase · Looker Studio (Data Studio)

**Dashboard:** [abrir o relatório](https://datastudio.google.com/reporting/a133c829-f734-409b-9321-3c19d05bf5db)

## Resumo para recrutadores

Este projeto simula a análise de uma pizzaria, do banco de dados ao painel de gestão. Os dados são de estudo.

- **O problema:** entender o que vende, o que dá margem, o que precisa ser reposto no estoque e se a equipe acompanha a demanda.
- **A solução:** um banco PostgreSQL na nuvem (Supabase), consultas SQL e um dashboard de cinco páginas no Looker Studio.
- **Meu papel:** modelagem, primeiras consultas, publicação na nuvem e primeira versão do dashboard foram feitas no meu estudo. As análises avançadas tiveram apoio de IA ([detalhes](#2-como-o-projeto-foi-desenvolvido)).

**▶ [Abrir o dashboard no Looker Studio](https://datastudio.google.com/reporting/a133c829-f734-409b-9321-3c19d05bf5db)**

![Página de vendas do dashboard](prints/1-vendas.jpg)

---

## Sumário

1. [Objetivo](#1-objetivo)
2. [Como o projeto foi desenvolvido](#2-como-o-projeto-foi-desenvolvido)
3. [Modelagem do banco](#3-modelagem-do-banco)
4. [Das perguntas aos dados](#4-das-perguntas-aos-dados)
5. [Consultas e views](#5-consultas-e-views)
6. [Nuvem e conexão com o dashboard](#6-nuvem-e-conexão-com-o-dashboard)
7. [Dashboards](#7-dashboards)
8. [Limitações e próximos passos](#8-limitações-e-próximos-passos)
9. [O que aprendi](#9-o-que-aprendi)

---

## 1. Objetivo

Meu objetivo foi **aprender na prática**, aplicando conhecimentos básicos em um problema com começo, meio e fim:

- aprender **SQL** de verdade, e ter um primeiro contato com **Python**;
- conhecer ferramentas de dashboard, como **Looker Studio** e Power BI;
- entender como funcionam a **organização e a manipulação de dados**;
- entender que **tipo de pergunta** um negócio faz e como organizar os dados para respondê-la.

> **Transparência:** meu entendimento deste projeto **não é 100% completo**. Uma parte eu construí estudando e outra foi feita com inteligência artificial. A próxima seção mostra qual é qual.

---

## 2. Como o projeto foi desenvolvido

O projeto teve duas fases. Os percentuais e os tempos são estimativas minhas.

| | Fase 1: aprendizado | Fase 2: aceleração com IA |
|---|---|---|
| **Parte do projeto** | 20% a 30% | 70% a 80% |
| **Tempo** | cerca de 3 dias, ~8 h por dia | cerca de 2 horas |
| **Como trabalhei** | Estudando e tentando implementar | Direcionando a IA e acompanhando as entregas |
| **Foco** | Entender a base e a arquitetura | Chegar a um resultado completo |

### Quem fez o quê

| Etapa | Como foi feito |
|---|---|
| Modelagem do banco | Meu estudo |
| Views de consumo, estoque e equipe; consulta de pedidos | Meu estudo |
| Publicação no Supabase e conexão com o Looker Studio | Meu estudo |
| Primeira versão do dashboard (3 páginas) | Meu estudo |
| Menu Engineering | Escrita por mim, com a IA como professora |
| Eficiência da equipe, curva ABC, ticket médio, teste entrega × retirada | Com IA |
| Cesta de compras, capacidade de produção, mix sugerido e previsão | Com IA |
| Reorganização do dashboard, novos gráficos e filtro de data | Com IA |
| Redação deste documento | Com IA, a partir do meu relato |

### Por que usei IA

Quando cheguei às partes mais difíceis, entendi que elas pediam muito mais experiência do que eu tinha. Insistir sozinho não fazia tanto sentido naquele momento: é algo que a constância e a prática vão me ensinar.

A comparação mostra o ponto principal: mesmo sem dominar todo o ferramental de código, e às vezes a regra de negócio, **entender a base e a arquitetura** me permitiu usar a IA para acelerar e entregar o trabalho.

---

## 3. Modelagem do banco

Usei o Quick DB para desenhar as tabelas e os relacionamentos antes de escrever qualquer SQL.

![Desenho do esquema de tabelas](img_db.png)

### Visão geral

| Grupo | Tabelas | Para que servem |
|---|---|---|
| Vendas | `orders`, `item`, `customers`, `address` | O que foi pedido, por quem e para onde |
| Estoque | `recipe`, `ingredient`, `inventory` | O que cada item consome e quanto há guardado |
| Equipe | `staff`, `shift`, `rota` | Quem trabalha, quando e quanto custa |

Os dados de cada tabela estão nos arquivos CSV da pasta.

### 3.1 Vendas

#### `orders`: os pedidos

Um pedido pode ter vários itens, então o mesmo `order_id` se repete em várias linhas. Cada cliente pode fazer vários pedidos ao longo do tempo.

| Campo | Descrição |
|---|---|
| `row_id` | Identificador único da linha |
| `order_id` | Identificador do pedido |
| `created_at` | Data e hora do pedido |
| `item_id` | Item pedido (liga com `item`) |
| `quantity` | Quantidade do item |
| `cust_id` | Cliente (liga com `customers`) |
| `delivery` | Indica se foi entrega |
| `add_id` | Endereço (liga com `address`) |

> **Ideia de evolução:** um campo `status` permitiria comparar pedidos feitos, pagos e entregues.

#### `item`: o cardápio

| Campo | Descrição |
|---|---|
| `item_id` | Identificador do item |
| `sku` | Código interno que liga o item à receita |
| `item_name` | Nome no cardápio |
| `item_cat` | Categoria (pizza, bebida, sobremesa etc.) |
| `item_size` | Tamanho |
| `item_price` | Preço de venda |

#### `customers`: os clientes

| Campo | Descrição |
|---|---|
| `cust_id` | Identificador do cliente |
| `cust_firstname` | Nome |
| `cust_lastname` | Sobrenome |

> **Ideia de evolução:** incluir e-mail e telefone.

#### `address`: os endereços de entrega

O endereço se liga ao pedido, e não diretamente ao cliente. Assim, um cliente pode usar vários endereços e várias pessoas podem pedir para o mesmo endereço. A tabela também serve para mapear as entregas.

| Campo | Descrição |
|---|---|
| `add_id` | Identificador do endereço |
| `delivery_address1` | Endereço |
| `delivery_address2` | Complemento (opcional) |
| `delivery_city` | Cidade |
| `delivery_zipcode` | Código postal |

### 3.2 Estoque

O estoque é controlado por três tabelas, conectadas pelo identificador do ingrediente.

#### `recipe`: as receitas

| Campo | Descrição |
|---|---|
| `row_id` | Identificador único da linha |
| `recipe_id` | Liga com o `sku` do item |
| `ing_id` | Liga com `ingredient` |
| `quantity` | Quanto do ingrediente a receita usa, em gramas ou unidades |

#### `ingredient`: o cadastro de ingredientes

Lista os ingredientes e suas embalagens. Não diz quanto há em estoque.

| Campo | Descrição |
|---|---|
| `ing_id` | Identificador do ingrediente |
| `ing_name` | Nome |
| `ing_weight` | Peso ou quantidade de **uma embalagem** |
| `ing_meas` | Unidade de medida |
| `ing_price` | Preço de **uma embalagem** |

#### `inventory`: o que há guardado

| Campo | Descrição |
|---|---|
| `inv_id` | Identificador único |
| `item_id` | Liga com `ingredient.ing_id` (apesar do nome) |
| `quantity` | Número de embalagens em estoque |

**Como o custo é calculado:**

```
custo do ingrediente na receita = recipe.quantity × (ing_price ÷ ing_weight)
```

### 3.3 Equipe

| Tabela | Campos | Descrição |
|---|---|---|
| `staff` | `staff_id`, `first_name`, `last_name`, `position`, `hourly_rate` | Funcionários, cargo e valor da hora |
| `shift` | `shift_id`, `day_of_week`, `start_time`, `end_time` | Turnos |
| `rota` | `row_id`, `rota_id`, `date`, `shift_id`, `staff_id` | Escala: quem faz qual turno em cada data |

---

## 4. Das perguntas aos dados

O que mais busquei entender foi como sair de uma pergunta de negócio e chegar aos dados que a respondem.

| Pergunta | Tabelas | Nível de detalhe do resultado |
|---|---|---|
| Quanto vendemos, o quê e quando? | `orders`, `item`, `address` | Item de cada pedido |
| Quanto custa produzir cada pizza? | `item`, `recipe`, `ingredient` | Item |
| Quais itens vendem muito e dão boa margem? | consumo por item + `item` | Item |
| O que precisa ser reposto? | consumo + `ingredient`, `inventory` | Ingrediente |
| A equipe está bem distribuída ao longo do dia? | `rota`, `shift`, `staff`, `orders` | Hora |
| O que é comprado junto? | `orders`, `item` | Par de itens |

---

## 5. Consultas e views

### 5.1 Base do dashboard

| Tema | Arquivo | O que faz |
|---|---|---|
| Pedidos | [DASHBOARD1.sql](DASHBOARD1.sql) | Junta `orders`, `item` e `address` em uma tabela pronta para análise |
| Consumo (view `stock1`) | [CRIATE VIEW.sql](CRIATE%20VIEW.sql) | Quantidade e custo de ingredientes por item vendido |
| Estoque | [view_inventario.sql](view_inventario.sql) | Cruza o total consumido com o inventário |
| Equipe | [view_funcionarios.sql](view_funcionarios.sql) | Horas e custo por funcionário e turno |

A lógica do estoque foi construída em etapas:

```
pedidos + receitas → consumo por item → total por ingrediente → consumo × estoque
```

### 5.2 Análises

| Análise | Pergunta | Arquivo |
|---|---|---|
| Menu Engineering | Quais itens combinam popularidade e margem? | [Menu Engineering.sql](Menu%20Engineering.sql) |
| Curva ABC e reposição | Onde está o custo e quando comprar? | [ESTOQUE- curva ABC.sql](ESTOQUE-%20curva%20ABC.sql) |
| Eficiência da equipe | A escala acompanha a demanda? | [Eficiência da equipe](Efici%C3%AAncia%20da%20equipe-%20oferta%20%C3%97%20demanda%20por%20hora.sql) |
| Cesta de compras | O que sai junto no mesmo pedido? | [itens_comprados_juntos.sql](itens_comprados_juntos.sql) |
| Ticket médio | Quanto vale um pedido típico? | [consulta](quanto%20vale%20um%20pedido%20t%C3%ADpico%2C%20e%20quais%20fogem%20do%20padr%C3%A3o%3F.sql) |
| Entrega × retirada | A diferença de valor é real ou acaso? (Mann-Whitney) | [consulta](entrega%20e%20retirada%20t%C3%AAm%20valores%20diferentes%2C%20ou%20%C3%A9%20s%C3%B3%20acaso%3F.sql) |
| Análises avançadas | Capacidade, sensibilidade de preço, previsão e compras | [analises_avancadas/](analises_avancadas/) |

As versões usadas no dashboard, adaptadas para o filtro de data, estão em [looker_queries/](looker_queries/).

---

## 6. Nuvem e conexão com o dashboard

1. **Supabase:** o banco PostgreSQL foi publicado na nuvem, sem depender da minha máquina.
2. **Looker Studio:** conectado pelo conector PostgreSQL, usando **consultas personalizadas**.
3. **Atualização:** o relatório busca os dados no banco pelas consultas SQL, respeitando o cache da ferramenta (nas fontes conferidas, 12 horas).

```
CSV → PostgreSQL (Supabase) → consultas SQL → Looker Studio
```

---

## 7. Dashboards

O relatório tem cinco páginas, todas com filtro de data.

| Página | O que mostra |
|---|---|
| **Vendas** | Pedidos, faturamento, itens, categorias, horários, entrega × retirada, mapa, custo dos insumos e da mão de obra sobre as vendas |
| **Cardápio** | Menu Engineering, margem total por item e pares comprados juntos |
| **Estoque** | Custo dos ingredientes, itens a repor, capacidade de produção e mix sugerido |
| **Equipe** | Custo e horas da equipe, pessoas escaladas × pedidos por hora |
| **Previsão (simulada)** | Previsão de receita e comparação com um modelo simples |

### Prints do dashboard

#### Vendas

![Vendas](prints/1-vendas.jpg)

![Vendas](prints/1-vendas-detalhes.jpg)

#### Cardápio

![Cardápio](prints/2-cardapio.jpg)

![Cardápio](prints/2-cardapio-margem.jpg)

#### Estoque

![Estoque](prints/3-estoque.jpg)

![Estoque](prints/3-estoque-capacidade.jpg)

#### Equipe

![Equipe](prints/4-equipe.jpg)

![Equipe](prints/4-equipe-escala.jpg)

#### Previsão (simulada)

![Previsão (simulada)](prints/5-previsao.jpg)

### Principais números (dia 10/08/2022)

| Indicador | Resultado |
|---|---|
| Pedidos | 58 |
| Vendas | R$ 5,97 mil |
| Itens vendidos | 626 |
| Custo dos insumos | R$ 1.008,49 (16,9% das vendas) |
| Custo da equipe | R$ 575,88 (9,65% das vendas) |
| Horas trabalhadas | 34 |

### Previsão: atenção

> ⚠️ **A previsão usa dados simulados.** Há apenas um dia de vendas reais, então foram gerados 180 dias fictícios para exercitar o método. Os resultados **não dizem nada sobre o negócio**.

| Modelo (teste em 28 dias simulados) | Erro médio | Erro médio (%) |
|---|---|---|
| Tendência + dia da semana | R$ 252,70 | 3,66% |
| Repetir a última semana | R$ 409,29 | 5,85% |

---

## 8. Limitações e próximos passos

**Limitações**

- Os dados são de estudo e há apenas **um dia de vendas**, pouco para tirar conclusões.
- A reposição de estoque usa **premissas** que não vêm do banco (prazo de entrega, margem de segurança, custos de pedido e armazenagem).
- Parte dos dados de estoque é inconsistente: há ingrediente com saldo negativo, marcado como "Verificar dado".
- A view original [view_inventario.sql](view_inventario.sql) calcula o saldo de forma incorreta (subtrai o número de embalagens, e não o peso consumido). A análise de curva ABC e o dashboard de estoque usam a fórmula corrigida.
- O mix de produção sugerido é uma aproximação, não a solução ótima.
- Os textos de conclusão do dashboard são fixos e não acompanham o filtro de data.

**Próximos passos**

- Estudar as consultas feitas com IA até conseguir explicá-las e reescrevê-las.
- Corrigir a view de estoque.
- Coletar ou gerar um histórico maior, com a origem bem identificada.
- Praticar Python, que não entrou na versão final do projeto.

---

## 9. O que aprendi

- Modelar um banco relacional antes de escrever consultas.
- Definir o nível de detalhe de cada tabela e resultado.
- Usar `JOIN`, `GROUP BY`, agregações, subconsultas e views.
- Transformar uma pergunta de negócio em consulta.
- Publicar um banco na nuvem e conectá-lo a uma ferramenta de BI.
- Usar IA para ir além do meu nível atual, deixando claro o que ainda preciso aprender.
