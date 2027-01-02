# Padrão de telas

Pedido do Vitor (01/01/2027): "a gente ter uma ótima arquitetura de padrão de tela". Vale do começo do jogo até Dentinhos.
Situação: piloto pronto na branch `claude/project-thread-thboh7`; a troca do resto espera o OK dele.

## Os quatro tipos

| Tipo | Regra | Peça |
|---|---|---|
| Tela cheia (cobre o alto) | Barra de baixo igual à do jogo (`NavTab`). Até quatro botões no mesmo tamanho; com cinco ou mais, todos diminuem juntos. Sair é sempre o último, à direita | `ScreenBar` + `ScreenTab` |
| Pop-up | Caixa fechada no meio, entre o alto e as abas. Madeira escura arredondada, papel creme, título centrado, X no canto de cima à direita. Não escurece a tela | `PopBox` (medidas); `FrameCard`, `Sheet`, `HelpUi`, `StoryBook` já usam |
| Aviso (mensagem) | Sempre na faixa do alto, em qualquer tela | `Notice` (`node_on_screen`, `text_on_screen`; `TopNotice` é a faixa que flutua) |
| Pop-up de aviso | O mesmo pop-up, menor, com uma ação | `ModalCard`/`RewardSheet`, que usam a `FrameCard` |

Minijogo (Bolinha, Chuva, aula, show, Cozinhar junto, briga do peixe) não tem barra: só o X.
A conquista de momento continua sendo o ícone que voa ao rostinho.

## Mapa

- **Já tinham a barra do jogo:** Tiro, Mapa, Missões, Mochila, depósitos, Crescimento, Dia e noite, compra, galinheiro, conversa, almoço.
- **Barra convertida:** fogão (Cozinhar, Inventar, Habilidades), Livro, bancada e estações, banca, caixa do Feirante, Caderninho, caminho do quintal, passeios.
- **Pop-up convertido:** Lugares, Como fazer, História, Configurações, cartões (capítulo, truque, presente).
- **Falta a barra:** Álbum, almanaque, lagoa.
- **Falta a caixa fechada:** sementes, menu de truques, Brincar. Ver também a roda de comida e de banho.
- **Falta acertar:** nome da saída no código (CloseButton, CloseBox, Tab_sair, LakeExit, AlmanacBack...); X dos minijogos no mesmo canto.

## Tela nova

1. Cobre o alto? `ScreenBar.art/tab/place`. Não cobre? `PopBox` ou `FrameCard`.
2. Aviso só por `Notice.notify` ou `Events.toast_requested`; nunca um texto solto na tela.
3. Um caso novo em `tests/screen_map_shots.gd`, que fotografa todas as telas:
   `godot --path . --resolution 360x780 -s res://tests/screen_map_shots.gd -- --only=fogao,lugares --out=pasta`.
   Não abrem direito ali: `configuracoes`, `cerimonia`, `achado_faro`, `chuva_inicio`, `bolinha_inicio`.
