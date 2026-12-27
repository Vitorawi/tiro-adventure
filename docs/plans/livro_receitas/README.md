# Livro de receitas (27/12/2026)

Pedido do Vitor: refazer o livro com o layout da cozinha, aproveitando a tela sem o Tiro, divertido, e que dê vontade de criar pratos.
Aprovado em protótipo (oito versões) às 10:43 de 27/12/2026: "Gostei". Publicado a pedido dele no mesmo dia.

## O que ele quer e o que recusou
- Quer: ver tudo o que já fez, o progresso de TODAS as papinhas até virar mestre, quantas e quais fez, as cinco melhores com estrelas e
  quantidade, o botão claro "Ver todas as receitas", o desenho a lápis que ganha cor, e tipo de prato bem separado de ingrediente.
- Recusou: varal no alto do livro, "12 de 12", só desafios, um prato por desafio, adivinhar clicando, desenho que treme aos pulinhos,
  pratos de tamanhos diferentes, conteúdo perto da borda da página.

## Como é
- **Abertura de um tipo:** à esquerda, o tubo de caldo sobe pelos cinco títulos (Aprendiz, Ajudante, Cozinheiro, Chef, Mestre); o de
  agora fica num cartão dourado e o próximo diz quanto falta. À direita, quantas já fez, a mais feita e as cinco melhores.
- **Lista:** 24 pratos por folha dupla (três fileiras nas telas muito baixas), todos na mesma moldura. Os que faltam ficam a lápis no fim.
- **Ingrediente na caixa:** filtra (dá para juntar dois). Os que faltam mostram esse ingrediente já pintado e buraquinhos no resto.
- **Receita:** o que leva, quanto tem, Cozinhar, Junto ou o caminho até o que falta. A que falta mostra só o que já se sabe e leva a
  Inventar, com esses ingredientes na panela. Receita secreta com pista mostra onde está o próximo pedaço.
- **Prato novo:** na visita seguinte ele ganha cor em pinceladas, cai no tubo, o caldo sobe e, se for o caso, o título muda. Um toque pula.

## Regras (`recipe_book.json → titles`, `RecipeTitles`, `GameState`)
- Conta o prato DIFERENTE já feito, com receita ou inventado; repetir um ingrediente não faz outro prato (`GameState.recipe_made`).
- Metas: papinha 1/5/15/30/60, petisco e sopinha 1/5/12/25/50, biscoito e mingau 1/4/10/18/30.
- **Chef e Mestre dão uma receita secreta** daquele tipo (`gifts`; dez pratos novos com nome em `dishes.json`, `secret`). Ela entra no livro
  aberta, com nome e ingredientes, e só conta para o título depois de feita. Quem já tinha inventado aquele prato não recebe outro.
- `week.recipe_book.titles` = títulos já entregues; `shown` = quantos pratos o livro já mostrou. Campos a mais, `SAVE_VERSION` 47.
- Título novo fora do livro: aviso dourado com "Ver" (`Events.recipe_title_up`), depois que a cozinha termina de mostrar o prato.

## Onde está
| O quê | Arquivo |
|---|---|
| Tela, navegação e festa | `scripts/ui/recipe_book_panel.gd` (`RecipeBookPanel`) |
| Livro e folha que vira | `scripts/ui/recipe_book/book_pages.gd` |
| O que está escrito nas folhas | `scripts/ui/recipe_book/book_spread.gd` |
| Prateleira e caixa | `scripts/ui/recipe_book/book_cards.gd` (num `CardPager`: tipo ou ingrediente novo abre outra página) |
| Pratos (um montado por quadro, guardados) | `scripts/ui/recipe_book/book_dish.gd`, `DishArt.compose_page/compose_marks` |
| Consultas | `scripts/ui/recipe_book/book_model.gd` |
| Arte | `tools/livro_receitas_art.py` → `ui/recipe_book/` (`book`, `leaf`, `rack`, `title_<tipo>_<1 a 5>`) |
| Protótipo | `tools/art/livro_receitas/prototipo/` |

A barra de baixo é a da cozinha (`KitchenPanel.kitchen_tabs/tab_face`). Aberto por ela, o livro a cobre e a devolve (`go_focus`); aberto
pela Mochila ou pelo caderno, "Sair" volta para lá. Tipo de prato novo: `dishes.json`, um bloco em `titles`, cinco tigelas `title_*`.

Testes: `recipe_book_test`. Capturas com medidas: `tests/recipe_book_shots.gd`. Filme: `tests/recipe_book_film.gd`.

## Ficou de fora
- Os níveis de maestria de cada prato (Praticada, Dominada, Especialidade) seguem valendo, mas não aparecem mais no livro.
- Guardado para depois (commit 6bc8cd50): adivinhar pela montagem e dicas em cartinhas.
- Conferir no iPhone de verdade.
