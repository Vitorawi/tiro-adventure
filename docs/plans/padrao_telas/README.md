# Padrão de telas

Pedido do Vitor (01/01/2027): "a gente ter uma ótima arquitetura de padrão de tela". Vale do começo do jogo até Dentinhos.
Situação: aplicado em todas as telas na branch `claude/project-thread-thboh7` (ele tocou "Aplicar em tudo"); nada publicado.

## Antes de tudo: a tela precisa mesmo cobrir o menu do jogo?

Correção dele (02/01/2027), vendo Álbum, almanaque e lagoa com barra própria: "Essas não precisavam ser full screen né.
Podiam ter o menu padrão em baixo mesmo e ter os ícones na tela onde fizer sentido, não é para transformar tudo full screen."

- **Na dúvida, o menu do jogo fica** (Tiro, Mapa, Missões, Mochila). Os botões da tela moram dentro dela, perto do que
  mexem, e o canto de cima à esquerda tem a seta de voltar. Tocar numa aba do jogo também sai.
  É assim em: Álbum, almanaque, mapa da lagoa, Crescimento, Dia e noite, almoço, depósitos.
- **Barra própria com Sair só** quando a tela é um lugar de trabalho com várias seções que se trocam o tempo todo:
  fogão, Livro, bancada e estações, banca e caixa do Feirante, Caderninho, caminho do quintal, passeios.
- **Sem menu nenhum:** só minijogo em andamento (inclusive a pescaria; o mapa da lagoa tem o menu).

Tela em `Main` com z 4 recebe o dedo antes das abas: corte a área de toque em `ScreenBar.tall(largura)`.

## Os quatro tipos

| Tipo | Regra | Peça |
|---|---|---|
| Tela cheia, lugar de trabalho | Barra de baixo igual à do jogo (`NavTab`). Até quatro botões no mesmo tamanho; com cinco ou mais, todos diminuem juntos. Sair é sempre o último, à direita | `ScreenBar` + `ScreenTab` |
| Pop-up | Caixa fechada no meio, entre o alto e as abas. Madeira escura arredondada, papel creme, título centrado, X no canto de cima à direita. Não escurece a tela | `PopBox` (medidas); `FrameCard`, `Sheet`, `HelpUi`, `StoryBook` já usam |
| Aviso (mensagem) | Sempre na faixa do alto, em qualquer tela | `Notice` (`node_on_screen`, `text_on_screen`; `TopNotice` é a faixa que flutua) |
| Pop-up de aviso | O mesmo pop-up, menor, com uma ação | `ModalCard`/`RewardSheet`, que usam a `FrameCard` |

Minijogo (Bolinha, Chuva, aula, show, Cozinhar junto, briga do peixe) não tem barra: só o X.
A conquista de momento continua sendo o ícone que voa ao rostinho.

## Mapa

- **Já tinham a barra do jogo:** Tiro, Mapa, Missões, Mochila, depósitos, Crescimento, Dia e noite, compra, galinheiro, conversa, almoço.
- **Barra convertida:** fogão (Cozinhar, Inventar, Habilidades), Livro, bancada e estações, banca, caixa do Feirante, Caderninho, caminho do quintal, passeios.
- **Pop-up convertido:** Lugares, Como fazer, História, Configurações, cartões (capítulo, truque, presente).
- **O padrão é a navegação, não o miolo** (02/01/2027: "o álbum ficou feio com esses containers marrons, era bem mais
  bonito antes e clean"). Tela de papel (Álbum, almanaque) continua papel limpo: plaquinhas claras, fotos coladas, nada
  de caixa de madeira marrom por dentro. A madeira é da borda dos pop-ups e das telas de trabalho.
- **Com o menu do jogo e seta:** Álbum (Capa, setas e bolinhas de página no pé do livro), almanaque (abas dos fundos na
  lateral), mapa da lagoa (Almanaque e Ajuda no alto, `BackArrow.corner`), Crescimento e Dia e noite.
- **Segunda leva, caixa:** sementes, truques, Nina, pomar e Brincar, sempre acima das abas (`PopBox.tabs_top`).
- **Cozinha:** Habilidades mora no canto superior direito (`SkillsButton`); a barra ficou com quatro botões.

## Setas e X (regra dele, 01/01/2027)

- Tela com barra própria sai pelo **Sair** dela. Nunca por X ou seta no alto.
- Tela com o menu do jogo embaixo sai pela **seta** do alto (ou tocando numa aba).
- Submenu (aberto de dentro de outra tela) volta pela **seta** do canto de cima à esquerda: `BackArrow.make(pai, nome, ação, lugar)`.
  Numa folha: `content.set_meta("sheet_back", ação)` (Caderneta, detalhe de encomenda, treino da Nina).
- **X** só em pop-up, no canto de cima à direita: `PopBox.close_art/close_at`.
- Exceção: o X dos minijogos, que quer dizer "parar".
- Cartão de prato: nada abaixo de `KitchenCard.FOOT` (76) pode ter texto; ali moram estrelas, rostinho e o que falta.

## Tela nova

1. Lugar de trabalho com várias seções? `ScreenBar.art/tab/place`. Outra tela grande? Menu do jogo + `BackArrow`. O resto: `PopBox` ou `FrameCard`.
2. Aviso só por `Notice.notify` ou `Events.toast_requested`; nunca um texto solto na tela.
3. Um caso novo em `tests/screen_map_shots.gd`, que fotografa todas as telas:
   `godot --path . --resolution 360x780 -s res://tests/screen_map_shots.gd -- --only=fogao,lugares --out=pasta`.
   Não abrem direito ali: `configuracoes`, `cerimonia`, `achado_faro`, `chuva_inicio`, `bolinha_inicio`.
