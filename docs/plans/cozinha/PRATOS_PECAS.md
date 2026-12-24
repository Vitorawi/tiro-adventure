# Pratos montados por peças

Pedido do Vitor (23/12/2026): cada prato inventado com cara própria (hoje quase toda papinha usa o mesmo desenho). São 698
combinações; em vez de gerar uma por uma, o jogo monta: **base do tipo + cor da mistura + ingredientes por cima**.

## Como as peças combinam
1. **Mesma câmera e mesmo traço** em tudo: 3/4 de cima, luz do alto à esquerda, contorno marrom grosso (o dos `food_*`).
2. **Base por tipo**, cada uma com silhueta própria (dá para saber o tipo só pela forma): papinha = tigela de madeira com creme;
   sopinha = tigela cinza com caldo; mingau = tigela azul com creme liso; petisco = pratinho com bolinhas crocantes;
   biscoito = pratinho com biscoitos em osso. A comida da base é gerada em **rosa forte** (cor que nenhum ingrediente tem):
   a ferramenta troca o rosa pela cor da mistura e preserva luz e sombra.
3. **Cor da mistura**: média das cores dos ingredientes, com o primeiro legume/grão pesando mais; leite clareia.
4. **Ingrediente já preparado**, nunca cru inteiro: é o que se vê no prato (rodela, cubo, meio ovo, lasca). Uma forma forte e uma
   cor forte por ingrediente, para ler a 40 px. Parecidos se separam pela FORMA: cenoura = rodelas com ramo; abóbora = gomo com
   casca; batata-doce = rodela de casca roxa; batata = cubos dourados; milho = pedaço de espiga; arroz = montinho branco;
   aveia = flocos com espiga; peixe = peixinho assado inteiro; peixe grande = posta com pele; leite = pingo de nata.
5. **Lugares fixos**: 1 ingrediente = um grande no meio; 2 = esquerda e direita; 3 = triângulo (um atrás, dois na frente).
   Sempre desenhados de trás para a frente, com sobreposição leve.
6. **Assentar**: sombra suave embaixo e a parte de baixo da peça "afunda" na comida (some num degradê na cor da mistura).
   É o que evita a cara de adesivo colado.
7. Pratos com nome próprio (33) podem ganhar desenho exclusivo depois; sem ele, usam as peças.

## Teste (2 folhas, qualidade alta, ~32 créditos)
Folha A: 5 bases em rosa. Folha B: 15 ingredientes + raminho verde. Montar ~10 pratos e mostrar ao Vitor antes de gastar mais.

## Andamento
- 23/12/2026: folhas geradas (26 créditos): `fonte/bases.png` (job_F4AvvNcj22JCxy393ekjwAJo) e `fonte/ingredientes.png`
  (job_kyyEhNnTUD3g27kTBFL4MgHo), GPT Image 2.5 Sunburst, alta, referência `fonte/ref_estilo.png` (os nossos `food_*`).
- Pedido do Vitor no mesmo dia: os ícones das CATEGORIAS (`rb_bowl_*`) estão realistas demais; trocar pelo mesmo desenho
  animado. Saem das mesmas bases, sem gerar nada novo (`CATEGORY` em `tools/pratos_pecas_art.py`).
- Prévia: `tools/pratos_pecas_art.py --previa <png>`. **Nada instalado no jogo; aguarda o ok do Vitor.**

## Instalação no jogo (aprovada pelo Vitor em 23/12/2026)
**Montar no aparelho, só com operações C++ de `Image`** (nada de laço por pixel em GDScript: trava o iPhone).

1. `tools/pratos_pecas_art.py --instalar` grava em `game/assets/sprites/ui/home/dish/` (a pasta `/ui/home/` já é "suave"):
   - `base_<tipo>.png` (6): largura final 208 px. Recipiente opaco; na área da comida só a **luz e sombra** (marrom-escuro com
     alfa = quanto escurece; branco com alfa = brilho), para a cor entrar por baixo. `mask_<tipo>.png`: máscara da comida.
   - `ing_<id>_wet.png` (base já "afundada") e `ing_<id>_dry.png`: ~120 px no lado maior. Sem sombra (a sombra é `shadow.png`,
     uma elipse suave única, redimensionada).
   - `game/data/dish_art.json` (schema 1): cor e peso de cada ingrediente, dourado do assado, lugares por quantidade (molhado e
     seco), tamanhos especiais, retângulo da comida de cada base, tipos molhados. O jogo lê dali, sem número repetido no código.
   - as categorias `recipe_book/rb_bowl_<tipo>.png` (mesmos nomes; 320 px de largura) e `rb_bowl_new.png` no mesmo desenho:
     tigela bege com um "?" marrom. Fontes antigas ficam no git.
   - `.import` com `mipmaps/generate=true`. Idempotente.
2. `DishArt` (`game/scripts/ui/dish_art.gd`, estático, RefCounted): `texture(item_id) -> Texture2D` (null se não é prato) e
   `compose(tipo, ingredientes) -> Texture2D`. Ordem: preenche a cor da mistura com `blend_rect_mask`, põe a base por cima com
   `blend_rect`, depois cada ingrediente (sombra recortada pela máscara + peça), gera mipmaps e vira `ImageTexture`. Ingrediente
   repetido conta uma vez. Cache por `tipo + ingredientes` (sem as estrelas), com limite; as imagens das peças carregam uma vez.
   Meta: < 8 ms por prato no PC; medir.
3. Ligar em DOIS lugares: `StationWood.food_texture(item)` e `Database.item_icon(id)`. Vale para `dish_*` e para a receita fixa com
   `dish_type` SEM `food_<item>.png` (egg_mash, banana_mash, fish_mash, fish_stew, oat_biscuit, lambari_crunch), mais `mashed_potato`
   e `pumpkin_mash` (a tigela azul agora é do mingau). As outras `food_*` ficam. Gororoba usa a base `gororoba`.
4. Livro de receitas: prato conhecido mostra o prato montado, não a tigela do tipo; por descobrir continua com o "?".
   Inventar: combinação ainda não inventada continua com o "?" (não entregar a surpresa).
5. Conferir cada tela: fogão, fila, Inventar (bandeja, panela, tábua), janelinha, Livro, Cozinhar junto (Prato pronto), Mochila,
   detalhe do item, seletor de comida do Tiro, venda, carroça, amigos, caderninho/Paladar, tigela guardada. Filtro sempre suave.
6. Teste `dish_art_test` (todas as 698 combinações montam sem erro em amostra ampla, cache, tipos, nulos, área da comida dentro da
   base, tempo) + os da cozinha; capturas nas telas acima em 360×737 e 360×780.

## Andamento da instalação
- 23/12/2026: **instalado, local, sem commit.** `tools/pratos_pecas_art.py --instalar` gera `ui/home/dish/`, `data/dish_art.json` e
  as `rb_bowl_*`; o jogo monta em `scripts/ui/dish_art.gd`. 567 desenhos diferentes para as 698 combinações; ~5,5 ms por prato
  no PC (com mipmaps e textura; primeiro prato ~17 ms, carregando as peças). Celular não medido.
- Diferenças da especificação: as peças usam o importador `Image` (sem leitura de textura da GPU, sem mipmaps; só o prato pronto
  tem mipmaps); a prévia de combinação ainda não inventada no Inventar passou a mostrar o "?"; no seletor de comida do Tiro os
  selos subiram/encolheram e o desenho desceu para os ingredientes aparecerem.
- Teste `dish_art_test`; capturas `tests/dish_art_shots.gd` -> `build/screenshots/pratos_pecas/`.
- Revisão do mesmo dia: a tigela saía gigante no balão do amigo na Praça (`Sprite2D` no tamanho original) e achatada no balão
  do fogão; corrigido com `UiKit.fit_sprite/fit_rect` (+ anel de progresso e balão de desejo com filtro suave), coberto em
  `dish_art_test`. "Prato pronto" com nome de duas linhas cortava o "Guardar": agora fica ao lado do "Dar ao Tiro".
