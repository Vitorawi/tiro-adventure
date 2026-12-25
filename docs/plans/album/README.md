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
- **Foto nova** = filme escuro com "Passe o dedo", a setinha e a mãozinha passando (a foto aparece por baixo dela e o filme
  volta). Passou o dedo, ela aparece; as estrelas saltam e a foto voa e cola na página.
- **Foto grande** = a foto (inclina com o dedo) e quatro estrelas: tocar numa que já tem mostra a foto daquele jeito, numa que
  falta, espia. No alto, "Pôr na Home" e o "?".
- **Melhorar = encher a estrela.** Embaixo da foto, uma estrela vazia num prato de madeira com os materiais em volta. Tocar faz
  cada material pular para dentro; cheia, ela treme, voa para a fileira e a foto muda. Nunca falha. Faltou alguma coisa: a
  plaquinha fica laranja e diz o que buscar.
- **Sorte = o trevo.** Paga em moedas; o trevo vai para o meio da foto e acende uma folha por vez: cada folha acesa vale uma
  estrela. Nunca tira as que já tem. Não é roleta (decisão antiga do Vitor).
- **Foto completa** = a estrela brilhando, sem botão nenhum.
- **Início** (casinha no rodapé) volta para a capa de qualquer página.
- **Quadro da Home**: a foto escolhida em "Pôr na Home" fica no quadro de madeira pendurado na parede do quarto, que é o botão
  do Álbum. Um lugar só: a nova entra no lugar da que estava. Quem já tem a moldura dourada na Casa vê a mesma foto lá.
- **Última folha** = a próxima página fechada e quando ela abre.
- Prêmios de coleção (foto completa, 5/15/30 raras, primeira holográfica) aparecem dentro do Álbum, sem cartão depois.

As estrelas são os níveis de antes: 1 Comum, 2 Brilhante, 3 Rara, 4 Holográfica. Custos, sorteio e garantias não mudaram.

## A aula e a trava

`lais_photo` (capítulo 2), um gesto por vez, sempre com a Laís na faixa e a mãozinha mostrando:

1. "Tirei fotos dele! Toque nesta." e passar o dedo para revelar.
2. "Dá para ter até 4! Toque na última para espiar.": a foto passa por Brilhante, Rara e Holográfica e volta.
3. "Agora encha a estrela! O que ela pede é presente meu.": o primeiro Melhorar.
4. "Este é o trevo da Sorte. Cada folha acesa vale 1 estrela!": a primeira Sorte, também de presente.
5. A foto cola na página: "Encha a página e ganhe a caixinha!".

Cada parte feita fica no save (`tutorial.gift_upgrade`, `more_done`): fechar o jogo no meio não repete o presente. **Quem já
tinha feito a aula antiga** não fica preso: todas as fotos abrem no painel de sempre, e só a da chegada (com 1 a 3 estrelas)
oferece os passos 2 a 4, pelo convite "Quer deixar uma foto mais bonita?"; o X fica à vista enquanto ela espera, e sair não
perde nada (`AlbumCard._may_leave`; provado em `album_book_test`, `_old_save`).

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
| A foto grande: revelar, espiar, a aula das estrelas e as animações | `game/scripts/ui/album_card.gd` (`AlbumCard`) |
| A estrela com os materiais e o prato do trevo | `game/scripts/ui/album_boost.gd` (`AlbumBoost`, nó `UpgradePanel`: `UpgradeButton`/`FetchButton`, `Cost_<item>`, `LuckButton`) |
| O trevo que acende | `game/scripts/ui/album_clover.gd` (`AlbumClover`) |
| O "?" | `game/scripts/ui/album_help.gd` |
| O quadro na parede da Home | `game/scripts/ui/album_button.gd` (`AlbumButton`, arte `ui/home/home_quadro.png`) |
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
  texto e tela e grava em `build/screenshots/album_book/`; `tests/home_frame_shots.gd` grava o quadro da Home.
