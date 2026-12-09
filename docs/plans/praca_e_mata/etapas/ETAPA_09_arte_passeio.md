# Etapa 09 — Arte do passeio (Scenario)

Plano: `README.md`. Arte: `02_INTERFACE_E_ARTE.md` parte B (B1, B2, B3 folhas **P1–P5** e **P7**), A1, A3.
Base: etapa 08 pronta. Molde de execução: `docs/plans/arte_fase1/README.md` e o recorte do
`tools/tiro_anim_art.py` (ciclos com a mesma escala e a mesma linha de chão).

## Objetivo

Trocar todo provisório do minijogo e da coragem por arte ilustrada gerada no Scenario MCP: Tiro
Dentinhos de coleira, Laís, sustos, amigos de lado, cenários dos caminhos, medalhões e peças da régua.
No fim, `PROVISORIOS.md` não tem nenhuma linha do minijogo nem da coragem.

## Arquivos

| Arquivo | O que fazer |
|---|---|
| `tools/art/praca_e_mata/fonte/` | as folhas baixadas do Scenario (`P1.png`, ..., `P7_<rota>_far.png`...) e `prompts.md` (prompt exato + parâmetros + id do job de cada uma) |
| `tools/praca_mata_art.py` (novo) | recorte (seção B1) |
| `game/assets/sprites/ui/leash/`, `ui/courage/` | PNGs finais |
| `game/scripts/ui/leash_walk.gd` | trocar formas provisórias pelos quadros (ciclos por velocidade, como o `YardPlay` faz com `_frame`) |
| `game/scripts/ui/courage_ui.gd` | medalhões e peças |
| `game/scripts/ui/yard_play.gd` | amigo da Bolinha a dois com os quadros da P4 |
| `PROVISORIOS.md` | riscar o que saiu |

## Passo a passo

1. **Antes de gerar**: `mcp__scenario__memory_recall`; `models_list`/`recommend` para achar o GPT Image
   2.5 Sunburst; `model_schema_get` para os parâmetros. Se o Scenario pedir `task_id`, **pare e
   pergunte ao Claude principal** (que pergunta ao Vitor); nunca invente.
2. **Piloto P1** (Tiro de coleira): prompt da B2 (animação) + descrição da B3, 2 saídas, referências
   da B3. Baixe para `fonte/P1_a.png` e `P1_b.png`, monte uma prancha lado a lado e **pare**: devolva
   ao Claude principal os caminhos para o Vitor escolher. Só continue com a escolha dele.
3. **Demais folhas** (P2, P3, P4, P5) com a P1 escolhida como referência de estilo (até 3 refs por
   folha), 1 saída cada. P7: cinco caminhos, cada um em três imagens (longe 1536×1024, meio
   1536×1024 transparente, chão 1536×256 transparente).
4. **Recorte** `tools/praca_mata_art.py`: tabela `SHEETS` com (célula, destino, altura/escala);
   ciclos na mesma escala e linha de chão; cenários com emenda horizontal (blend de 64 px nas bordas
   para repetir sem costura); prancha de conferência por folha em `build/screenshots/praca_arte/`.
   Depois `godot --headless --path game --import` (conferir código 0) e `mipmaps/generate=true` nos
   `.import` novos, e `--import` de novo.
5. **Ligar no jogo**: `LeashWalk` usa os quadros (andar no ritmo da velocidade, puxar quando o ritmo
   está alto, `scared` ao fugir, `sniff`, `greet`, `sulk` emburrado, `proud` no fim com 3 patinhas);
   Laís (`lais_walk`, `lais_kneel` ao acalmar, `lais_trip` no puxão); sustos com 2 quadros; amigos
   andando; fundos em três camadas com parallax; `CourageUi` com `courage_medal_*`; patinhas
   `paw_gold/paw_empty` na volta. Filtro suave (`UiKit.filter_for`).
6. **Correções**: célula ruim vai para uma folha "correções" no fim (uma só), não refaz a folha.
7. **Custo**: anote os CU de cada job em `prompts.md`; acima de 90 CU nesta etapa, pare e avise.

## Não fazer

- Não gerar a Praça, itens ou pratos (etapa 10). Não mexer em regra nenhuma.
- Não usar pixel art nem texto dentro das imagens.

## Armadilhas

- O Tiro tem de parecer o mesmo do quintal e do HUD da fase Dentinhos (`young`): use as referências.
- Ciclos com quadros de tamanhos diferentes "pulam": recorte todos com o mesmo retângulo-guia.
- Textura carregada dentro de `_draw` precisa de cache (lição do `CookTogether`), senão sai branca.
- `fonte/` pode ficar grande: guarde só as escolhidas; as descartadas vão para `fonte/descartadas/`.

## Testes

Sem regra nova. Rode `leash_ui_test` e `praca_friends_test` (o minijogo continua funcionando com a
arte) e as medidas das capturas.

`powershell -ExecutionPolicy Bypass -File tools\test.ps1 -Level etapa -Exact -Tests leash_ui_test,leash_test,praca_friends_test,ui_style_test,text_budget_test -KeepGoing`

## Capturas

`build/screenshots/praca_09/`: as mesmas cenas da etapa 02 (para comparar antes/depois), mais um GIF
de uma rodada em cada um dos cinco caminhos. Três resoluções nas cenas fixas. Prancha
`build/screenshots/prancha/praca_passeio.png` com uma cena de cada caminho. Mande ao Claude principal.

## Pronto quando

- Minijogo, régua e volta do passeio sem nenhum provisório; Vitor aprovou o piloto e a prancha.
- Testes PASS; `prompts.md` com todos os jobs e CU; registros feitos. Sem commit.

## Prompt pronto

> Você vai executar a **etapa 09 (Arte do passeio pelo Scenario)** do plano "Praça e mata" do jogo
> Tiro Adventure (Godot 4.7.2, `C:\Users\Vitor\Documents\ClaudeGame`). As etapas 00–08 estão prontas.
> Leia primeiro: `CLAUDE.md`; `docs/plans/praca_e_mata/README.md`; `docs/plans/praca_e_mata/etapas/ETAPA_09_arte_passeio.md`;
> a parte B do `02_INTERFACE_E_ARTE.md` (B1, B2, B3: folhas P1–P5 e P7) e as seções A1 e A3;
> `docs/plans/arte_fase1/README.md` (como as folhas foram feitas antes) e `tools/tiro_anim_art.py`.
> Use o Scenario MCP para gerar. **Pare depois do piloto P1** e me devolva as duas opções (caminhos dos
> PNGs e uma prancha lado a lado) para o Vitor escolher; não continue sem a escolha. Se o Scenario
> pedir `task_id`, pare e me pergunte. Sem commit, push ou publicação.
