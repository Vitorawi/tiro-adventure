# E1a — A base da home no jogo

**Situação (24/12/2026): aprovada pelo Vitor ("pode começar a colocar a home no jogo"), em andamento no worktree `home`. Nada publicado.**

Objetivo: a aba Tiro do jogo fica **igual ao protótipo** nas cenas "Normal", "Presente" e "Noite". Mesmas regras de cuidado, comida,
história e save (`SAVE_VERSION` 47 não muda). O carregamento, a caixinha e o primeiro dia são da E1b.

## Fontes da verdade

- Medidas, cores, cantos, sombras e tempos: `build/home_prototipo/index.html` (CSS) e `build/home_prototipo_fontes/app.js` (lógica legível).
- Como deve ficar: `build/screenshots/home_ajustes_hoje_x_nova.png` (telas de borda amarela) e `build/home_prova_godot/comparacao.png`.
- A mesma cena já feita em Godot, com contas conferidas a 0,5 px: `build/home_prova_godot/project/` (`main.gd`, `speaker_strip.gd`,
  `food_wheel.gd`, `bake.py` com as peças de sombra/painel). **Aproveite esse código**; no jogo ele usa `HomeAnim` no lugar de `Css`+`Anim`
  e `Label` + `HomeText.fit` no lugar de `CssText`.
- De onde sai cada desenho: `build/home_prototipo_fontes/pieces.py`, `icons.py`, `icons2.py`, `wheel.py`.

## Regras comuns

- Largura lógica nunca menor que 360 e altura nunca menor que 780 (stretch `expand`): em telas largas a largura passa de 360. Nada fixo
  em 360: o que é da direita conta da borda direita, cuidados e roda ficam no centro.
- Só mexer em `position`/`scale`/`rotation`/`modulate` por quadro. Nada de criar nó, carregar arquivo ou refazer `Label` durante animação.
- Tempos e curvas do protótipo por `HomeAnim` (`scripts/ui/home_anim.gd`); com `Motion.reduced` tudo vai direto ao fim (já embutido nele).
- Textos: `HomeUi.text` + `HomeText.fit` (`scripts/ui/home_text.gd`). Nenhum texto abaixo de 12 px. Alvo de toque ≥ 44 px, mesmo que o
  desenho seja menor. Um botão verde por tela. Sem "✓" em texto (a fonte não tem): use o desenho.
- Arte: peças novas em `game/assets/sprites/ui/home/home_nova_<nome>.png` (assim `HomeUi.pic(host, "nova_<nome>", rect)` funciona), em 3x do tamanho
  final, mipmaps ligados. Fontes que não estão no git vão para `tools/art/home/`; o recorte vira script em `tools/`. Peça que já
  existe no jogo é reaproveitada, não copiada. No fim, `py -X utf8 -I tools/web_lossy_imports.py` e `--import`.
- Não mudar `Hud.HEIGHT`, `SHEET_TOP`, `ROW1_TOP`, `ROW2_TOP`, `ROW2_HEIGHT`, `SIDE` (folhas, painéis e minijogos usam).
- Nó que teste, guia ou outra tela procura pelo nome continua com o nome (tabela abaixo). O que saiu some de verdade: sem nó
  escondido "por compatibilidade"; os testes acompanham.

### Nomes combinados entre as partes

| Nome | O que é | Dono |
|---|---|---|
| `HudAvatar` | retrato redondo com o anel (alvo do que voa até ele) | topo |
| `CoinsPill`, `CoinsLabel`, `SettingsButton`, `DevButton` | como hoje, em outro lugar | topo |
| `NextStep` | a faixa inteira (é o botão que abre o cartão do passo) | topo |
| `StepGo` / `StepClaim` / `StepSpace` | o botão da faixa: Ir / Pegar / Espaço | topo |
| `CareRow` | a fileira de cuidados | cuidados |
| `FoodButton`, `Care_sponge`, `BrushTile`, `Care_ball`, `SleepButton` | os cinco botões | cuidados |
| `WakeButton` | "Acordar" (só dormindo) | cuidados |
| `MealDay` | selo do sol/lua no canto do `FoodButton` (só mostra) | cuidados |
| `AskBubble` | a nuvem do pedido; dentro, um botão por tipo e só um visível | cuidados |
| `GrowBubble`, `GiveGift`, `MealBubble`, `NeedBubble`, `WishBubble`, `CollectWalk` | os seis pedidos possíveis | cuidados |
| `MoodBubble` / `MoodLabel` | a fala curta dele (texto) | cuidados |
| `AlbumButton` / `AlbumNewBadge` | o quadro na parede | cuidados |
| `ManualButton` / `NotebookNewBadge` | o caderninho na estante | cuidados |
| `FoodMenu`, `Care_<comida>` | a roda e cada prato | roda |
| `MealToday` | sol e lua à esquerda da roda; toque abre a folha Hoje | roda |

Saem: `HudProfile`, `GrowthReadyAlert`, `AvatarAsk`, `XpRing`/`LevelBadge`/`XpBar`, `show_level_popover`, `NeedsPanel`, `CareButton`, `CareWheelOpen`, `CareAsk`,
`HungerBowl`, `PhotoLine`, `TutorialMealBowl`, `PlayGrowthTimer`, `FoodPicker`.

## Parte 1 — Topo, faixa e avisos

Arquivos: `hud.gd`, `next_step.gd`, `quest_guide.gd`, `notice.gd`, `main.gd`, `worlds_screen.gd` (só o que usa `next_step`), `step_card_ui.gd` (só se precisar), novo
`speaker_strip.gd`; `data/npcs.json` (campo `strip`).

**Linha 1, encostada na direita** (medidas em 360): engrenagem x 157 y 12 (35×36), moedas x 198 y 17 (86×27), retrato x 290 y 8 (62 px) com a conta
"4/13" embaixo (40×18, y 58). Sem moedas (antes do capítulo 2), a engrenagem encosta no retrato. `DevButton` pequeno embaixo da
engrenagem, fora da faixa. Vale nas quatro abas.

**Retrato:** um pedacinho aceso por passo do crescimento (`growth_info`, a mesma conta de hoje), desenhado por código (`ring` do app.js), redesenhado só
quando muda; passo novo dá o pulinho e as faíscas; tudo pronto fica verde. Sem próxima fase: anel inteiro dourado, sem conta. Tocar abre
`GrowthUi.open()` direto.

**Faixa** (só na aba Tiro; x 8, y 86, altura 58, largura da tela − 16 até 400): balão, cor de fundo e busto de quem fala saindo por cima, plaquinha com o
nome, frase, contagem e um botão. Some e volta pelas mesmas regras da linha 2 (`set_row2_shown`, `set_row2_blocker`).
- Quem fala: `npcs.json → <npc>.strip` = `{bust, tint: [claro, escuro], tag}`; Laís, vovó, Nina e Feirante com as cores do app.js (`WHO`) e os desenhos
  `ui/stage/char_<npc>.png`. Sem busto (o Guia), o retrato dele num disco no mesmo lugar.
- Frase: `goals[].label` do objetivo da vez; se nem no menor tamanho couber em 2 linhas, o nome da missão. Tamanhos 17, 16, 15, 14.
- Contagem: alvo de 2 a 6 vira desenhos do objetivo (feitos coloridos, os outros apagados); de 7 em diante, "n/m"; alvo 1, nada.
- Botão: Pegar quando pronto (a entrega de hoje, `ProgressionUi.claim_quest_fx`); Ir leva ao mesmo destino do Ir do mini-cartão;
  depósito cheio = Espaço (o mesmo destino de "Liberar espaço"). Tocar no resto da faixa abre o mini-cartão (`StepCardUi`), como hoje. O
  estado `challenge` (só faltam as patinhas) continua abrindo o cartão do desafio.
- Movimento: `flip`, `rise`, `talk` do app.js. Troca de pessoa = um abaixa, o outro sobe; mesma pessoa = pulinho; só a contagem mudou = só o
  desenho novo salta. Várias mudanças no mesmo quadro viram uma troca só.

**Avisos na aba Tiro:** a mesma faixa vira, mostra (ícone grande no lugar do busto) e volta ao passo; sem passo ativo, ela entra, mostra e sai. Erro =
balão levemente avermelhado e um tremidinho; conquista = dourado com faíscas; toque no aviso faz o que o aviso já fazia. Texto comprido
diminui até 13 e, se preciso, o balão cresce para baixo. Fila, prioridade, repetição e silêncio nos minijogos continuam os do `Notice`.
Com folha, painel ou cartão aberto, e nas outras abas, o aviso continua embaixo como hoje. Com a roda de comidas aberta
(`set_row2_blocker("food_wheel", true)`) a faixa aparece só para o aviso.

**Casca:** `snap_2d_transforms_to_pixel` desligado na aba Tiro e ligado nas outras (senão a flutuação anda aos saltos). O botão "Nova versão!" não pode
cobrir a faixa nem o balão do Tiro.

## Parte 2 — Cuidados, balão, parede e noite

Arquivos: `pet_screen.gd/.tscn`, `pet_care_tray.gd`, `pet_backdrop.gd`, `care_choice_window.gd`, `photo_line.gd` (vira o quadro), `meal_ui.gd` (selo do dia), `lesson_guide.gd`,
`week_tutorial.gd`, `data/week_tutorials.json`, `card_viewer.gd` e `album_tutorial.gd` (só as palavras do varal), `game_state.gd` (só `feature_photo*`),
`data/album.json` (`featured_slots`).

**Mundo:** quarto, sombra, Tiro, quadro, estante e balão num nó só, que sobe inteiro (`set_lift`) mexendo em uma posição. Patas em altura − 182.

**Cuidados** (`CareRow`): botões 64×65, topo em altura − 178, espaço 26/18/6 com até 3/4/5 botões, centrados. Moldura, tanque que enche e esvazia com a
ondinha (`--v`), desenho no meio. Sem legenda. Níveis: Comida = fome, Banho = higiene, Brincar = felicidade, Dormir = energia, Escovar = tempo
desde a última escovada. Só o do pedido atual pulsa (`hot`). Botão liberado pela história entra pulando (`show`). As regras de quem aparece são as
de hoje (`_disc_open`, `_care_unlocked`, escovinha).
- Tocar faz o que o disco fazia; arrastar a partir do próprio botão usa os gestos que já existem (`press_item`/`move_item`/`release_item`). Soltar fora
  devolve o desenho ao botão. A janelinha de opções (xampu, copinhos) abre logo acima da fileira.
- `StoredLid` (refeição guardada) no canto esquerdo do `FoodButton`; `MealDay` no canto direito: sol ou lua da metade atual e, depois de comer, o ✓
  verde; só existe com `food_clock_on()`.

**Balão do Tiro** (`AskBubble`, à esquerda da cabeça: x 8, topo da cabeça − 76, 104×94): um pedido por vez, nesta ordem: pode crescer → presente →
comida (hora da refeição ou fome) ou a necessidade mais baixa que esteja pedindo → desejo → achados do passeio. Só pede cuidado com o botão já
liberado. Dormindo ou passeando, nada. Troca: some em 180 ms, espera, salta em 420 ms.
- Crescer abre o Para crescer; presente entrega (`GrowthUi.give`); comida abre a comida; banho, brincar e sono fazem o cuidado; desejo abre o
  cartão de hoje (`WishCard`); achados fazem o que o `CollectWalk` faz. Crescer, Dar e Guardar levam a pílula verde embaixo do desenho.
- Fala (`MoodBubble`): balão de texto com rabinho no mesmo canto, por 3,5 s, no lugar da nuvem: `Events.tiro_said`, toque nele e carinho. O
  humor não aparece mais sozinho nem fica nos pés.

**Parede e estante:** `AlbumButton` é o quadro (74×84, −2,5°, sobre o quadro pintado do quarto) com a foto escolhida; carta fechada mostra o verso; selo quando há
novidade; toque abre o Álbum. Aparece pelas regras de hoje do botão do Álbum. `ManualButton` é o caderninho na estante (58×52). O varal de três vira
uma foto só: `featured_slots` 1, escolher outra troca direto (sem "Escolha qual sai"); as palavras passam a "Pôr na parede" / "Na parede".

**Noite:** dormindo, os botões caem um a um, o quarto escurece, sobe o `WakeButton` "Acordar" e o "Zz" flutua (`sleep`/`wake` e o CSS `on-night`). A faixa do
topo continua. Passeando, a fileira some e o postal de hoje fica.

**Guia:** as lições continuam ensinando com os alvos novos: `home_tour` = uma fala apontando a `CareRow`; `home_feed`, `home_bath`, `home_play` sem o passo
"Toque em Cuidar"; `home_growth` e `home_grow` sem "Ver detalhes"; `meal_day` = tocar em Comida e depois em `MealToday` (até a roda chegar, o alvo é o
`MealDay`). A patinha da aula da comida voa do `MealDay`.

## Parte 3 — A roda de comidas

Arquivos novos: `scripts/ui/food_wheel.gd` (só apresentação), `scripts/ui/pantry.gd` (monta a lista a partir do estoque), testes e capturas; depois a ligação em
`pet_care_tray.gd` no lugar do `FoodPicker`, que é apagado.

**Lista (`Pantry`, sem tocar no estado):**
- Uma entrada por prato, não por item: os `dish_*` de estrelas diferentes e a receita fixa equivalente (`GameState.dish_of_item(...).key`) são um lugar só; soma as
  quantidades e usa primeiro o de menos estrelas, a não ser que o crescimento peça mais.
- Tipos na ordem Papinha, Sopinha, Mingau, Petisco, Biscoito, Outros (ração, marmita, bolo, Gororoba, ingrediente cru e o que não tiver tipo). Dentro do tipo, a
  ordem do catálogo. Só aparece tipo com comida.
- Uma marca por prato: coração (favorita conhecida), "Nova!" (nunca provou) ou o sol/lua se conta para a metade do dia.
- Prato da frente ao abrir: o que o crescimento pede, senão a favorita, senão refeição que conta, senão o primeiro.

**Roda:** as contas de `food_wheel.gd` da prova (posição, mola, embalo, arrasto, tipos, Dar, X), centrada na largura da tela. Entrada com 1 prato (primeiro dia: sem botão, só
arrastar), até 5 (sem tipos, abas descem) e mais de 5 (abas viram tipos). Sem nada: bandeja vazia, "Sem comida por enquanto" e Ir cozinhar. `MealToday`
à esquerda, na altura do X, com o sol e a lua do dia. Aberta, avisa a casca (`set_row2_blocker("food_wheel", …)`), sobe o quarto e esconde cuidados e balão.
Dar e soltar na boca passam pelo `_act` de hoje (guardar para depois, "Ele prefere outra coisa", passeio, dormindo).
- Continuam valendo `all_cards()`, `reveal(id)` e o alvo `Care_<id>` para testes e guia (com vários itens no mesmo prato, o nome é o do item que
  será usado).

## Pronto quando

- Capturas de 360×780, 390×844, 412×915 e uma larga (438×780) das cenas normal, presente, noite, passeio, desejo e roda (1, 3 e 18 pratos), abertas e
  comparadas com o protótipo ampliadas, sem diferença a olho nu.
- `home_stages_shots.gd` antes × depois: no máximo 3 peças pedindo atenção por momento.
- Testes das áreas tocadas passando; falha antiga só se confirmada na main.
- Do começo ao Filhotinho jogado com toque simulado, com o guia ligado.
- Fluidez no navegador (4× mais lento): abrir a roda e girar sem quadro acima de 50 ms depois da primeira vez.
