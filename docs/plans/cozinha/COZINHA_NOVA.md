# Cozinha nova (Cozinhar + Inventar em tela cheia)

Pedido do Vitor (25/12/2026): repensar toda a tela da cozinha, aproveitar o espaço, guiar para o que missão, Feirante e Tiro
pedem, e deixar o Inventar divertido como a caixa de sementes da horta. **Publicada a pedido do Vitor
(25/12/2026).**

Retornos dele, já atendidos: a fila tem de ser óbvia; precisa de espaço para dizer o que falta no prato; foto do prato menor
(as estrelas quase saíam do cartão); rostos inteiros na primeira linha de pratos.

## A tela (`KitchenPanel extends CookPanel`, só o fogão)
De cima para baixo, numa tela de 360 de largura ampliada para o aparelho, acima da barra de abas e sem o HUD:

1. **Varal** (`KitchenRail`): um bilhete por pedido, com o rosto de quem pediu, o prato e "0/2". Quem monta a lista é o
   `KitchenOrders` (missão, carroça, crescimento, desejo, amigos). Tocar leva ao prato certo, ou ao Inventar já no tipo.
   Pronto vira "Dar" ou "Levar". `short()` corta o nome que tem palavra maior que o papel.
2. **Tiro atrás da panela** (`KitchenPot`) e o **cartão da receita** (`KitchenRecipe`): nome, tempo e estrelas, um quadradinho
   por ingrediente ("tem 7" ou "falta 1") e a ação: Cozinhar + Junto, ou um botão só ("Ir à horta", "Pegar", "Fila cheia").
3. **Fila numerada** (`KitchenQueue`): "Fila 2/4"; o 1 fica no fogo com o tempo, depois "A seguir", "Espera" e "Livre"; o
   pronto diz "Pegar"; o trancado mostra cadeado e preço, e a compra (`BuyBalloon`) abre ali mesmo, com a cozinha aberta.
4. **Caixa de cartões** em páginas (`KitchenPager`, `KitchenCard`): pedidos na frente, depois o que dá para fazer. O que falta
   aparece no canto do cartão. Trancada só entra se é ela que estão pedindo. Mesmo prato por duas receitas = um cartão.
5. **Barra**: Cozinhar · Inventar · Livro · Habilidades · Sair.

**Inventar:** tocar ou puxar um ingrediente joga na panela; os tipos que podem sair acendem; estrela marca o que combina.
"Me dá uma ideia!" enche a panela com um prato que ainda não foi feito. Prato novo tem revelação (`NewDish`).

## Habilidades do cozinheiro (26/12/2026)
- **Botão** `SkillsButton` "Habilidades" na barra de baixo, entre Livro e Sair (pedido do Vitor: ao lado do Tiro ficava na
  cara dele). Selo "!" só quando há habilidade que a pessoa ainda não viu; nada de número, que parecia aviso. O cozinheiro do Livro (`ChefCard`) leva ao mesmo lugar: `RecipeBookUi.open_kitchen("skills")`.
- **Página** `KitchenSkills` (`kitchen_skills.gd`), na própria cozinha (`KitchenPanel.go_skills(ligado, id)`), sem janela por
  cima: em cima o nível, a barra e a próxima; no meio o Tiro e o cartão `SkillCard` com uma demonstração que se repete
  (`Demo`), uma frase (`recipe_book.json → chef[].skill.short`) e quanto falta; "Ganhe" (`Earn_cook/together/new`) leva a
  cozinhar; embaixo as nove medalhas `Skill_<id>`. Voltar sai das habilidades sem fechar a cozinha.
- **Desenhos** do Scenario em `ui/kitchen/skill_*.png`; `KitchenSkills.skill_art(id)`.
- **Aviso de conquista, no jogo todo** (`Notice`, tipo `gold`): sempre a faixa dourada do alto, nunca a pílula de texto. Com a
  faixa da home livre, é nela; com uma tela por cima, é a `GoldNotice`, igual, no mesmo lugar. `notify("gold", texto, desenho,
  ação, {"tag": plaquinha, "btn_text": "Ver"})`. Coragem, nível da Natureza e vara nova usam o mesmo.
- **Tempo na fila**: o anel saiu; fica o prato, a chama com o tempo e a borda do cartão que enche.
- Teste `kitchen_skills_test` (`-- --shots`); filme `tests/kitchen_skills_film.gd`.

Nenhuma regra nova: tudo passa por `GameState.cook_many/cook_known_dish/cook_invented/collect`. `SAVE_VERSION` não mudou.

## Ligações com o resto do jogo
- `CookPanel.open("stove")` cria a `KitchenPanel`. As outras estações seguem no `CookPanel`.
- `room.gd`: com `KitchenPanel.covering()` a sala some por trás, mas não fecha a cozinha.
- `main.gd`: `notice_bottom` usa `notice_line()` (os avisos ficam acima dos tipos); trocar de aba fecha a cozinha.
- Guias: `week_tutorial.gd._invent_target` pergunta à tela (`tutorial_rect`: `inv_slot`, `inv_milk`, `inv_picker`, `inv_cook`).
- Arte: `tools/cozinha_nova_art.py` -> `assets/sprites/ui/kitchen/`, no pacote principal (`packs.json`).
- Textura usada dentro de `_draw` passa por `KitchenFx.art()`: com `load()` direto ela é solta e sai em branco.
- `card_pager.gd` e `page_card.gd` são os da banca nova. O cartão da cozinha tem o tamanho dele (`KitchenCard.BOX`, 94×100), porque o da banca cresceu.

## Testes
- `kitchen_test`: o caminho do jogador com toque de verdade, do começo aos capítulos 4, 9 e 12, e medidas de tela.
  Filme: `tests/kitchen_film.gd` (quadros). Capturas: `-- --shots` (rodar com `--resolution` 360x737, 390x844 e 412x915) em `build/screenshots/kitchen/`.
- `kitchen_rules_test`: lista por capítulo, estrelas, prato novo, fila cheia sem perder nada, compra de espaço, HUD e Junto.
- `invent_lesson_test`: a lição do Inventar. `cook_dishes_test` ficou só com o motor e `cook_v2_test` com as peças `cv_*`.

## Sobrou
- `CookInvent`, `CookInventPicker` e a casca compacta do `CookPanel` não aparecem mais no fogão. Dá para tirar depois que as
  telas em andamento forem juntadas (mexe no arquivo que as outras estações usam).
- Caixa de petiscos, lanche do piquenique e peixe com ervas ainda têm ícone pequeno de pixel.
- Falta ver no iPhone de verdade.

## Gosto do Tiro e tipo escolhido (01/01/2027)

**Receitas mais claras e primeira papinha guiada (01/01/2027, só na branch `claude/project-thread-qc0jrj`, em cima da 0.1.5).** Pedidos do Vitor (itens 16 a 20 da lista dele). (1) Prato que o Tiro já comeu leva o rostinho do gosto no cartão da cozinha e na lista do Livro, e a receita aberta diz com palavras (`DishTaste`: "Comeu e ama!", "Comeu e gostou", "Comeu: mais ou menos", "Comeu e não gostou", "Ainda não comeu"); conta única em `GameState.dish_taste(id)`, textos em `BookModel.taste_words`. (2) No Inventar, o tipo tocado MANDA (`KitchenPanel.chosen_type`): a caixa só mostra o que vai naquele prato, o que não serve volta da panela e a ideia do Tiro respeita o tipo; tocar de novo no tipo solta, e sem tipo escolhido segue como era. (3) Mãozinha perto da borda entra na diagonal e inteira: `GuideHand.fit_lean` (vale em todo guia e na `CookHelp`); passe o gesto inteiro em `spots`, para ela não virar no meio. (4) A primeira peça da pinça espera exatamente em cima do lugar e cai sempre certa. (5) Na aula (`CookTogether._guided()`), o cartão final só tem Dar ao Tiro: voltar não sai. `SAVE_VERSION` 47. Filme `tests/first_mash_film.gd`. (6) O bilhete da caixa do Feirante é um papel inteiro na largura da tela, e os outros pedidos do varal ficam em páginas com setinha (`KitchenRail.turn`): nenhum bilhete fica cortado, na cozinha nem na oficina. Antes e depois em `tests/box_shots.gd -- --only=cozinha`.
