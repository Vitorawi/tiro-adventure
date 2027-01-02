# Pedidos ao Scenario que deram certo (copiar e trocar só o que está entre colchetes)

O passo a passo está em [FASE_NOVA.md](FASE_NOVA.md). Aqui fica só o texto exato, com modelo, tamanho e preço (CU = crédito).

| Tipo | Modelo | Opções | Preço |
|---|---|---|---|
| Vídeo | `model_minimax-h3-fast` | `resolution` 480P, `firstFrameImage` = `lastFrameImage` | 4 s 16 CU, 6 s 24, 8 s 32 |
| Imagem | `model_openai-gpt-image-2-5-sunburst` | `quality` medium, fundo transparente | 4 a 6 CU |
| Roupa num vídeo pronto (só se precisar) | `model_bytedance-seedance-2-6-flash` | entrada de 408 mil pixels ou mais | 34 CU |

Recusados por preço: Kling V4.5 (201 CU por animação, "extremamente caro"). Rodar com `wait: false` e consultar depois: a ferramenta corta em 60 s.

**Três erros que custam um refeito**
- Nunca escrever "petting", "caress" ou "hand" no pedido de carinho: o modelo desenha a mão. Descreva só o que o cachorro faz.
- Nunca dar o bebê (ou a fase anterior) nítido de referência: a cara dele vem junto. Só o guia cinza e borrado.
- Deitar e girar saem da imagem 4:3, nunca da 16:9 (mudou as orelhas).

## Vídeos da home (imagem: `retrato.webp` da fase)

O molde é sempre o mesmo; troca-se só o meio:

> Hand-drawn 2D cartoon animation of this exact puppy, same drawing style, same outlines, same colors. Locked camera, the background stays flat and unchanged. The puppy stays sitting in the same spot. **[MEIO]** ending in the same pose as the start. The body and all four paws do not move, lift or slide. No camera movement, no zoom, no new objects.

| Clipe | [MEIO] |
|---|---|
| `head_tilt` | It gets curious: it smoothly tilts its head far to one side, one ear lifting and the other hanging loose, looking at the viewer with bright round eyes and open happy mouth, holds the tilt for a moment with one small blink, then smoothly brings the head back upright, (e antes de "The body": "The tail wags gently.") |
| `close_eyes` | It is relaxed and content. It gently closes its mouth, slowly closes its eyes and keeps them closed with a peaceful smile while it takes one deep calm breath, the chest fur rising and falling softly, the ears relaxing a little. Then it slowly opens its eyes and its mouth again, |
| `sad` | It becomes sad and needy: it closes its mouth into a small pout, lowers its head a little, the ears droop down, the inner eyebrows rise and it looks up at the viewer with big pleading puppy eyes, holds that sad look for a moment, the tail low. Then it lifts its head and becomes happy again, (e no fim: "No tears.") |

Respirar e lamber a pata usam o mesmo molde, mas o texto exato não foi guardado. Respirar: peito subindo e descendo devagar, uma piscada só.
Lamber: liberar uma pata na frase final ("the other three paws do not move").

**Carinho na cabeça (`pet_head`), 16 CU**

> Hand-drawn 2D cartoon animation of this exact puppy alone, same drawing style, same outlines, same colors. Locked camera. The flat grey background stays completely empty for the whole video: only the puppy is in the picture. The puppy is blissfully happy: it closes its eyes into two happy curved lines, ears fold back, and it slowly sways and nuzzles its head far to one side, chin up, then slowly far to the other side, smiling with the mouth open, tail wagging fast. Then it opens its eyes and its head returns to the center, ending in the same pose as the start. The body stays sitting and all four paws do not move, lift or slide. Nothing enters the frame. No zoom, no new objects.

**Barriga para cima (`belly`), 8 s, 32 CU, imagem `retrato_4x3.webp`**

> Hand-drawn 2D cartoon animation of this exact puppy, same drawing style, same outlines, same colors, same size. Locked camera, the background stays flat and unchanged. Timeline: in the first second and a half the sitting puppy lowers itself and rolls over sideways onto its back, belly up, head on the left side and tail on the right side, lying on the same ground line. From second 2 to second 6 it stays lying on its back in the same spot, showing its golden fluffy belly, the four paws folded up in the air, happy open mouth with tongue, looking at the viewer, wiggling the paws gently and wagging the tail as if an invisible hand were rubbing its belly, no hand is visible. In the last second and a half it rolls back over its side and sits up again exactly in the same place, ending in the same pose as the start. The whole body stays inside the frame. No hand, no human, no camera movement, no zoom, no new objects.

**Comer, banho, bolinha e dormir (`eat`, `bath`, `play_ball`, `sleep`), imagem `retrato_4x3.webp` (o banho usa `retrato_3x4.webp`), 88 CU os quatro**

Todos começam com: "Hand-drawn 2D cartoon animation of this exact puppy, same drawing style, same outlines, same colors. Locked camera, the background stays flat and unchanged." Depois:

- `eat`, 6 s, 24 CU:
> A small light green ceramic bowl full of round brown kibble softly fades into view on the floor right in front of the puppy's front paws. The puppy lowers its head into the bowl and eats the kibble with small chewing bites, facing the viewer, eyes looking down at the food, for about two seconds. Then it raises its head with a happy face, the bowl fades away, ending in the same pose as the start. Ears always stay folded forward. The body stays sitting, all four paws do not move, lift or slide. No hand, no human. No camera movement, no zoom, no other objects.

- `bath`, 4 s, 16 CU, imagem `retrato_3x4.webp` (com folga no alto: na 4:3 a espuma não cabia e o modelo achatou o cachorro, que saiu largo):
> The puppy stays sitting tall in the same spot, with the same height, the same head size and the same slim body during the whole video. Light blue-white soap foam with round bubbles grows on top of the puppy's head like a small fluffy hat in the empty space above the head, a few small bubbles float around its head, the puppy closes its eyes happily and smiles, enjoying the bath, then the foam shrinks and disappears completely, the puppy opens its eyes, ending in the same pose as the start. The head does not lower, widen or get squashed. Ears always stay folded forward. The body and all four paws do not move, lift or slide. No hand, no human, no water splash, no bathtub. No camera movement, no zoom.

- `play_ball`, 4 s, 16 CU (o do bebê é o mesmo texto com a imagem 4:3 dele, `asset_xCjvHt7j1VfAedaBGGp69Tba`):
> The puppy stays sitting in the same spot, facing the viewer. A small ball with colorful red, yellow and blue stripes rolls in on the floor from the left side and stops right in front of the puppy's front paws; the puppy looks down at it, lifts one front paw and taps it, and the ball rolls away on the floor to the right side and leaves the picture; the puppy puts the paw back down and smiles, ending in the same pose as the start. Ears always stay folded forward, never upright. The other three paws and the body do not move or slide. No hand, no human. No camera movement, no zoom, no other objects.

- `sleep`, 8 s, 32 CU:
> The puppy gets sleepy and lies down on its tummy facing the viewer: the front paws slide forward, the chest and chin lower to the floor until the chin rests on the two front paws, the eyes close. It sleeps peacefully with closed eyes, breathing very gently, for about three seconds without changing position. Then it opens its eyes and pushes back up into exactly the same sitting pose as the start. Ears always stay folded forward. The puppy never turns around and never rolls over. No hand, no human, no letters. No camera movement, no zoom, nothing enters the frame.

## Vídeos dos joguinhos e truques (16 CU cada)

**Dá a pata (`give`), `retrato.webp`**

> 2D cartoon animation of the same young terrier puppy, flat plain background, locked camera, no zoom. Sitting facing us, he cheerfully lifts ONE front paw (the one on the left side of the picture) high up beside his cheek, pink pads facing us, like a high five, gives it a tiny wave, holds it a moment, then puts the paw back down exactly where it was. The other front paw, the hind paws and the bottom stay planted on the ground and never slide. Head tilts only slightly, mouth stays open and smiling. Body proportions, fur colours, face and line style stay identical to the image. Nothing else appears in the picture, no people, no objects, no text. He ends in exactly the starting pose.

**Girar (`turn`), `retrato_4x3.webp`**

> 2D cartoon animation of the same young terrier puppy, flat plain background, locked camera, no zoom. From sitting, he stands up on all four legs and trots around once in a small tight circle on the spot, one single full turn: we see his side, then his back and tail, then his other side, then his front again. Then he sits down facing us. He stays in the middle of the picture at the same size and distance, on the same ground line, legs stepping naturally, fully inside the picture. Body proportions, fur colours (black back, golden face, chest and legs), and line style stay identical to the image. Nothing else appears in the picture, no text, no people. He ends in exactly the starting pose.

**Pulinho (`hop`), `retrato.webp`**

> 2D hand drawn cartoon animation of this puppy sitting, seen from the front. He crouches a little, then makes one small joyful hop straight up, all four paws leave the ground, ears fly up, big happy open mouth, eyes closed with joy, then lands softly and sits again in exactly the same place and pose. Same drawing style, same colors, same dog, clean outline. Static locked camera, plain flat background, no shadow, no zoom, the whole dog always inside the picture, nothing else appears.

**Deita (`lie`), texto usado no bebê, `retrato_4x3.webp`**

> 2D hand-drawn cartoon animation, locked static camera, flat plain grey background, no shadow. The same puppy sitting facing the viewer. The puppy lies down on its tummy facing the viewer: the front paws slide forward, the chest and chin lower to the floor, the head rests just above the front paws with a happy smile while the tail wags, it stays lying for one second, then it pushes back up into exactly the same sitting pose. The body always stays on the same spot and on the same floor line, never floating. Snappy professional game animation with anticipation and soft follow-through in the ears. Same drawing style, same colors, same outline, same size, no zoom, no extra objects, no text.

**Rola (`belly` do bebê), `retrato_4x3.webp`** (no Dentinhos veio do vídeo `belly` da home, sem gastar outro)

> [mesmo começo do Deita até "facing the viewer."] It lies down, quickly rolls all the way over on the spot across its back with its belly and four paws up in the air, happy face, continues the roll and comes back up to sit exactly in the same place and same pose as at the start. Snappy playful motion, the whole body always stays inside the frame. Same drawing style, same colors, same outline, same size, no zoom, no extra objects, no text.

Para `wag`, `sitdown` e `bark` use um desses moldes e diga só o movimento (abanar o rabo; levantar e sentar; latir duas vezes). O texto exato não foi guardado.

## Folhas de desenho

**Poses dos joguinhos, 6 CU, 2304×1536.** Imagens: 1 `poses_da_home.webp`, 2 `sentado.webp`, 3 o guia cinza.

> Draw a sprite sheet of ONE young dog character, exactly the dog of images 1 and 2 (approved poses: same face, ears, teeth, fur, markings, body proportions, line and rendering). Images 1 and 2 are the only source for the design. Image 3 is a blurry grey pose guide with three blocks A, B, C: use ONLY block [A] (the [top] block), and only for grid layout, pose, facing direction, position and overall height in each cell. Do NOT copy the head shape, body or face of the guide; it is a younger, rounder puppy. No hat, no scarf, no collar. Grid 4 columns by 2 rows, 8 cells, exactly one dog per cell, same dog size in all cells, feet on the same base line in each row. The 8 cells are [uma frase curta por pose]. Full dog visible, nothing crossing into another cell, generous empty space between dogs, transparent background, no ground shadow, no text, no letters, no grid lines.

Folha com a bolinha na boca, acrescentar: "he holds in his mouth a plain flat ball of pure flat green colour (#00FF00), no shading, no outline inside the ball, same size in all cells, about one third of the head width. Nothing else is green." O verde vira um furo, por onde aparece a bolinha escolhida no jogo.

**De costas (`run_back2`), 5 CU, 2304×1536.** Imagens: 1 `costas.webp`, 2 o guia cinza.

> Sprite sheet of ONE puppy seen from BEHIND in 8 poses, strict grid 4 columns x 2 rows, transparent background, wide margins, no text. The first image is the only source for how the puppy looks: keep exactly that puppy, that drawing style, fur, colours, head size, ears with golden inner edge, black back, golden rump and legs, dark paw pads, raised dark tail with golden tip, dark brown outline. The second image is a blurred grey guide, used ONLY for pose, position and height in each cell. Same scale in all cells, face never visible except where said. [as 8 poses] No hat, no collar, no scarf, no shadow, no ground.

**Acessórios (`acessorios.webp`), 5 CU, 2048×2048.** Imagem: `poses_da_home.webp`.

> Sprite sheet of 16 separate pet accessories for the small puppy in the reference image, drawn in exactly the same illustrated style as the reference (soft painted shading, dark brown outline of the same thickness, warm light from the top). Transparent background, strict grid of 4 columns and 4 rows, each item centred in its own cell with wide empty margin, nothing touching another cell, no text. ONLY the accessories: no dog, no fur, no head, no mannequin. Every item is seen straight from the front, perfectly level and symmetrical in pose, exactly as it looks when worn by the puppy facing the camera. [as 16 peças, linha por linha]

Peças de pescoço: "only the visible FRONT part, shaped as a smile-like U curve, open at the top, back not drawn". Óculos: sem hastes.

**Roupas de corpo (`corpo.webp`), 5 CU, 2304×2048.** Imagem: `retrato.webp`.

> The reference shows one seated puppy facing the camera. Draw a sheet with the SAME puppy, same drawing, same seated pose, same size, same face, seen straight from the front, five times plus one, in a strict grid of 3 columns and 2 rows, transparent background, wide empty margins, no text. In every cell the puppy is identical to the reference and only wears a different outfit on the chest and shoulders, below the chin. The head, ears, all four paws and the tail stay completely visible and uncovered, and the outfit never covers the front paws. [as cinco roupas] Cell 6: the puppy with no clothes, exactly as the reference.

## Passeio de coleira

**De lado, com a coleira (`lado.webp`), 4 a 5 CU cada, 1536×1152, fundo liso.** Imagens: 1 `retrato.webp`, 2 `poses_da_home.webp`. Pedir 2 e escolher.
Este texto é o que trouxe a cara certa: diz o que o pelo tem e o que ele NÃO é. Sem isso saiu um filhote liso de orelha comprida.

> Turnaround: draw exactly the puppy of image 1 (his approved portrait; image 2 shows more approved poses of him) now seen in full SIDE VIEW facing right, standing on all four legs in the middle of a happy trot, one front paw lifted. [o que o pelo, a barba, as sobrancelhas, as orelhas e o rabo da fase têm] Head big, body short and compact, same head to body proportion as image 1. Same dark outline, same colours, same painted cartoon rendering. NOT a smooth short-haired puppy, no long hanging hound ears, no round smooth skull. He wears a thin bright red collar, half hidden by the neck fur, with one small metal ring at the throat. Only this one dog, whole body inside the picture with wide empty margins on all sides, flat plain light grey background, no shadow, no ground, no leash, no text.

**Corrida (`corrida`), 4 s, 16 CU.** Só `firstFrameImage` = `lado.webp` (sem imagem final).

> 2D hand-drawn cartoon animation of this exact puppy running fast on the spot, like on a treadmill, pure side view facing right, looping professional game run cycle. He gallops happily: front legs stretch forward and back legs stretch behind, then all four legs gather under the body, fast and springy, about two full gallop strides every second, the body bobs softly up and down, ears flapping, fur and tail following softly, tongue out. He stays exactly in the centre of the picture at the same size and distance and never turns his head or body towards the viewer. Same drawing style, same face, same shaggy fur, same colours, same red collar with its metal ring, same dark outline. Static locked camera, flat plain grey background that never moves, no ground, no shadow, no dust, no speed lines, no motion blur, the whole dog always inside the picture, nothing else appears.

**Andar (`andar`), 4 s, 16 CU.** O mesmo texto, trocando a corrida por: "walking on the spot [...] A happy bouncy trot: diagonal legs move together, each paw lifts, steps forward and slides back under the body, steady rhythm, about one and a half full strides every second, the body bobs very softly, tail wagging up, ears bouncing a little, mouth open smiling."

**Folhas `acoes` (2304×2304) e `paradas` (2304×1536), 6 CU cada, fundo transparente.** Imagens: 1 `lado.webp`, 2 `retrato.webp`, 3 o guia cinza das poses.

> Draw a sprite sheet of ONE dog character: exactly the scruffy terrier puppy of image 1, seen from the side (image 2 is his front portrait). Copy from image 1, in every cell: [pelo, barba, orelha, peito, rabo], same thin bright red collar with one small metal ring. Image 3 is a blurry grey pose guide: use it ONLY for grid layout, pose, facing direction and position in each cell; do NOT copy its head, ears, fur or body shape. No leash, no hat. [grade e uma frase por pose, na ordem de `ACTIONS` e `STILLS` em `tools/tiro_passeio_fases.py`]
