# Etapa 11 — Ritmo, portão, campanha e fechamento

Plano: `README.md` (decisão D12). Desenho: `01_DESENHO.md` seções 5 e 17. Base: etapas 00–10 prontas.
Molde: o robô por sessões do Novo fluxo (`game/tests/helpers/week_session_route.gd`,
`tools/economy_simulate.ps1 -Until week -Profile ...`, `tools/week_report.ps1`) e
`docs/plans/novo_fluxo/RESULTADOS.md`.

## Objetivo

Medir quanto a fase dura para três jeitos de jogar e ajustar **só números de JSON** até a meta:
jogador regular chega ao Aventureiro entre o 6º e o 8º dia depois do Dentinhos, sem faltar moeda para
o curral nem sobrar muito. Depois: portão, campanha, roteiro do celular e o fechamento do plano.

## Arquivos

| Arquivo | O que fazer |
|---|---|
| `game/tests/helpers/praca_session_route.gd` (novo) | robô por sessões no relógio, só ações reais |
| `tools/economy_simulate.ps1` | modo `-Until praca` (começa num save no fim do cap. 11 e vai até o Aventureiro) |
| `tools/praca_report.ps1` (novo, ou parâmetro no `week_report.ps1`) | relatório por dia |
| `game/tests/helpers/economy_bot.gd`, `economy_sim.gd` | o robô da campanha aprende a passear junto, a cumprimentar, a Bolinha a dois, os pedidos de madeira, a vara, o curral e os pratos com leite |
| `docs/plans/praca_e_mata/RESULTADOS.md` (novo) | números, ajustes, ressalvas, roteiro do celular |
| `docs/plans/praca_e_mata/FUTURO.md` (novo) | o que ficou fora (seção 18 do desenho + o que surgir) |

## Passo a passo

1. **Robô por sessões** (`praca_session_route.gd`), perfis:
   - `muito`: 5 sessões/dia, 3 Passear junto por período em que joga, sempre bom (relatório perfeito).
   - `regular`: 2 sessões/dia (8h30 e 19h30), 1 Passear junto por sessão, relatório médio
     (verde 0,65, segura metade dos sustos, cheira metade).
   - `perde_dia`: igual ao regular, sem jogar no dia 3.
   Em cada sessão: come na hora (relógio das refeições), recolhe, planta, faz o passo da história se
   der, entrega pedidos da carroça que conseguir, passeia. Tempo de leitura por painel como no Novo fluxo.
2. **Medidas por dia**: coragem e degrau, capítulo, moedas (entrada por fonte: carroça pratos,
   carroça madeira, banca, peixe, passos), gastos, estoque de madeira/tábua/leite, passeios junto e
   deixar, amigos com coração, requisitos do Para crescer feitos, dia do Aventureiro.
3. **Metas**:
   - regular: degrau 2 (mata) no 2º–3º dia; Aventureiro no 6º–8º.
   - muito: não antes do 3º dia (os passos da história seguram).
   - perde_dia: no máximo 1 dia depois do regular.
   - moedas: o curral (cap. 16) não espera mais que 1 dia por falta de moeda no regular.
4. **Ajuste** só em JSON: pontos de `courage.json → sources` e `levels`, `leash.json` (energia,
   duração), preços dos pedidos de madeira/peixe/leite, prêmios dos passos e capítulos, `qty` do Para
   crescer. Rode de novo até bater as metas ou até 4 rodadas; registre cada rodada.
5. **Robô da campanha** (`economy_bot`): ensine as ações novas para a campanha do `progression_test`
   passar pelos caps. 12–17 (passear junto com relatório válido, cumprimentar, Bolinha a dois,
   bancada/vara/curral/leite, pedidos de itens).
6. **Portão** (`-Level portao`) e **campanha** (`-Level campanha`): registre PASS e falhas antigas.
7. **Toque Web** (opcional se der): export dev + `tools/touch_test.ps1` com um roteiro
   `game/tests/touch/praca.json` (abrir Passeios, Passear junto inteiro segurando e soltando).
8. **`RESULTADOS.md`**: números antes/depois, ajustes feitos, ressalvas, e o **roteiro do celular**
   para o Vitor (do Dentinhos ao Aventureiro: o que tocar e o que conferir em cada capítulo).
9. **`FUTURO.md`** e fechamento: seção 7 do README ("Plano concluído"), ROADMAP, `CLAUDE.md` = `AGENTS.md`.

## Não fazer

- Não mudar código de regra para "acertar o ritmo" (só JSON). Se algo só se resolve com código,
  registre como ressalva para o Vitor decidir.
- Não publicar.

## Armadilhas

- O robô não pode usar `dev_*` nem relatório impossível (a validação do `leash_walk_finish` recusa).
- `progression_test` leva ~15–20 min: rode em segundo plano.
- A coragem "uma vez por período" depende do relógio: o robô tem de jogar em períodos diferentes.

## Testes

- `powershell -ExecutionPolicy Bypass -File tools\test.ps1 -Level portao -KeepGoing`
- `powershell -ExecutionPolicy Bypass -File tools\test.ps1 -Level campanha -KeepGoing`
- `powershell -ExecutionPolicy Bypass -File tools\economy_simulate.ps1 -Until praca -Profile regular` (e `muito`, `perde_dia`)

## Capturas

Tour final: `tests/praca_tour.gd` (ou blocos no `ui_tour.gd`, `--praca-only`) com uma tela de cada
etapa, nas três resoluções → `build/screenshots/praca_11/`. Prancha `build/screenshots/prancha/praca_final.png`.

## Pronto quando

- Metas de ritmo batidas (ou ressalva explicada), portão e campanha PASS (ou só falhas antigas),
  `RESULTADOS.md` com o roteiro do celular, `FUTURO.md`, plano marcado como concluído. Sem commit.

## Prompt pronto

> Você vai executar a **etapa 11 (Ritmo, portão, campanha e fechamento)** do plano "Praça e mata" do
> jogo Tiro Adventure (Godot 4.7.2, `C:\Users\Vitor\Documents\ClaudeGame`). As etapas 00–10 estão
> prontas. Leia primeiro: `CLAUDE.md`; `docs/plans/praca_e_mata/README.md`;
> `docs/plans/praca_e_mata/etapas/ETAPA_11_ritmo.md`; seções 5 e 17 do `01_DESENHO.md`;
> `docs/plans/novo_fluxo/RESULTADOS.md` e `game/tests/helpers/week_session_route.gd` (o molde do robô).
> Ajuste só números de JSON. Rode a campanha em segundo plano. Sem commit, push ou publicação. Ao
> terminar: `RESULTADOS.md`, `FUTURO.md`, registros (README do plano, ROADMAP, `CLAUDE.md` =
> `AGENTS.md`) e resposta com os números por perfil, o que foi ajustado, PASS/FAIL e o roteiro do celular.
