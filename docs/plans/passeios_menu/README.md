# Menu de passeios: "Vamos passear?"

Pedido do Vitor (27/12/2026): os balões da Praça apareciam por cima dos menus; e o menu de passeios precisava ser divertido, no estilo das telas novas, com os níveis claros e o máximo de passeios à vista. **Estado: pronto na branch, NÃO publicado.**

## Balões da Praça
As chamadas (Fonte, Passear, Trilha) e as marcas da sala ficavam em z 5, por cima de painéis em z 4. Agora nada da sala passa de z 4, e `RoomView.hush_balloons` apaga também as chamadas (grupo `world_callouts`) enquanto a caixa está aberta. Trava em `park_life_test`.

## A caixa
- `WalkBox` (`scripts/ui/walk_box.gd`): sobe por cima da sala sem escurecer, com a câmera chegando ao portão. X, puxar para baixo, tocar fora ou Esc fecham.
- **Palco** (`walk_stage.gd`): o Tiro e a Laís andando na paisagem do passeio escolhido; passeio só dele = ele sozinho; amigo em dupla vai atrás. Fechado = a paisagem a lápis (`walk_scene.gdshader`).
- **Níveis**: os dez numa fila; feitos coloridos, o de agora grande, os da frente a lápis. Tocar num nível diz o que ele traz (`level_text`).
- **Ação**: Passear junto (verde) e Deixar (amarelo). Fechado mostra o que falta (coragem ou passeios feitos), e o botão bloqueado diz o motivo.
- **Os nove passeios** ficam embaixo, todos ao mesmo tempo (`WalkCard_<id>`): cadeado = fechado, flor = ainda não foi, medalha = nível.
- Abre no passeio que está acontecendo, no pedido da história ou no caminho novo.
- Entradas: `WalksUi.build()`, `trail_panel()` e `detail_board(id)`. Saíram `walk_menu_ui.gd` e o detalhe em `leash_level_ui.gd`.
- `data/walks.json`: `order` (ordem de abrir) e `short` (nome do cartão). Passeio novo precisa dos dois e da cena. Regras, prêmios e save não mudaram.

## Arte
`tools/passeios_menu_art.py` monta `ui/walks/scene_*.webp` e `card_*.webp`. Quatro fontes novas do Scenario (12 créditos): feirinha `job_J2hwXdRNw5oBUQ9RpQtQDpJC`, prado `job_DLTLRkpXX84L6mkAC8wmvwAg`, clareira `job_qdc93pwHvKiLN3ZBN8NkBUiv`, morro `job_p3yBAVv5Pc75ibiZ1RGpYW48`. As outras cinco usam o cenário dos próprios passeios.

## Conferir
`tests/walk_box_shots.gd` (com tela; `-- --quadros=<pasta>` grava o filme). Testes: `leash_ui_test`, `leash_game_test`, `park_life_test`, `walk_return_ui_test`, `screens_together_test`. Falta o iPhone de verdade.
