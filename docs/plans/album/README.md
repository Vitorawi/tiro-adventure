# Álbum novo: o caderno de fotos do Tiro

Pedido do Vitor (25/12/2026): repensar o Álbum inteiro e o menu de melhorias, que tinham informação demais; usar a tela
toda, inclusive a parte de cima; deixar divertido, amigável e fácil de ver o que falta e o que fazer; melhorar o tutorial
e **não deixar abrir nenhuma foto antes da missão do tutorial**, para não bugar.

## Como é

- **Caderno em tela cheia**, sem HUD e sem abas. A página vira seguindo o dedo.
- **Capa e índice** na primeira folha (com duas páginas abertas ou mais): a foto escolhida e uma etiqueta por página com
  `n/m`; bolinha vermelha = foto nova ou caixinha esperando; ✓ = caixinha já aberta.
- **Páginas de 4 a 6 fotos** (`album.json → pages`, 11 páginas para as 56 fotos). A trilha no alto tem uma bolinha por foto e
  a caixinha no fim: página cheia, caixinha aberta (35 moedas).
- **Foto que falta** = o desenho dela a lápis com o que fazer (`photos[].album.todo`). Tocar troca a faixa de baixo: quem pede
  (`who`), a frase (`say`) e o Ir. Não há mais segredo, "???" nem lupa.
- **Foto nova** = filme escuro. Passe o dedo e ela aparece; as estrelas saltam e a foto voa e cola na página.
- **Foto grande** = a foto (inclina com o dedo), quatro estrelas (tocar numa que já tem mostra a foto daquele jeito) e um
  painel só: o que a próxima estrela pede e **um botão** (Melhorar ou "Buscar pedra"). Do lado, a Sorte (moedas; nunca perde
  estrela). No alto, "Capa".
- **Última folha** = a próxima página fechada e quando ela abre.
- Prêmios de coleção (foto completa, 5/15/30 raras, primeira holográfica) aparecem dentro do Álbum, sem cartão depois.

As estrelas são os níveis de antes: 1 Comum, 2 Brilhante, 3 Rara, 4 Holográfica. Custos, sorteio e garantias não mudaram.

## A aula e a trava

`lais_photo` (capítulo 2): "Tirei fotos dele! Toque nesta." → "Passe o dedo nela para revelar!" → "Ficou linda! Agora ela mora
no Álbum." → "Encha a página e ganhe a caixinha!". Uma foto só, um gesto só. A Sorte saiu da aula; o primeiro Melhorar é
presente e só aparece quando a pessoa já junta os materiais.

A trava mora na regra, não na tela: `GameState.open_photo_card_error` recusa qualquer foto enquanto `album_unlocked()` for
falso (a da chegada só abre com o Álbum disponível, `album_available()`). Então vale para toda entrada: botão, aviso,
boas-vindas, Casa. Nunca prende ninguém: está livre quem já fez a aula, já recebeu a missão, não tem a foto da chegada ou já
tinha aberto outra foto. Quem fechou o jogo no meio da aula, com a foto já revelada, tem a aula dada por cumprida ao abrir.

## Onde está

| O quê | Arquivo |
|---|---|
| Entrada (`open("" \| página \| foto)`, `is_open`, `close`, selo do botão) | `game/scripts/ui/album_screen.gd` |
| O caderno: folhas, virada, faixa, aula, caixinha | `game/scripts/ui/album_book.gd` (`AlbumBook`, nó `AlbumScreen`) |
| Uma folha: capa, página de fotos ou folha fechada | `game/scripts/ui/album_page.gd` (`AlbumPage`) |
| A foto grande: revelar, Melhorar, Sorte, estrelas, capa | `game/scripts/ui/album_card.gd` (`AlbumCard`) |
| Regras: trava, páginas, caixinha, dicas | `game/autoload/game_state.gd` (`album_*`, `photo_hint`, `claim_album_page`) |
| Dados | `game/data/album.json` (`pages`, `photos[].album`, `cards.rewards.page`) |
| Arte | `tools/art/album_v3/fonte/` → `tools/album_v3_art.py jogo` → `ui/album/book/` e `ui/album/sketch/` |

Foto nova no catálogo: acrescente em `photos` (com `album {todo, who, say}`), ponha o id numa página, gere o desenho a lápis
com `tools/album_v3_art.py jogo` e rode o `--import`. O `content_test` reclama se faltar alguma coisa ou se a frase não couber.

Sem formato novo de save: a caixinha é um recibo (`album:page:<id>`), e as lupas antigas são ignoradas ao carregar.

## Testes e capturas

- `album_lock_test` (trava, saves de antes, páginas, caixinha), `album_book_test` (a tela inteira por toque), `photo_hints_test`
  (o que falta e o Ir), `photo_rarity_test`, `album_rewards_test`, `album_test`, `album_secrets_test`.
- `tests/album_book_shots.gd` (sem `--headless`; `-- --only=aula,capa,todas,falta,carta,sorte,caixinha,presente`) mede alvo,
  texto e tela e grava em `build/screenshots/album_book/`.
