# Parte 1: andar liso

Vale para todo mundo que anda nas salas (`DogWorld` e `NpcWorld`), em todos os mundos. O jogador continua sem
controlar o Tiro.

## 1. Caminho (`scripts/world/walk_path.gd`, `class_name WalkPath`, puro)

`static func build(raw: PackedVector2Array, start: Vector2, free: Callable) -> PackedVector2Array`

`raw` são os pontos de `RoomView.find_path`; `free(a: Vector2, b: Vector2) -> bool` diz se o segmento inteiro está no
chão livre. Passos:

1. **Esticar o barbante**: do ponto atual, o ponto mais distante da lista que dá para alcançar em linha reta (busca
   exponencial + binária; todo salto aceito foi conferido por `free`). O primeiro ponto é a posição exata de quem anda
   (se o trecho até o segundo ponto for livre).
2. **Afastar das quinas**: cada quina interna tenta andar 14, 10 ou 6 px para fora da curva (bissetriz externa) se os
   dois trechos vizinhos continuarem livres.
3. **Arredondar**: quina vira curva quadrática começando e terminando a `d` px dela, `d` = até 30 px e no máximo metade
   de cada trecho. Se algum pedaço da curva sair do chão livre, `d` cai pela metade (até 3 vezes); se nem assim, a quina
   fica.
4. **Amostrar** a cada 3 px de comprimento (o último trecho pode ser menor).

Toda amostra está em célula livre. O destino é o mesmo de `find_path`.

## 2. Movimento (`scripts/world/walk_mover.gd`, `class_name WalkMover`, puro)

Anda pela lista de amostras com velocidade medida **no chão** (a tela achata a vertical: `squash`, padrão 0,58;
campo opcional `floor_squash` na sala). Andar para baixo na tela cobre menos pixels por segundo que andar de lado.

- `start(points, speed, squash)`: se já estava andando e a nova direção difere menos de 100°, mantém a velocidade.
- `advance(delta)`: atualiza `position`, `velocity` (px/s), `heading` (unitário, medido no chão), `travelled`
  (distância no chão desde sempre, move as patas) e `ratio` (velocidade ÷ velocidade de cruzeiro).
- Acelera até a velocidade de cruzeiro em 0,28 s e freia para chegar com velocidade zero exatamente no fim
  (`v ≤ √(2·a·falta)`).
- Nas curvas reduz até 72% (olha 24 px à frente).
- `brake()`: para suave em 0,15 s sem sair do caminho. `halt()`: para na hora.
- `active()`: ainda andando.

Lado para onde olha (funções estáticas, com memória para não piscar):

- `diagonal(prev, heading) -> StringName` devolve `se`, `sw`, `ne` ou `nw`. Só troca esquerda/direita se
  `|heading.x| > 0,18`, e frente/costas se `|heading.y| > 0,14`.
- `cardinal(prev, heading) -> String` devolve `south`, `north`, `east` ou `west` (sprites em pixel): fica no eixo atual
  até o outro ser 1,35× maior.
- A troca só acontece se durar 0,10 s ou 8 px (fica no `WalkMover`: `facing` / `cardinal_facing`).

## 3. Sala (`room.gd`)

- `walk_path(from, to) -> PackedVector2Array`: `find_path` + `WalkPath.build`. `find_path` não muda.
- `segment_free(a, b) -> bool`: amostras a cada 3 px numa máscara plana `PackedByteArray` refeita junto com
  `_build_navigation` (nada de `AStarGrid2D.is_point_solid` em laço).
- `rest_clear(point, walker) -> bool`: dá para ficar parado ali? Falso se (a) o corpo cobriria mais de 12% de um móvel
  que se usa (fogão, geladeira, liquidificador, baú, qualquer `station`, depósito ou canteiro) estando na frente dele, ou
  (b) está a menos de 52 px de lado e 40 px de fundo (no chão) de outro que esteja parado ou indo para lá.
- `rest_point(walker, near := Vector2.INF, radius := 0.0) -> Vector2`: sorteia um ponto livre para descansar (perto de
  `near`, ou no chão todo a pelo menos 70 px de quem anda); sem nenhum livre, o menos pior.

## 4. Tiro e personagens

- `_go_to` usa `walk_path` + `WalkMover` no `_process`; some o tween por trecho. Se o chão mudar no meio
  (`navigation_revision`), recalcula o caminho para o mesmo destino em vez de parar.
- **Nunca fica parado na frente de móvel de uso.** Destinos do passeio, da companhia e das reações passam por
  `rest_point`. Depois de reagir a uma colheita/coleta ele sai dali em até 1,2 s para um lugar livre.
- O passeio "social" procura personagens, não mais estações ocupadas. Perto de alguém, senta virado para a pessoa.
- **Lugares de vida** (`spots` na sala, opcional): `{"pos": [x, y], "do": "sit|lie|nap|sniff|look", "face": "se",
  "upgrade": "sofa"}`. Metade dos passeios vai a um deles (sem repetir o último).
- Subir no sofá e na caminha: pulinho em arco de 0,28 s.
- Laís e os outros usam o mesmo movimento e também não param na frente de móvel de uso.
- A animação das patas acompanha a velocidade (`speed_scale`), sem patinar.

## 5. Toque

Tocar num pixel do fogão, da geladeira, do liquidificador, do baú, de uma estação ou de um canteiro vale para ele mesmo
que alguém esteja passando na frente. Continua valendo o personagem quando: tem selo (`!`/✓), é o balão de pedido do
Tiro, ou o que está atrás é coisa do Tiro (caminha, sofá, tigela).

## 6. Pronto quando

Na mesma volta do `house_iso_probe.gd --walk`: no máximo 14 trocas de lado (eram 54), menos de 5% dos quadros virado
errado (contando as quatro diagonais), nenhum pulo de direção maior que 12° por quadro fora de quina, velocidade sem
degrau (variação ≤ 12% da de cruzeiro por quadro) e nenhuma amostra fora do chão livre. Teste novo `walk_engine_test`.
