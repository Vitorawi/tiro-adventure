# E1a — Quarto vivo: comedouro, botões da direita e menos avisos

**Mudança do Vitor na mesma noite (vale sobre as seções "Quadro" e "Caderninho" abaixo):** "acho melhor deixar o álbum e o
almanaque mais com visão de botão, senão o usuário vai se perder; tem que ser ícone de tela mesmo na direita". Ver a seção
**Botões da direita** no fim. No quarto ficou só o comedouro.

Pedido do Vitor (24/12/2026): o livrinho e o álbum "flutuando" incomodam; o pratinho de deixar comida está confuso e
bugado; avisos demais na home. Prévia enviada, seguindo a indicação dele: `build/screenshots/home_quarto_vivo_previa.png`
("menorzinho, na diagonal, embaixo da janela", nunca em cima das patas nem do lugar onde ele dorme).

Ideia: **as coisas moram no quarto.** Nada de botão solto por cima do desenho.

## Medidas

Tudo em px da imagem do quarto (`home_room.png`, 900×1613); na tela: `scene.position + px * scene.size.x / 900.0`
(`PetBackdrop.scene_rect()`). Assim as peças acompanham qualquer largura e sobem junto com o quarto.

| Peça | Imagem (`HomeUi.tex`) | Caixa no quarto (x, y, largura, altura) | Outras medidas (fração da imagem) |
|---|---|---|---|
| Quarto limpo | `home_room.png` (sem quadro pintado e sem a planta do móvel) | tudo | |
| Quadro | `nova_quadro` 340×482 | 622.3, 332.0, 173.4, 246.1 | vão da foto 0.1599, 0.2444 → 0.8221, 0.8794; prego 0.4865, 0.0698 |
| Caderninho | `nova_livro` 250×296 | 676.5, 623.9, 127.7, 151.4 | pé 0.8988 |
| Comedouro | `nova_comedouro` 340×199 | 88.0, 887.6, 175.1, 102.5 | tigela do sol: centro 0.298, 0.348; da lua: 0.695, 0.232 |
| Paninhos | `nova_comedouro_pano_sol`, `_pano_lua` | a mesma caixa do comedouro | |
| Medalhões acesos | `nova_comedouro_aceso_sol`, `_aceso_lua` | a mesma caixa do comedouro | |

A sombra de cada peça já vem na imagem. Gerador: `tools/home_quarto_art.py`.

As três peças ficam num nó só, `RoomThings` (dentro de `World`, depois de `%Stars` e **antes** da sombra e do Tiro: ele
sempre passa na frente), que recebe o mesmo tom da hora do dia que `%Corner` (`_update_light`) e a noite de sempre.

## Quadro (`WallPhoto`, nó `AlbumButton`, selo `AlbumNewBadge`)

- A foto preenche o vão (cobrindo, sem esticar), por baixo da moldura. Só carta fechada: o verso.
- Preso pelo prego (`pivot_offset`). Ao tocar e quando chega foto nova ele balança: 2,2° → −1,4° → 0,7° → 0, 900 ms.
- Continua à vista com a roda de comidas aberta (sobe junto com o quarto).

## Caderninho (nó `ManualButton`, selo `NotebookNewBadge`)

- Em pé no móvel, do jeito da imagem. Com novidade, dá dois pulinhos de 4 px a cada 5 s. Toque: abaixa e abre.

## Comedouro (`Feeder`, `scripts/ui/feeder.gd`, nó `MealDay`)

Substitui o selo sol/lua do botão Comida, a `StoredLid`, o `MealToday` da roda, a `HungerBowl` e a janela "Ele já comeu"
(`MealUi.store_choice`). As regras do `GameState` **não mudam**.

- Existe quando `GameState.food_clock_on()`. Tocar abre a folha Hoje (`MealUi.open_today`). Alvo de toque ≥ 44 px.
- Tigela da esquerda = sol (primeira metade do dia), da direita = lua.
- Medalhão aceso = ele já comeu nesta metade hoje (`MealUi.period_state(p) == "done"`). Filhos `Disc_<periodo>` com meta
  `state` (os testes e a aula da comida leem isso).
- Paninho = há comida guardada para aquela metade, hoje ou amanhã (`GameState.stored_meals()`).
- Metade pedindo agora (`MealUi.asking_period()`): nada pisca aqui; quem pede é o balão do Tiro.

```gdscript
class_name Feeder extends Button
func place(scene: Rect2) -> void
func sync() -> void                                  # medalhões e paninhos; o que mudou entra animado
func bowl_center(period: String) -> Vector2          # global
func offer(item: String) -> void                     # roda aberta: se este prato pode ser guardado, anel dourado na
                                                     # tigela da vez e plaquinha "Guardar" (com sol ou lua) acima dela
func stop_offer() -> void
func offering() -> bool
func store(item: String, from_global: Vector2) -> void   # voo do prato até a tigela, guarda, paninho cai
func refuse() -> void                                # balança
```

Animações: paninho cai de 26 px acima (320 ms, com leve amassadinho) e, quando ele come da tigela
(`Events.stored_meal_eaten`), voa para cima e some (380 ms). Medalhão acende crescendo de 0,6 (300 ms).
`Motion.reduced`: tudo direto.

### Com a roda de comidas aberta

O comedouro continua no quarto (à esquerda do Tiro). Dois lugares para a comida, cada um com o seu jeito:

- **Boca** (botão "Dar" da placa, tocar no prato da frente ou arrastar até ele): come agora.
- **Tigela** (tocar na tigela/plaquinha "Guardar" ou arrastar até ela): fica para depois, com o paninho.

A plaquinha "Guardar" só aparece quando `GameState.meal_ask_allowed(prato da frente)`. A placa da roda continua "Dar".

Soltar na tigela quando não dá para guardar: se ele está com fome agora ou é petisco/ração, vale como dar; se as tigelas
estão cheias, o comedouro balança e a faixa explica em uma linha.

Na roda (`FoodWheel`): `var bowl: Rect2` (global, vazio = sem comedouro) e o sinal `bowled(item, from_global)` para toque
ou soltura dentro dele. A roda **não** fecha sozinha nesse caso: quem fecha é a bandeja, 700 ms depois de guardar.

## Avisos

Na aba do Tiro a faixa só mostra (1) o motivo de um toque que não funcionou e (2) uma conquista rara (dourado).
O resto acontece no próprio objeto, sem texto:

| Antes (texto) | Agora |
|---|---|
| "Shh... ele está dormindo." | nada: só o Zz e o botão Acordar |
| "Passe a escova nas costas dele" | tocar na escova escova sozinho |
| "Ele prefere outra coisa agora" | sai (a roda já mostra o que serve para crescer) |
| "Pronto! Ele come…" | o paninho cai na tigela |
| "Comidinha do dia feita" | o medalhão acende |
| "Refeições completas! Corpo pronto…" | o anel do retrato anda |
| "Era isso que ele queria!" | ele mesmo fala, no balão dele |
| passo da história concluído | medalha e faíscas ao lado de quem fala |
| "Hora da comidinha!" | na home nada (o balão dele pede); nas outras abas, o aviso e a bolinha na aba Tiro |
| foto nova | o quadro balança e ganha o selo |
| colheita/estação pronta | número na aba Mapa |

Ficam: "Falta xampu", "Tiro está cansado demais para brincar.", "A tigela já está cheia" e os erros de compra.

## Botões da direita (`SideButton`; `ManualButton` e `AlbumButton`)

Prévia: `build/screenshots/home_botoes_previa.png`. Mesmo desenho das abas de baixo (disco creme + plaquinha com o nome): quem já
usa Mapa e Mochila entende na hora que abre uma tela. São peças da TELA: não sobem com o quarto nem escurecem à noite.

Cada botão tem 84×74 (px lógicos), a partir do canto de cima dele:

| Peça | Imagem (`HomeUi.tex`) | Caixa |
|---|---|---|
| Sombra macia do disco | `StyleBoxFlat` redondo (sombra 6, cor `3c1806` a 32%, 3 px para baixo) | 14, 1, 56, 56 |
| Disco | `tab_socket` | 13, 0, 58, 58 |
| Desenho (centro do disco 42, 28.5) | abaixo | altura 41 |
| Plaquinha | `tab_label` (esticada) | 0, 49, 84, 25 |
| Nome | `HomeUi.theme(13, Palette.WOOD_INK)`, centrado, inteiro (Caderninho = 70 px) | a mesma da plaquinha, 1 px acima |
| Selo de novidade | `UiKit.alert_badge()` | canto de cima do disco: centro em 65, 6 |

- **Lugar:** x = largura − 88; y = 156 + 84 × posição. A ordem é a de quem está à vista: Caderninho primeiro, Álbum embaixo (o
  Álbum só existe depois da primeira foto e nunca empurra o Caderninho).
- **Caderninho:** `lado_livro` (135×160, na altura 41).
- **Álbum:** duas fotos de papel, medidas a partir do centro do disco: a de trás `lado_foto_tras` 35.7×38.9, centro (3.1, 1.4); a da
  frente é um nó girado −6° com centro (−2.2, 0): dentro dele a foto escolhida (3.7, 3.7, 25.8×24.7, cobrindo, sem recorte por
  `clip_contents`, que não vale girado) e por cima `lado_foto_frente` 33.2×37.8 (tem o vão transparente). Só com carta fechada: o
  desenho `codex_icon_album.png` na altura 41. Qual foto aparece: a regra de sempre (`featured_photos()`, senão a mais nova aberta).
- **Novidade:** selo + dois pulinhos do desenho a cada 5 s (o que o caderninho já fazia), nos dois botões. Foto nova escolhida:
  o disco dá um pulinho de escala (1 → 1.12 → 1).
- **Some** (150 ms, sem receber toque) com a roda de comidas aberta e volta quando ela fecha. Continua à vista dormindo e no passeio.
- **Passeio:** o postal (`AwayFrame`) fica todo abaixo da coluna (topo ≥ 322 em 360×780), com nome e tempo acima das abas.
- **Textos** (a foto agora é a capa do botão): "Pôr na parede" → "Pôr na capa"; "Na parede" → "Na capa"; "Ela foi para a parede" →
  "Ela virou a capa do Álbum"; a aula do Álbum → "Escolhe ela pra capa do Álbum!". A **Parede de fotos da Casa** (`photo_wall`,
  "Pendurar na parede") é outra coisa e não muda.
- Arte: `tools/home_quarto_art.py` (`button_book`, `button_photos`). Saem do jogo `home_nova_quadro.png`, `home_nova_livro.png` e
  `wall_photo.gd`.
