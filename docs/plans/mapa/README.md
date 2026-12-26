# O mapa e o botão dele (pedido do Vitor, 25/12/2026)

Pedido: o botão do alto à esquerda (a pílula com o nome do lugar) está feio, e o mapa que abre ao tocar
precisa ser "bem legal, bem animado", com todas as artes repensadas, inclusive as coisas trancadas.

**Estado:** o Vitor gostou do protótipo (25/12, 16:41) e pediu dois acertos, já feitos nele: a Casa como um sobrado de
cidadezinha e avisos bem claros do que está pronto e de quem tem missão. Os nomes dos lugares ficam. Em
26/12 o mapa entrou no jogo, na branch `claude/project-thread-3wqz1l`; publicar pede um novo OK.
Código: `game/scripts/ui/world_selector.gd` (a tela), `game/scripts/ui/map/` (as peças), `world_card.gd`, `world_pill.gd`
(o botão). Testes `world_map_test`, `world_selector_test`; filme `game/tests/world_map_film.gd` (uso no topo dele).
Falta: ver no iPhone de verdade.
Protótipo: `docs/plans/mapa/prototipo/index.html` (canvas; sirva a pasta com qualquer servidor local).
Arte: fontes do Scenario em `tools/art/mapa/fonte/` (pedidos em `PEDIDOS.md`), recorte `tools/mapa_art.py`
(`--prototipo <pasta>` grava o protótipo; sem argumento grava `game/assets/sprites/ui/map/`).

## A ideia: um mapa vivo, sem janela
1. **Botão:** a miniatura do lugar onde a pessoa está, recortada como adesivo e viva (fumaça, moinho, fonte),
   com o nome embaixo na mesma etiqueta creme dos botões da home. Sem pílula de madeira, sem setinha.
2. **Abrir:** a câmera sobe. A cena vira um círculo de nuvens que encolhe até o lugar dela no mapa, a miniatura
   do botão voa junto e a faixa do alto sai. 0,78 s. Nada escurece e não há placa de título.
   Entrar num lugar é o mesmo filme ao contrário (0,66 s).
3. **O mapa:** uma paisagem só (morros, rio, pontes, estrada) com os cinco lugares ligados pela estrada. O nome
   de cada um fica embaixo dele; o lugar atual tem a etiqueta dourada e o Tirinho parado na frente.
4. **Ir:** tocou num lugar aberto, o Tirinho corre pela estrada até lá e a câmera mergulha antes de ele chegar.
5. **Avisos** (pedido dele: "deixar mais claro"): dois sinais, sempre com a palavra escrita, em cima do lugar.
   **Verde** = está pronto: o desenho do que está pronto (até dois), ✓ e "Colher" (só plantas) ou "Pegar".
   **Dourado** = alguém chama: o rosto de quem é, "!" e "Missão". Com os dois, missão à esquerda e pronto à direita.
   Tocar no aviso leva ao lugar. Lugar trancado não tem aviso: quem fala é o cadeado. O lugar do pedido da vez brilha.
   No botão fechado, um selinho verde mostra o que está pronto em outro lugar.
6. **A Casa** é a nossa: sobrado coral de esquina com sacada, casinha do Tiro na porta e duas casas vizinhas. Nada de
   casa de sítio (a primeira versão parecia a da vovó).

## O que está trancado: três estados
- **Ainda não apareceu na história** (antes do capítulo 12): mar de nuvens sobre a parte de cima do mapa, com a torre
  da Vila espiando. Tocar abre um buraco nas nuvens e diz "Continue a história para chegar lá".
- **Conhecido e trancado:** o lugar pálido na névoa, nuvens em volta e o cadeado de patinha vivo. Tocar: o cadeado balança,
  as nuvens dão uma espiadinha e o balão diz o que falta (desenho + até duas linhas, com Ir quando há caminho).
- **Abrir:** o cadeado estala e cai, as nuvens vão embora, a cor entra e o lugar dá um pulo (2,1 s).

## Medidas (tela de 360 de largura; terreno 1088×2352)
- Centro das clareiras: Vila (108, 209), Natureza (263, 309), Praça (99, 405), Sítio (262, 509), Casa (93, 595).
- Miniatura: folha × 0,285 (o sobrado, 134 de largura); base 33 abaixo do centro; etiqueta 38 abaixo; anel da estrada 66 × 37.
- Em tela baixa o terreno sobe até 66 (corta só o céu); abaixo de 706 de altura a tela inteira encolhe.
- Estradas, pontes, rio, chaminés, moinho, fonte e cachoeira: tabelas no começo de `prototipo/mapa.js`.

## Para levar ao jogo (depois do OK)
`world_pill.gd` (botão), `world_selector.gd` (o mapa; mantém o nó `MapView`), `world_card.gd` (cada lugar; mantém
`WorldCard_<id>`, `WorldLock`, `WorldHint`, `CurrentWorld`), `worlds_screen.gd` e `world_transition.gd`. O guia usa
`MapButton` e `WorldCard_house/park`; quem decide o que está aberto continua sendo `Places.world_error`,
`WorldSelector._hidden` e `Places.world_leash_route`. No jogo o Ir da Praça começa o passeio com a Laís; no
protótipo ele já abre a Praça, para mostrar a animação.
