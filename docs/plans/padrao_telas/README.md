# Padrão de telas

Pedido do Vitor (01/01/2027): "a gente ter uma ótima arquitetura de padrão de tela". Vale do começo do jogo até Dentinhos.
Situação: aplicado em todas as telas na branch `claude/project-thread-thboh7` (ele tocou "Aplicar em tudo"); nada publicado.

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
- **Segunda leva, barra:** Álbum (Capa, Anterior, Próxima, Sair), almanaque, lagoa, Crescimento e Dia e noite (`bar_tabs()` da página, posta pelo `FramePanel._place_bar`).
- **Segunda leva, caixa:** sementes, truques, Nina, pomar e Brincar, sempre acima das abas (`PopBox.tabs_top`).
- **Cozinha:** Habilidades mora no canto superior direito (`SkillsButton`); a barra ficou com quatro botões.

## Setas e X (regra dele, 01/01/2027)

- Tela cheia sai pelo **Sair** da barra de baixo. Nunca por X ou seta no alto.
- Submenu (aberto de dentro de outra tela) volta pela **seta** do canto de cima à esquerda: `BackArrow.make(pai, nome, ação, lugar)`.
  Numa folha: `content.set_meta("sheet_back", ação)` (Caderneta, detalhe de encomenda, treino da Nina).
- **X** só em pop-up, no canto de cima à direita: `PopBox.close_art/close_at`.
- Exceção: o X dos minijogos, que quer dizer "parar".
- Cartão de prato: nada abaixo de `KitchenCard.FOOT` (76) pode ter texto; ali moram estrelas, rostinho e o que falta.

## Tela nova

1. Cobre o alto? `ScreenBar.art/tab/place`. Não cobre? `PopBox` ou `FrameCard`.
2. Aviso só por `Notice.notify` ou `Events.toast_requested`; nunca um texto solto na tela.
3. Um caso novo em `tests/screen_map_shots.gd`, que fotografa todas as telas:
   `godot --path . --resolution 360x780 -s res://tests/screen_map_shots.gd -- --only=fogao,lugares --out=pasta`.
   Não abrem direito ali: `configuracoes`, `cerimonia`, `achado_faro`, `chuva_inicio`, `bolinha_inicio`.
