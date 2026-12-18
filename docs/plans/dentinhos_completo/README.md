# Fase do Dentinhos completa (capítulos 12 a 17)

Pedido do Vitor (15/12/2026): "Vamos deixar esse capítulo 12 bem completo" → "Todo capítulo do Dentinhos".
A fase do Dentinhos vai do capítulo 12 (a coleira) ao 17 (o mirante, quando o Tiro vira Aventureiro).

## Regras de cada capítulo

1. **Um assunto por passo.** Cada coisa nova (lugar, botão, sistema) tem um passo próprio e uma lição do guia que
   aponta a interface de verdade (`week_tutorials.json`, `"late": true`), nunca explicação solta na conversa.
2. **Abertura e fecho.** O primeiro passo diz por que o capítulo existe; o último dá um fecho (foto, conquista,
   Para crescer).
3. **Nada some sem aviso.** Todo requisito do Aventureiro (Para crescer) é ensinado em algum passo.
4. **Textos atuais.** Falas conferidas com as regras de hoje (o susto é "Segurar", não carinho; passeio junto ou
   deixando ir).
5. **Lição presa à missão canônica.** `quest` da lição = a missão que `quest_unlocked` aceita (nunca um passo
   `shared_with`, que o guia ignora).
6. Prêmios pequenos (10–20 moedas por passo novo); nada de regra de coragem nova; `SAVE_VERSION` só sobe se o
   formato do save mudar (preferir contadores `stat` já existentes ou `progress.seen`).

## Requisitos do Aventureiro e onde são ensinados

| Requisito | Onde |
|---|---|
| Coleira (dar) | cap. 12, passo 1 (existe) |
| Coragem Aventureiro (70) | cap. 12, passo 6 (novo: a régua) e em todo passeio |
| 5 passeios / 4 caminhos | cap. 12 (1º passeio), cap. 13 (Rua das flores), cap. 14 (trilha) |
| 3 amigos com 1 coração | **cap. 13 novo** (petisco da Pipoca), Fred (14), Mel (15) |
| 5 truques | cap. 13 (Fala), cap. 17 (Rola) |
| Esperteza 3 | brincadeiras (cap. 13, Brincar junto) |
| Ração de crescimento 3 | **cap. 13 novo** (Para crescer mostra a lista) |
| Leite / ensopado | cap. 16 (existe) |
| Patinhas 5 | rotina diária (existe) |
| Graveto de mastigar (dar) | cap. 15 (existe; ganha lição do Dar) |

## Capítulo 12 — A coleira (aprovado pelo Vitor)

1. A primeira coleira (Laís) — existe.
2. Até a Praça (Laís) — existe.
3. **Conhecer a Praça (Laís, novo):** passeio guiado como o da casa (`home_tour`): aponta o portão dos passeios, a
   trilha (ainda fechada: "mais para frente"), o pet shop e o banco da comunidade, cada um com "Entendi".
   Conta `stat park_tour` (como `finish_home_tour`).
4. Uma amiga na Praça (Nina) — existe.
5. Primeiro passeio (Nina) — existe, com a lição `walk_choice` no painel.
6. **A coragem do Tiro (Nina, novo):** depois do passeio, a lição aponta a régua de coragem no painel Passeios e
   explica os degraus (o que abre cada um). Conta ao tocar na régua (`stat open:courage` ou `seen`).
7. **A foto do primeiro passeio (Laís, novo):** leva ao Álbum para ver a foto `h_first_walk` (como `lais_photo`).

**ATUALIZADO (16/12/2026): o passo `park_courage` e a lição `courage_strip` saíram (a coragem já aparece no Para crescer e na lição `growth_tour`); o capítulo 12 ficou com 6 passos.**

**FEITO (15/12/2026, local, sem commit):** passos `park_tour` (o 3º, ordem 17), `park_courage` (6º, ordem 40) e
`park_photo` (7º, ordem 50); `nina_meet` e a Nina só começam depois de `park_tour`. Lições `park_tour` (sequência de 2
paradas: `@place_walk`, `@place_trail`; o pet shop e o banco ainda não existem na Praça do capítulo 12, então só são
citados no texto), `courage_go` + `courage_strip` (3 Entendi sobre `CourageStrip`) e `photo_first_walk`
(`AlbumButton` → `AlbumCard_h_first_walk`); `walk_menu` perdeu o passo da coragem. Teste `praca_ch12_test`, capturas
`tests/praca_ch12_shots.gd` → `build/screenshots/praca_ch12/`. Ver `docs/ROADMAP.md`.

## Capítulo 13 — A Pipoca (proposta)

1. **Rumo ao Aventureiro (Laís, novo):** abre o Para crescer e mostra a lista do Aventureiro (o objetivo da fase).
2. A Pipoca (Nina) — existe.
3. Brincar junto — existe.
4. **Um petisco para a Pipoca (Nina, novo):** ensina "Dar petisco" na bandeja do amigo e o coração (requisito
   "3 amigos").
5. Fala, Tiro! — existe (com o quadrado de desenhar).
6. Rua das flores — existe; sem lição própria (a `walk_menu` saiu em 18/12/2026: o menu de passeios já se explica).

**FEITO (15/12/2026, local, sem commit):** passos `park_goal` (o 1º, Laís, ordem 5) e `park_treat` (o 4º, Nina, ordem 25); lições `growth_go` + `growth_tour` (três Entendi no Para crescer), `pipoca_treat` (aponta a Pipoca e o Dar petisco) e `walk_menu` com o cartão do caminho e o nível dele. O prêmio da bolinha (`park_duo`) traz 2 petiscos de cenoura. Teste `praca_ch13_test`, capturas `tests/praca_ch13_shots.gd` → `build/screenshots/praca_ch13/`. Ver `docs/ROADMAP.md`.

## Capítulo 14 — A trilha (proposta)

1. O Fred — existe (+ lição do petisco, 2º amigo).
2. **(16/12/2026)** A placa do Guia na Praça saiu. A Nina abre a trilha ("Um passeio novo: a trilha", `trail_walk`, Passear junto).
3. Até o Bosque — o passeio da trilha (depois do petisco do Fred).
4. **Conhecer o Guia e o Bosque (`park_forest_tour`):** o Guia só mora na Natureza e se apresenta lá; lição no Bosque: a coleta e as vagas.
5. Madeira — existe, ganha lição de coleta na bandeja da Natureza.
6. Pedrinhas — existe.

**FEITO (15/12/2026, local, sem commit):** passos `trail_fred_treat` e `park_forest_tour` (7 no total); lições `fred_treat`, `forest_tour`, `wood_gather`; contadores `forest_tour` e `gather_started`. Teste `praca_ch14_test`, capturas `tests/praca_ch14_shots.gd` → `build/screenshots/praca_ch14/`. Ver `docs/ROADMAP.md`.

## Capítulo 15 — Mãos à obra (proposta)

Mesmos passos de hoje, com lições novas: montar a bancada (compra no Sítio), fazer tábuas na bancada (painel da
estação), armazém, **dar o graveto ao Tiro** (Mochila → Dar, requisito do Aventureiro), caixote na carroça, vara de
molinete. A Mel ganha lição do petisco (3º amigo).

**FEITO (15/12/2026, local, sem commit):** passo novo `park_mel_treat` (Nina, ordem 75; `park_mel` passa a dar 2 biscoitos de aveia com leite, o favorito da Mel, porque o leite só vem no capítulo 16). Lições novas `bench_buy`, `plank_make`, `warehouse_buy`, `stick_give`, `reel_make` e `mel_treat`; `wood_order` e `mel_hi` conferidas. Os Ir da bancada abrem a receita já escolhida (`recipe:<id>`) e `cart_crate` leva à carroça no segundo objetivo (`goal_go`). Teste `praca_ch15_test`, capturas `tests/praca_ch15_shots.gd` → `build/screenshots/praca_ch15/`. Ver `docs/ROADMAP.md`.

## Capítulo 16 — Leite fresquinho (proposta)

Mesmos passos, com lições novas: montar o curral, comprar a primeira vaca, alimentar a vaca no cercadinho, pescar o
peixe grande para o ensopado. O Bolota explica que precisa da coragem Destemido.

**FEITO (15/12/2026, local, sem commit):** passo novo `farm_big_fish` (Bloblo, ordem 45, contador `fish_big`) entre o mingau e o ensopado; `lais_fish_stew` dá 2 picolés de banana com leite para o Bolota; a fala de `park_bolota` explica Valente (para o Bolota aparecer) e Destemido (o que o picolé dá). Lições `cow_barn_buy`, `cow_buy`, `wheat_plant`, `cow_feed`, `big_fish` e `bolota_treat`; `milk_dish` e `bolota_hi` conferidas. `farm_milk` ganhou `goal_go` (o leite leva ao curral). Teste `praca_ch16_test`, capturas `tests/praca_ch16_shots.gd` -> `build/screenshots/praca_ch16/`. Ver `docs/ROADMAP.md`.

## Capítulo 17 — O mirante (proposta)

1. Rola, Tiro! — existe (+ lição na Nina).
2. O mirante — existe; **fala corrigida** (o susto da bicicleta é "Segurar", não carinho) e lição no painel.
3. **Tudo pronto? (Laís, novo):** abre o Para crescer para conferir o que falta antes de crescer.
4. Um pequeno aventureiro — existe (cerimônia).

**FEITO (15/12/2026, local, sem commit):** passo novo `park_check` (3º, Laís, ordem 30, contador `growth_check`); fala do Mirante corrigida (segurar a coleira, não carinho). Lições `roll`, `lookout`, `growth_check_go` e `growth_check`. Teste `praca_ch17_test`, capturas `tests/praca_ch17_shots.gd` → `build/screenshots/praca_ch17/`. Ver `docs/ROADMAP.md`.

**O plano está concluído (capítulos 12 a 17).**

## Ordem de execução

Um capítulo por vez (os arquivos `quests.json`, `week_tutorials.json` e os testes da Praça são compartilhados).
Cada capítulo: dados + lições + teste novo que joga o capítulo pela interface + capturas.
