# E1a — Quarto vivo: quadro, caderninho, comedouro e menos avisos

Pedido do Vitor (24/12/2026): o livrinho e o álbum "flutuando" incomodam; o pratinho de deixar comida está confuso e
bugado; avisos demais na home. Imagem aprovada por ele: `build/screenshots/home_quarto_vivo_previa.png`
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
| "Hora da comidinha!" | só a bolinha na aba Tiro |
| foto nova | o quadro balança e ganha o selo |
| colheita/estação pronta | número na aba Mapa |

Ficam: "Falta xampu", "Tiro está cansado demais para brincar.", "A tigela já está cheia" e os erros de compra.
