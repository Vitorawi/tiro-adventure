# Praça e mata — resultados da etapa 11 (ritmo, portão, campanha)

Data: 09/12/2026. Local, sem commit, push ou publicação. **A etapa 11 foi feita ANTES da 10** (arte da
Praça pelo Scenario ficou para depois, cota esgotada): o fechamento do plano acontece depois da 10.

## 1. Como medi

Robô por sessões no relógio (`game/tests/helpers/praca_session_route.gd`, herda o robô da primeira
semana), só ações reais (nenhum `dev_*`, nenhum relatório impossível: o `leash_walk_finish` valida):

```
powershell -ExecutionPolicy Bypass -File tools\economy_simulate.ps1 -Until praca -Profile regular|muito|perde_dia -Seed 1..3 -Parallel 3 -OutRoot build\economy\praca_depois
py -X utf8 -I tools\praca_report.py build\economy\praca_depois
```

Perfis: `muito` (5 sessões/dia, 3 Passear junto por sessão, relatório perfeito), `regular` (8h30 e 19h30,
1 Passear junto, relatório médio: verde 0,65, segura metade dos sustos, cheira metade), `perde_dia`
(regular sem jogar no dia 3 da Praça). "Dia" = dia da Praça contado a partir da noite/manhã em que o
Dentinhos chega (dia 1). O robô passa a semana toda com as ações reais da primeira semana e continua
pelos capítulos 12–17 (Passear junto, Pipoca e Bolinha a dois, trilha, bancada/armazém/caixote/vara,
curral, leite, ensopado, amigos com petisco) até virar Aventureiro.

## 2. Números (sementes 1–3)

Antes dos ajustes (linha de base, JSON como saiu da etapa 10 do desenho):

| perfil | degrau 2 (dia) | degrau 4 | curral comprado (dia) | espera por moedas no curral | Aventureiro (dia) |
|---|---|---|---|---|---|
| muito | 1 | 2–3 | 3–4 | 0–1 d | 5–6 |
| regular | 1–2 | 4–5 | 6–11 | 2–5 d | 11–16 |
| perde_dia | 2 | 5 | 6–10 | 0–5 d | 13–15 |

Depois de 3 rodadas de ajuste de JSON (final):

| perfil | semente | degrau 2 | degrau 4 | curral (dia) | espera moedas | Aventureiro (dia) |
|---|---|---|---|---|---|---|
| muito | 1 / 2 / 3 | 1 / 1 / 1 | 2 / 2 / 2 | 2 / 3 / 3 | 0 | 5 / 6 / 5 |
| regular | 1 / 2 / 3 | 1 / 2 / 2 | 3 / 4 / 4 | 5 / 7 / 7 | 0 / 3 / 2 d | 10 / 13 / 11 |
| perde_dia | 1 / 2 / 3 | 2 / 2 / 2 | 4 / 4 / 4 | 5 / 4 / 6 | 0 | 13 / 13 / 10 |

(O "degrau 2" da tabela é o 2º degrau de coragem, Curioso→Corajosinho na contagem do `courage.json`.)

### Metas

| meta | resultado |
|---|---|
| regular: degrau 2 no 2º–3º dia | **bate** (dia 1–2; a coragem sobe rápido porque o 1º passeio de cada período dá a cheia) |
| regular: Aventureiro no 6º–8º dia | **NÃO bate**: 10–13 dias (era 11–16) |
| muito: não antes do 3º dia | **bate** (dia 5–6; os passos da história seguram) |
| perde_dia: no máximo 1 dia depois do regular | **bate na média** (13/13/10 contra 10/13/11), mas a semente 1 passa de 1 dia |
| regular: curral sem esperar > 1 dia por moeda | **NÃO bate** em duas das três sementes (3 e 2 dias), bate na semente 1 (0) |

### Por que o regular não chega ao 6º–8º dia

A coragem já não segura (degrau 5 no dia 6–8). O que segura é a **cadeia de história**, que o JSON não
muda sem mexer em regra: curral só depois do caixote (que só vem depois da vara) → vaca → trigo →
leite → mingau/ensopado → Bolota → mirante (`lookout_*`); mais os amigos com 3 corações, que dependem
do visitante da janela de 3 h (Mel/Bolota/Fred só vêm em janelas sorteadas). Em 2 sessões por dia, os
passos 15–17 acontecem nos dias 6–13. Só sairia disso com regra nova (encurtar cadeia, amigos sempre
presentes ou tempo de espera dos tipos de leite), então fica como **ressalva para o Vitor decidir**
(ver "O que decidir").

## 3. Ajustes feitos (só JSON), por rodada

| rodada | arquivo | mudança | efeito |
|---|---|---|---|
| 1 | `walks.json` | moedas dos caminhos com Passear junto: `park_loop` 6→10, `flower_street` 10→16, `forest_trail` 10→18, `sunset_walk` 20→30, `park_lookout` 20→30, `to_park` 6→10 | menos espera por moeda no curral (regular s1 de 4 → 4 d, s2 5 → 4 d) |
| 2 | `progression.json` | pedidos de madeira da carroça: gravetos 50→70, caixote 90→120, banquinho 80→110, casinha 120→150, cerquinha 160→200 | s2 13 dias (era 16), s3 espera 3 d (era 5) |
| 3 | `courage.json` | `leash_walk` 3→5 pontos | degrau 4 um dia mais cedo; Aventureiro s1 10 d |
| 3 | `progression.json` | `cow_barn.cost` 420→320 | espera do curral 0–3 dias (era 2–5) |

Rodada 4 não feita: o que sobra é a cadeia de história (regra), não número.

Nenhum código de regra foi mudado para acertar ritmo. Mudanças de código fora do JSON desta etapa são só de
medida/teste: robô (`praca_session_route.gd`), modo `-Until praca` (`economy_simulation.gd`,
`economy_simulate.ps1`), `tools/praca_report.py`, e ajustes do robô da primeira semana (ele terminava a
semana na Vila, agora termina no capítulo 12).

## 4. Portão e campanha

Portão (`tools	est.ps1 -Level portao -KeepGoing`, `build/test_logs/r20261209_030941_c1e196a3`, 186 testes): 154 PASS, 32 não-PASS na primeira passada.

- **Falhas antigas (inalteradas, já listadas no portão de 29/11):** food_order_touch, daily_claim_touch, blender_position_touch, station_grid_touch (TIMEOUT), courage_start, growth_meals, hud_growth, roleta, care_ui (TIMEOUT), gestures, tasks, tray, fishing, fishing_lake, navigation, station_tray, world_view, world_selector, care_bot, text_budget.
- **Falhas novas causadas pelos números desta etapa, corrigidas (cada teste trocou pelo equivalente, nada apagado) e reexecutadas PASS:** `leash_test` (coragem 3 → 5 por passeio), `praca_explorer_test` (a bicicleta não paga de novo: limite 7), `animals_chain_test` (curral 320), `praca_workshop_test` (caixote paga 120), `fishing_rod2_test` (o Aventureiro pede 1 ensopado, mudança das etapas anteriores).
- **Falhas que não se repetiram:** `ready_badges_test` e `nature_test` passam isolados (carga do portão).

Campanha: NÃO passa (62 falhas, todas "Campanha deve alcançar..."): o robô acelerado agora cumpre os capítulos 12–17 e vira Aventureiro (passo novo `_praca_step` + `_explorer_fixture` no `progression_test`: rodadas de Passear junto com relatório válido via `dev_leash_walk`, contadores de amigos/vara/curral preenchidos direto onde o robô acelerado não tem como; rotação ganhou `pebbles`; venda do Sítio conta `sold:farm`; limite subiu para 2800 ciclos) e chega ao capítulo 19 (fase Aventureiro, 133 de 182 missões, 51 compras), mas trava em `explorer_6_eggs`/`bloblo_cart` (carroça e ração com a vovó, capítulos da primeira semana que o robô acelerado nunca cumpriu depois da etapa 03). `economy_quick` e o robô `economy_bot` NÃO foram ensinados (ressalva).

## 5. Roteiro do celular (Dentinhos → Aventureiro)

Para o Vitor, na versão dev (`/dev/`), com um save novo (ou um save no fim do capítulo 11). Marque ✓ ou
anote o que viu.

1. **Cap. 12 — A coleira e a Praça.** Missões → `park_leash`: Ir. Conferir: o Mapa só mostra Casa e Sítio
   antes disso; ao entrar na Praça, passear junto. Em **Passeios**, "Passear junto" no Parque: segurar o
   dedo = ritmo sobe, soltar = cai; faixa verde; cheiro (toque na bolinha); susto (aviso de 1 s,
   segurar o Tiro com o dedo 1,2 s). Conferir o cartão de volta (patinhas, ganho de coragem, "Conheceu a
   Nina!") e a barra de coragem no cabeçalho dos Passeios.
2. **Cap. 13 — Pipoca.** Passear junto com a Pipoca (ela pula, "Calma, é só a Pipoca!"). Tocar na Pipoca na
   Praça: bandeja com Bolinha a dois (brinca junto, placar "Tiro N · Amigo M") e Dar petisco. Aprender "Fala"
   com a Nina.
3. **Cap. 14 — a trilha.** Portão da trilha na Praça → Passear junto `forest_trail` (precisa degrau 2).
   Conferir que o **Bosque abre sozinho** (aviso dourado) e que as pedrinhas vêm do Bosque.
4. **Cap. 15 — bancada, armazém e vara.** Natureza → comprar a Bancada (160 moedas + 6 madeiras), depois
   Armazém (40 + madeira 4 + pedra 2). Carroça do Feirante: pedido de madeira (caixote); fazer o caixote.
   Linha do molinete: fio de pesca na banca (60), vara de molinete (pesca nível 2) e a Mel na Rua das flores
   (coragem 3).
5. **Cap. 16 — curral e leite.** Curral (320 moedas + 6 tábuas, só depois do caixote): conferir que vem
   VAZIO, comprar a vaca, plantar trigo (só depois da primeira vaca), fazer leite, **mingau de aveia com
   leite** (prato com leite no motor de pratos) e dar ao Tiro. Bolota (coragem 3) e o petisco de banana.
6. **Cap. 17 — mirante.** Passear junto `park_lookout`, "rola" da Nina, sustos do mirante. Conferir o
   Para crescer do **Aventureiro**: 12 itens (coleira, coragem 70, 8 passeios, 4 rotas, 3 amigos com
   coração, 5 truques, Esperteza, ração de crescimento ×3, prato com leite, ensopado, 5 patinhas, mordedor).
7. **Crescer.** Cerimônia "Marca na porta" ao virar Aventureiro; capítulo 17 fecha com a carta.

Conferir em cada capítulo: o aviso certo (info/ouro), o botão **Ir** da missão leva ao lugar certo, nada
fica sem espaço na bolsa (baú "Sacola de passeio" 12 no começo!), e que o jogo não trava ao voltar do
passeio com a bolsa cheia. Tempo esperado do regular: ~10–13 dias da Praça (ver o que decidir).

## 6. Toque Web

Não rodado (opcional; sem aparelho e sem tempo para exportar). Roteiro `game/tests/touch/praca.json` não
criado.

## 7. O que decidir (Vitor)

1. **Ritmo do regular (10–13 dias, meta 6–8).** Opções: (a) aceitar; (b) amigos visitantes mais frequentes
   ou "sempre presentes" no degrau certo (`friends.json`, só dado, mas muda a regra de visitante); (c)
   encurtar a cadeia caixote→vara→curral→leite→Bolota→mirante (uma ou duas missões viram `shared_with`).
2. **Moedas do curral** já ficaram sem espera na semente 1 e com 2–3 dias nas outras; baixar mais
   `cow_barn.cost` (320 → 250) ou subir os pedidos de madeira resolve.
3. Preços e prêmios alterados nesta etapa estão na tabela da seção 3; reverter é trocar o número.

## 8. Revisão da economia (18/12/2026)

Mesmo robô (`-Until praca`, sementes 1–3 por perfil), antes `build/economy/dentinhos_base`, depois `build/economy/dentinhos_final`.

| perfil | moedas só de passeio | moedas no fim da fase | espera pelo curral | Aventureiro (dia) |
|---|---|---|---|---|
| muito | 2.552–3.670 → 1.464–1.701 | 2.701–3.646 → 1.673–2.063 | 0 → 0 | 5–6 → 5–6 |
| regular | 392–409 → 393–409 | 218–463 → 62–358 | 0–3 d → 0–1 d | 7–9 → 7–8 |
| perde_dia | 427–487 → 417–487 | 81–356 → 76–187 | 0–1 d → 0 | 8–9 → 8–9 |

Mudanças: repetir o Passear junto no mesmo período rende 40% das moedas (`leash.json → repeat_coins`; a 1ª vez em cada caminho
paga cheio), presente de nível 5 × nível (era 8), curral 260 (era 320), estufa só no Aventureiro (pede cristal da Caverna).
O robô não compra segunda vaca, galinheiro maior, pet shop, costura nem filas extras: a sobra do perfil `muito` inclui esse dinheiro.
