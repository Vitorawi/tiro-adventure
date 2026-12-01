# Economia da primeira semana — carroça de pratos, silo mais cedo, moeda com valor

Planejado em 30/11/2026 com o Vitor. Duas etapas (A motor/dados/telas, B robô/calibração/docs), em sequência.

## Por que (diagnóstico, simulação F05 perfil regular)

- **Carroça sem função:** pede produto cru (3 ovos, 2 abóboras) e paga quase o mesmo que a banca da vovó (3 ovos = 27 na banca, 30 na carroça). Só chega no capítulo 9.
- **Silo travado:** o cesto da horta (16) enche no dia 4 e fica cheio até o fim. O silo só vem pela linha extra da vovó (`bloblo_silo`) e o Silo maior pede tábua + parafuso (Bosque/Vila, pós-semana).
- **Moeda sem valor:** do dia 3 em diante quase nada para comprar; a semana termina com 240–300 moedas paradas.

## Decisões do Vitor (30/11/2026)

1. A carroça chega no **capítulo 4** (junto com o galinheiro).
2. A carroça pede **só pratos cozidos**; estrelas do Cozinhar junto aumentam o pagamento.
3. **Silo maior** (32 → 56) na semana por **150 moedas**, sem madeira.
4. Moedas das missões da semana **pela metade**.

## Desenho

### Depósitos
| Compra | Antes | Agora |
|---|---|---|
| Silo (16 → 32) | grátis, linha da vovó `bloblo_silo` | **30 moedas**, passo da história no capítulo 2 (`week_silo`, logo depois de `week_plots`); `bloblo_silo` sai |
| Silo maior (+24 → 56) | 100 + tábua 2 + parafuso 1, após `main_4_bench` | **150 moedas, sem material**, `owned silo` + `story_day 5` |
| Geladeira maior (+16 → 40) | 100 + tábua 2 + parafuso 1, após `main_4_bench` | **120 moedas, sem material**, `owned fridge` + `story_day 6` |
| `_3` em diante | — | iguais (a madeira entra no Silo/Geladeira gigante) |

### Carroça do Feirante
- Abre no capítulo 4 (`shops.week_cart.requirements.story_day 4`, objetos `week_cart*` do Sítio).
- **3 pedidos por dia**: 2 comuns + 1 **especial**, sorteio determinístico pelo dia da carroça + `taste_seed`, só modelos cujos requisitos já valem; sem repetir no dia.
- Pedido = lista de pratos (`dishes: [{type?, with?, count}]`): tipo de prato do motor (papinha, sopinha, mingau, biscoito, petisco) e/ou ingrediente-chave (ovo, peixe, fruta, abóbora). Vale prato do motor e receita fixa do mesmo tipo. Gororoba nunca vale.
- Pagamento = moedas do modelo × média das estrelas entregues (1★ ×1,0 · 2★ ×1,25 · 3★ ×1,5), arredondado. A entrega escolhe os pratos com mais estrelas que servem.
- Regra de preço: pedido comum paga **≥ 1,6×** o que a banca pagaria pelo prato mais barato que serve (alvo 1,8×); especial **≥ 2,3×** (alvo 2,5×). Um teste garante.
- Gorjeta do truque (Senta/Dá a pata) continua nos comuns.
- História: `week_cart_order` vai para o capítulo 4 (primeira entrega); no capítulo 9 entra `week_cart_special` (entregar uma encomenda especial), `week_bath` fica.

### Moedas das missões
Metade (múltiplo de 5, mínimo 5) nas principais dos capítulos 1–11 e nas de linha alcançáveis na semana (vovó: colheitas, venda, faro, pesca, ensopado, escritura).

### Pedidos da vovó (linha extra, aprovado 30/11/2026)
Sem repetir passo da história; um ou dois por capítulo, cada um ensina um jeito de fazer render.

| Cap. | Id | Pede | Prêmio |
|---|---|---|---|
| 1 | `bloblo_meet` | conversar | — |
| 2 | `bloblo_more_crops` | colher 8 legumes | 4 canteiros emprestados + 5 |
| 2 | `bloblo_sell_surplus` | vender 6 colheitas na banca | 10 |
| 2 | `bloblo_dig` | cavar 2 montinhos | morango + Achados + 5 |
| 3 | `bloblo_stars` (nova) | 1 prato com 2★ no Cozinhar junto | 2 aveias + 10 |
| 3 | `bloblo_stew` | entregar 1 ensopado | 15 |
| 4 | `bloblo_eggs` (nova) | pegar 6 ovos | 4 milhos |
| 5 | `bloblo_cart` (nova) | 3 pedidos na carroça | 20 |
| 6 | `bloblo_three_fish` | lambari, cará e tilápia | 5 minhocas |
| 6 | `bloblo_big_tilapia` | tilápia Grande | parafuso + 10 |
| 7 | `bloblo_fruit` (nova) | entregar 3 maçãs + 3 bananas | 20 |
| 8 | `farm_deed` | comprar a escritura (220) | batata-doce + 15 |
| 9 | `bloblo_special` (nova) | pedido especial da carroça com 3★ | 40 |
| 11 | `bloblo_chew_ring` | 6 cenouras + 3 morangos | mordedor + 10 |

Saem: `first_harvest`, `bloblo_potato`, `bloblo_rod`, `bloblo_first_fish`, `bloblo_worms`, `bloblo_silo` (a vara de bambu passa para o passo da história que abre a pesca, se só vinha do `bloblo_rod`). A Laís fica como está.

### Onde gastar na semana
Silo 30 · Silo maior 150 · Geladeira 40 · Geladeira maior 120 · canteiros 25/25/80/140 · kit do galinheiro 60 · galinhas 30/50 · 2º espaço do fogão 80 · carroça (xampu 30, lacinho 45, bolinha 35) · mordedor 50.

## Metas da calibração (etapa B, simulador `-Until week`)
- A história nunca trava por moeda (perfis `muito`, `regular`, `perde_dia`, sementes 1–3).
- Ritmo dos capítulos e do Dentinhos dentro de ±1 dia do F05 (regular: cap. 10 em 5–8 dias, Dentinhos 6–8).
- Regular compra o Silo maior por volta dos dias 4–5 e a Geladeira maior dias 6–7.
- A partir do capítulo 4, a carroça é ≥ 50% da renda de moedas.
- Fim da semana com < 80 moedas sobrando depois das compras que o robô persegue.
- Cesto/silo cheio bem menos vezes que no F05.

## Registro

### Etapa A (30/11/2026, local, sem commit) — motor, dados e telas

**Depósitos.** `silo` custa 30 moedas (requisito `quests: [week_plots]`) e virou o passo `week_silo` (capítulo 2, ordem 3, logo depois de `week_plots`; `lais_photo` 4, `week_fridge` 5, `week_soup` 6). `bloblo_silo` saiu. `silo_2` = 150 moedas sem material (`owned silo` + `story_day 5`); `fridge_2` = 120 moedas sem material (`owned fridge` + `story_day 6`). `_3` em diante intactos. O campo `progression.json -> storage.silo.requirements` (sem leitor no código) foi removido; a Mochila já mostra o Silo e o botão "Expandir Silo" na semana (captura `mochila_silo`).

**Carroça.** Abre no capítulo 4 (`shops.week_cart`, `rooms/farm.json` via `tools/build_farm_figma.py`, `worlds.json`). `cart_orders` e `cart_rotation_day` saíram; `cart_catalog` agora são modelos de pratos: `{name, dishes: [{type?, with?, count}], coins, special, requirements {story_day}, trick?, tip?}`, mais `cart_star_bonus` {1: 1,0; 2: 1,25; 3: 1,5}. Motor no `GameState`: `cart_order_ids()` (2 comuns + 1 especial, sorteio determinístico por `cart_day()` + `growth.taste_seed`, só elegíveis, sem repetir), `cart_line_stars(linha, item)`, `cart_payout`, `_cart_plan` (cada linha pega os pratos de mais estrelas, sem reusar unidade), `cart_line_label`, `cart_order_view(id)` (consulta pura para a tela), `order_error`/`fulfill_order` (contam `cart_delivery` e, nos especiais, `cart_special` e `cart_special_3stars`). Tela: `OrdersUi._cart_order` (linhas `CartLine_<i>` com ícone do tipo, ×N, chip do ingrediente-chave e tem/precisa; moedas já com bônus de estrelas e chip `StarBonus`; selo dourado `SpecialSeal`; `DeliverOrder` verde ou botão bloqueado com o motivo). Contadores novos: `dish_stars:2` (lote com 2+ estrelas recolhido), `cart_special`, `cart_special_3stars`.

| id | pratos | cap. | moedas | banca (prato mais barato que serve) | razão |
|---|---|---|---|---|---|
| cart_papinha | 1 papinha | 4 | 15 | 9 | 1,67 |
| cart_papinha_pumpkin | 1 papinha com abóbora | 8 | 40 | 23 | 1,74 |
| cart_soup | 1 sopinha | 4 | 25 | 14 | 1,79 |
| cart_soup_egg | 1 sopinha com ovo | 8 | 45 | 24 | 1,88 |
| cart_egg_pair | 2 pratos com ovo | 4 | 45 | 24 | 1,88 |
| cart_biscuits | 2 biscoitos | 5 | 15 | 8 | 1,88 |
| cart_fish_dish | 1 prato com peixe | 6 | 20 | 12 | 1,67 |
| cart_porridge | 1 mingau | 7 | 25 | 14 | 1,79 |
| cart_fruit_snacks | 2 petiscos com fruta | 8 | 30 | 16 | 1,88 |
| cart_special_soups (especial) | 2 sopinhas | 4 | 70 | 28 | 2,50 |
| cart_special_biscuits (especial) | 3 biscoitos | 5 | 30 | 12 | 2,50 |
| cart_special_fish (especial) | 2 pratos com peixe | 6 | 60 | 24 | 2,50 |
| cart_special_breakfast (especial) | 1 mingau + 1 prato com ovo | 7 | 65 | 26 | 2,50 |

Ajuste ao plano: os três modelos que só se fazem inventando o prato (papinha com abóbora, sopinha com ovo, petiscos de fruta) ficaram no capítulo 8, quando o Inventar abre; antes disso o jogador só tem as receitas fixas (um modelo inalcançável não pode sair no sorteio). No capítulo 4 sobram 3 comuns + 1 especial.

Os pratos mais baratos (papinha 9, biscoito 4, petisco com peixe 12) deixam alguns modelos comuns baixos (15 moedas); rever na etapa B se a carroça não pesar na renda. História: `week_cart_order` foi para o capítulo 4 (ordem 40, depois de `week_egg_dish`); `week_cart_special` entra no capítulo 9 (`stat cart_special`) e `week_bath` fica. A lição `cart` (`week_tutorials.json`) vai para o capítulo 4 com texto de pratos; `week_routine.json -> news` dos capítulos 4 e 9 e as descrições dos capítulos em `progression.json` foram atualizadas.

**Moedas das missões pela metade** (múltiplo de 5, mínimo 5): week_market 40 -> 20, week_plots 30 -> 15, week_soup 10 -> 5, week_orchard 5 (já no mínimo), week_bath 10 -> 5. Os prêmios de capítulo em moedas só existem a partir do capítulo 12 (intactos) e os desafios da vovó (`week_story.json`) não foram mexidos.

**Pedidos da vovó (linha `bloblo`, antes -> depois).** Nada repete passo da história e cada pedido ensina um jeito de render. Os passos esperam o capítulo por `requirements.chapter` (o requisito que as linhas já usam; `story_day` só é avaliado no `GameState`, não nas linhas).

| ordem | antes | depois |
|---|---|---|
| 10 | bloblo_meet | igual (cap. 1) |
| 12 | first_harvest (colher 1, 5 moedas) | saiu |
| 12 | bloblo_more_crops "Colheita farta" (3 colheitas, 5) | "Ajude na horta", cap. 2: colher 8 hortaliças (fresh), 5 moedas; continua liberando os 4 canteiros emprestados |
| 14 | bloblo_sell_surplus (vender 1, 5) | "Sobrou? Vende!", cap. 2: vender 6 colheitas na banca (`sold:farm`, fresh), 10 moedas (automática) |
| 16 | bloblo_dig (1 montinho, 5) | "O faro do Tiro", cap. 2: cavar 2 montinhos (fresh), 5 moedas; continua liberando morango e Achados |
| 18 | (novo) | bloblo_stars "Capricha no tempero", cap. 3: 1 lote com 2+ estrelas no Cozinhar junto (`dish_stars:2`), 10 moedas + 2 aveias |
| 20 | bloblo_stew (15) | igual, cap. 3 |
| 22 | (novo) | bloblo_eggs "Ovos frescos", cap. 4: pegar 6 ovos (`produce:egg`, fresh), 4 milhos |
| 24 | (novo) | bloblo_cart "Freguês fiel", cap. 5: 3 pedidos na carroça (`cart_delivery`, fresh), 20 moedas |
| 26 | bloblo_three_fish (10 + 5 minhocas) | cap. 6, só as 5 minhocas |
| 28 | bloblo_big_tilapia (10 + parafuso) | igual (depois de `week_fish_dish`) |
| 30 | (novo) | bloblo_fruit "Cesta de frutas", cap. 7: entregar 3 maçãs e 3 bananas, 20 moedas |
| 32 | farm_deed (15) | igual, cap. 8; continua liberando batata-doce |
| 34 | (novo) | bloblo_special "Orgulho da vovó", cap. 9: especial entregue só com pratos de 3 estrelas (`cart_special_3stars`), 40 moedas |
| 36 | bloblo_chew_ring (5) | cap. 11, 10 moedas + mordedor |
| — | bloblo_potato, bloblo_rod, bloblo_first_fish, bloblo_worms, bloblo_silo | saíram |

A vara de bambu já não dependia de `bloblo_rod`: chega por `GameState._sync_week_farm` no capítulo 6. Referências trocadas: Pipoca (`friends.json`), "Almoço do vizinho", a receita `mashed_potato` e a linha `flavors` agora pedem `bloblo_more_crops` no lugar de `bloblo_potato`; `lais_fishing` (aposentada) aponta para `week_fish`; a dica da primeira rega usa `bloblo_more_crops`. As missões pós-semana da linha (main_9_coop em diante, ordens 80+) seguem iguais.

**Testes rodados (`tools/test.ps1 -Level etapa`, áreas week/market/farm, mais os afetados).** PASS: week_economy_test (novo), cart_test, silo_test, fridge_test, warehouse_test, storage_test, expansion_test, content_test, texts_test, ato3_chapters_test, ato3_help_test, ato2_test, market_test, week_routine_test, week_tutorial_test, week_story_test, onboarding_test, fishing_tutorial_test, fishing_story_test, fishing_rod2_test, fishing_rod3_test, animals_chain_test, finds_test, keys_test, play_week_test, food_lesson_test, trick_use_test, journey_test, quest_reward_test, tasks_groups_test e os demais da área sem alteração. Falhas que NÃO vêm desta etapa (mesma causa já anotada no CLAUDE.md ou em mudanças anteriores): tasks_test ("Humor do Tiro..."), recipe_book_test e queue_test (galinheiro agora nasce vazio, "Compre um animal para começar"), farm_week_test e garden_test (esperam canteiro a 20, os dados já pagam 25), growth_story_test (script error em `week_story.arrival.lines[0].button`), station_tray_test, world_view_test, text_budget_test. Não rodados até o fim ou não verificados depois dos ajustes finais: tray_test ("barra na estufa", aparenta ser antigo), hud_growth_test, festival_test (contagem de principais ajustada para 81), progression_test e o simulador (campanha: etapa B).

**Pendências para a etapa B.** O robô de sessões ainda não persegue Silo/Geladeira maior nem os pedidos da vovó; calibrar as moedas dos modelos baixos; conferir se a semana fecha sem travar por moeda; atualizar CLAUDE.md, AGENTS.md e ROADMAP.

### Etapa B (30/11/2026, local, sem commit) — robô, calibração e documentação

**Fechamento da etapa A.** A pílula do bônus de estrelas da carroça mostra o multiplicador da regra (+25%/+50%, ou a média dos pratos entregues: `cart_order_view().mult` = média de `cart_star_bonus`), não a razão das moedas arredondadas. Na tela da carroça o botão bloqueado da loja ("Continue a História") estourava a largura; passou a usar `LockedButton.compact()` com 112 px. Capturas (`tests/week_economy_shots.gd`, 360x780, 390x844, 412x915, abertas e conferidas, sem FAIL): `build/screenshots/economia_semana_360x780|390x844|412x915/` (carroça topo e fim, Mochila com Silo/Expandir).

**Testes da etapa A: o que era antigo.** Em um worktree de `HEAD` (importado, `--path <worktree>\game`): `tray_test` (3 falhas, "barra na estufa" etc.), `garden_test`, `farm_week_test`, `recipe_book_test`, `queue_test`, `growth_story_test` e `hud_growth_test` (script error `get_shader_parameter` em null) falham igual SEM as mudanças da etapa A. Os que eram só dado/modelo velho foram corrigidos aqui: `garden_test`/`farm_week_test` (canteiro da banca a 25, saldos 180/140/100/50), `recipe_book_test` (compra a primeira galinha, o galinheiro nasce vazio), `queue_test` (criação sem animal = 0 espaços, rendimento por animal), `growth_story_test` (a fala da chegada não tem mais `button`). Seguem antigos: `tray_test` (2 falhas: "barra na estufa" e "Ir para estufa abre suas sementes") e `hud_growth_test`.

**Robô (`game/tests/helpers/week_session_route.gd`).** Só ações reais do `GameState` (sem `dev_*`, depósito ilimitado ou `ready_at` forçado). Novo:
- `daily_cart`: pedidos de pratos do dia da carroça (o mais fácil primeiro, `order_effort`), só se tudo está na mochila (`in_stock`; na espera final pelas patinhas, `relaxed`, planta e cozinha o que faltar; peixe só se já pescou), pratos com as estrelas do perfil pelo Cozinhar junto, especial incluso. O pedido que a história exige (cap. 4 comum, cap. 9 especial) usa `cart()` e recomeça se o dia da carroça virar no meio do preparo. Pratos reservados (`held`) nunca são comidos pelo serviço de refeições.
- `grandma_line`: pega o prêmio do passo ativo da linha "Pedidos da vovó" e cumpre só os baratos (montinhos, ensopado e frutas com estoque, vender 6 colheitas quando sobra, até quatro lances de pesca para os três peixes e a tilápia Grande).
- `buy_extras` (a cada entrada de sessão e ao fim de cada capítulo): Silo maior e Geladeira maior quando o depósito passa de 75% ou o caixa sobra 80 além da reserva de 40; junta dinheiro para eles antes de gastar com o resto; escritura (cap. 8), canteiros, segunda galinha, segundo espaço do fogão. Também planta todos os canteiros livres de cenoura/batata (silo < 75%) e colhe as sobras.
- `week.json`: renda por fonte e por dia (`income_src`: carroça, banca, história, outros; `income_other` por painel), `bought` (id → dia), `funds_calls/funds_short` (vezes e moedas que faltaram para a história), `cart_done`, `grandma_done`, `depot_75_days`, `end_coins`. `tools/week_report.ps1` imprime tudo isso. `WEEK_OFF=cart,grandma,buy,over` desliga partes para diagnóstico.
- Passos antigos do robô: no cap. 9 saiu `eggs(4)` + papinha de ovo (sobra do especial antigo; custava 4 esperas de 30 min).

**Calibração (só dados).** Uma rodada: moedas dos 13 modelos de `cart_catalog` (comuns 15–45 → 25–65, especiais 30–70 → 60–110; razões com a banca comuns ≥ 2,2× e especiais ≥ 3,6×, acima dos mínimos 1,6×/2,3× do `week_economy_test`). Silo maior 150 e Geladeira maior 120 ficaram (não foi impossível bater as metas). Quase todo o resto da calibração foi ensinar o robô: oito rodadas de robô (`build/economy/econ_semana_r0..r8`, `var_*`).

Antes (F05) × depois (rodada final `build/economy/econ_semana_r8`), dia de calendário, sementes 1, 2, 3. "Antes" = `docs/plans/novo_fluxo/RESULTADOS.md` F05 (sem carroça de pratos, sem compras do robô; cesto cheio e 240–300 moedas paradas no fim, segundo o diagnóstico acima).

| Perfil | Cap. 10 antes → depois | Dentinhos antes → depois |
|---|---|---|
| muito | 3,3,3 → 3,3,3 | 5,5,5 → 6,5,5 |
| regular | 5,6,8 → 7,7,7 | 6,7,8 → 7,7,7 |
| perde_dia | 6,8,8 → 7,7,7 | 7,8,8 → 8,7,7 |

| Execução | Silo maior | Geladeira maior | Compras (id@dia) | Renda: carroça / banca / história / outros | Carroça do cap. 4 em diante | Moedas no fim | Silo cheio (leituras) | Pedidos da carroça |
|---|---|---|---|---|---|---|---|---|
| muito s1 | 3 | 4 | farm@5 hen_2@5 plot_4@5 plot_5@6 plot_6@6 | 930 / 118 / 105 / 200 | 76% | 79 | 2 | 13 |
| muito s2 | 3 | 3 | farm@4 plot_4@5 plot_5@5 | 630 / 112 / 110 / 201 | 68% | 61 | 0 | 10 |
| muito s3 | 3 | 4 | farm@4 hen_2@5 plot_4@5 | 608 / 112 / 110 / 186 | 68% | 98 | 0 | 11 |
| regular s1 | 6 | 5 | farm@7 plot_4@7 | 500 / 127 / 105 / 241 | 56% | 125 | 0 | 8 |
| regular s2 | 6 | 8 | — | 200 / 130 / 95 / 236 | 37% | 113 | 1 | 5 |
| regular s3 | 6 | 8 | — | 309 / 137 / 95 / 246 | 46% | 235 | 0 | 5 |
| perde_dia s1 | 6 | 7 | — | 373 / 121 / 80 / 246 | 51% | 280 | 0 | 6 |
| perde_dia s2 | — | 7 | — | 155 / 140 / 75 / 200 | 34% | 176 | 4 | 4 |
| perde_dia s3 | 7 | 6 | farm@7 | 299 / 136 / 105 / 285 | 42% | 57 | 1 | 6 |

Todas as execuções com 0 erros e caixa mínimo 1–10 (a história nunca travou por moeda; `funds()` mandou o robô vender 55–81 moedas de batata em 2–4 ocasiões, no cap. 2/4). Silo cheio: F05 5–41 leituras, agora 0–4; despensa 0 em todas (o robô não enche a geladeira).

**Metas.**
- História nunca trava por moeda: **batida** (9 de 9).
- Ritmo ±1 dia do F05: **batida** (regular cap. 10 em 7 dias, Dentinhos 7; muito cap. 10 no dia 3, Dentinhos 5–6; perde_dia cap. 10 em 7, Dentinhos 7–8).
- Regular compra o Silo maior nos dias 4–5 e a Geladeira maior nos dias 6–7: **parcial**. Silo dia 6 nas três sementes (um dia depois); Geladeira dia 5, 8, 8. O caixa do regular só passa de 190 depois do capítulo 4 (dia 4–5, gastou tudo em silo 30, canteiros, kit 60, galinha, geladeira 40).
- Carroça ≥ 50% da renda a partir do cap. 4: **não batida em 5 de 9** (muito 68–76%, regular 56/37/46%, perde_dia 51/34/42%). Nas sementes baixas o robô entrega só 4–5 pedidos (`in_stock` exige tudo na mochila); com mais pedidos passa, como no muito.
- Menos de 80 moedas no fim: **batida só em 3 de 9** (muito s1 79, muito s2 61, perde_dia s3 57; muito s3 98, regular 113–235). Faltam coisas para o robô comprar na semana (a escritura 220 só no cap. 8); o robô nunca comprou o lacinho/bolinha da carroça (não investigado).
- Cesto/silo cheio bem menos: **batida** (silo 0–4 leituras, antes 5–41).

**Ressalvas honestas.** O robô é perfeito e instantâneo (tempo de leitura somado, não medido em aparelho); a carroça pede pratos que ele cozinha em ~3 min, uma pessoa sem plantação pronta esperaria mais. O pedido de peixe da carroça (história do cap. 4/6) ainda injeta uma tilápia no inventário (`cart_dish`, herança do F05) e só entra nos pedidos opcionais se já houver peixe. O robô não enche a geladeira, então a "Geladeira maior" só é comprada por caixa sobrando, não por pressão de espaço. Não rodei o celular. Dados mexidos: só `cart_catalog.*.coins`. Sem mudança de regra além do multiplicador da pílula.

**Testes da etapa B.** Passam: `week_economy_test` (valores de moedas lidos do dado novo: sopinha 40 × 1,5 = 60, 65 × 1,125, especial 110 × 1,25), `cart_test`, `garden_test`, `farm_week_test`, `recipe_book_test`, `queue_test`, `growth_story_test`, `festival_test`, `week_routine_test`, `ato2_test`, `market_test`. Seguem falhando e são ANTIGOS (provados no worktree de `HEAD`): `tray_test` (2: "barra na estufa", "Ir para estufa abre suas sementes") e `hud_growth_test` (script error `get_shader_parameter` em null); `tasks_test` ("Humor do Tiro substitui a instrução fixa") já estava anotada antes. A execução `tools\test.ps1 -Level etapa -Areas week,market,farm` (≈55 testes por seleção automática de áreas) foi interrompida por mim com ~56 de ~60 logs prontos, sem falha nova entre os terminados (só `tasks_test` e `tray_test`, antigos); não tem `results.csv` final. `-Tests week_economy_test,cart_test` não coube nos 5 minutos quando somado às áreas.
