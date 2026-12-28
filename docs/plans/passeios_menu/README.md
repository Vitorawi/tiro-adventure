# Menu de passeios: "Vamos passear?"

Pedido do Vitor (27/12/2026): os balões da Praça apareciam por cima dos menus; e o menu de passeios precisava ser divertido, no estilo das telas novas, com os níveis claros e o máximo de passeios à vista. **Estado: publicado em 27/12/2026 com o OK dele.**

## Balões da Praça
As chamadas (Fonte, Passear, Trilha) e as marcas da sala ficavam em z 5, por cima de painéis em z 4. Agora nada da sala passa de z 4, e `RoomView.hush_balloons` apaga também as chamadas (grupo `world_callouts`) enquanto a caixa está aberta. Trava em `park_life_test`.

## A caixa
- `WalkBox` (`scripts/ui/walk_box.gd`): sobe por cima da sala sem escurecer, com a câmera chegando ao portão. Sair (`CloseBox`, na barra de baixo), puxar para baixo, tocar fora ou Esc fecham.
- **Palco** (`walk_stage.gd`): a Laís e o Tiro CORRENDO com os desenhos da corrida do Passear junto (`ui/leash/course/*_run_*`, que por isso ficam no `keep` do pacote do passeio); passeio só dele = ele sozinho; amigo em dupla atrás. O cenário anda em camadas de velocidades diferentes (`WalkStage.Backdrop` + `walk_scene.gdshader`): na Praça e na Rua das Flores, as camadas da própria corrida (`scene_`, `mid_`, `floor_`); nos outros, um desenho só, com o chão mais rápido dali para baixo de `SPLIT`. Fechado = a paisagem a lápis, parada.
- **Níveis**: uma patinha ilustrada para cada um dos dez, presas numa régua que enche até a de agora, dentro do balão creme das falas (`_paper`): bronze 1 a 3, prata 4 a 6, ouro 7 a 9, com coroa no 10; a de agora grande, as que faltam em creme. O desenho é o `LevelUi.medal`, o mesmo do palco, dos cartões, do começo do passeio e da volta. Tocar num nível diz o que ele traz (`level_text`).
- **Madeira**: a caixa tem desenho próprio (`ui/walks/box.webp`), bem redondo; `HEIGHT` do `WalkBox` e `BOX` da ferramenta andam juntos, e mais alta que 530 a faixa de aviso do alto cobre o título em 360×780.
- **Ação**: Passear junto (verde) e Deixar (laranja, com o relógio), nos mesmos botões da cozinha (`KitchenRecipe.Plate`). Fechado mostra o que falta (coragem ou passeios feitos), e o botão bloqueado diz o motivo.
- **Os nove passeios** ficam embaixo, todos ao mesmo tempo (`WalkCard_<id>`): cadeado = fechado, flor = ainda não foi, patinha = nível. Nos abertos o lugar passa e o Tiro corre, com o mesmo `Backdrop`.
- **Barra de baixo**: Treinar, Diário e Sair nos discos da cozinha (`KitchenPanel.tab_face`), no lugar das abas.
- Abre no passeio que está acontecendo, no pedido da história ou no caminho novo.
- Entradas: `WalksUi.build()`, `trail_panel()` e `detail_board(id)`. Saíram `walk_menu_ui.gd` e o detalhe em `leash_level_ui.gd`.
- `data/walks.json`: `order` (ordem de abrir) e `short` (nome do cartão). Passeio novo precisa dos dois e da cena. Regras, prêmios e save não mudaram.

## O diário

- Abre no botão Diário, na mesma caixa: o livro cai fechado no lugar do palco e a capa abre. Voltar (botão Passeios, Esc ou o gesto do celular) devolve o menu no passeio da folha.
- Virar a folha: tocar num cartão ou passar o dedo no livro.
- Esquerda: foto torta com fita, o lugar vivo e o Tiro correndo; passeios, melhores patinhas e recorde. Fechado = cena a lápis, cadeado e o motivo.
- Direita: achados a lápis ou coloridos (tocar diz o nome) e o raro, que ganha cor até a garantia. O lendário tem a folha dele, depois da última.
- Novidade: flor no botão e no cartão; a cor entra na frente da pessoa quando a folha assenta. Na primeira abertura não há flores, só a cor entrando folha por folha.
- Arquivos: `walk_diary_book.gd`, `walk_diary_page.gd` e a parte "O diário" do `walk_box.gd`. Sem arte nova.

## Arte
`tools/passeios_menu_art.py` monta `ui/walks/scene_*.webp` e `card_*.webp`. Quatro fontes novas do Scenario (12 créditos): feirinha `job_J2hwXdRNw5oBUQ9RpQtQDpJC`, prado `job_DLTLRkpXX84L6mkAC8wmvwAg`, clareira `job_qdc93pwHvKiLN3ZBN8NkBUiv`, morro `job_p3yBAVv5Pc75ibiZ1RGpYW48`. Patinhas dos níveis: `fonte/niveis.png` (`job_X6kk8BqsC96fcfYXk5Mqpf6n`). As outras cinco usam o cenário dos próprios passeios (as que melhoraram a corrida, em camadas: `LAYERED`).

## O que o Vitor disse
Primeira versão (27/12): "é esse o caminho", gostou de cada passeio ser uma fotinho; pediu usar a animação que já existe no jogo, com o fundo se mexendo, e os botões no padrão do resto. Feito na segunda versão. Depois dela (16:06): melhorar o ícone da régua de progresso e deixar a caixa toda mais confortável e arredondada, como os outros menus. Feito na terceira.

## Conferir
`tests/walk_box_shots.gd` (com tela; `-- --quadros=<pasta>` grava o filme). Testes: `leash_ui_test`, `leash_game_test`, `park_life_test`, `walk_return_ui_test`, `screens_together_test`. Falta o iPhone de verdade.
