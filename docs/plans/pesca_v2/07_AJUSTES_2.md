# Pesca v2 — ajustes 2 (24/12/2026)

Pedido do Vitor jogando: "o sorrisinho ficou bem feio, vamos deixar bem profissional"; "se for isca errada, se for vara errada, mostra um xizinho"; "mostra bem claro o tipo de coisa que você tem que fazer";
"tá com muito peixe, não tem que enfiar todos de uma vez, vai um aleatório de acordo com a probabilidade"; "os peixes têm que ter raridade". Vale sobre `06_AJUSTES_1.md` (seções F e G) onde divergir.

## A. A dica ao lado do "?" (tela)
Arte em `tools/art/pesca_v2/fonte/gestos.png` (4×3) e `raridades.png` (4×2), recortadas por `tools/pesca_v2_art.py`:
`want_hops, want_near_top, want_slow_rise, want_still_bottom / want_drag_bottom, want_still_plants, want_still_rock, want_still_wood / want_fast_side, want_flee, want_still_then_pull, mark_x`;
`rare_0..3 / medal_idle, medal_ok, medal_bad, mark_ok`. `fast_flee` usa `want_flee`. **Sai todo desenho de gesto feito em código (`draw_gesture`).**

**Alvo visual: `img/alvo_dicas.png`** (3 px = 1 u). O gesto vai num **cartãozinho arredondado de 82×58 u** (desenho até 68×46; borda bege, verde ou coral; miolo creme, menta ou rosa), não num círculo; os medalhões
redondos (50 u) servem só para a troca de isca/vara. Onde a tabela diz medalhão do gesto, leia cartãozinho. Etiqueta na fonte da madeira, 14 u, sobre a borda de baixo.

Um cartãozinho só, ligado ao peixe interessado (nunca dois ao mesmo tempo), com uma etiqueta creme embaixo que diz a ação:

| Estado | Medalhão | Etiqueta |
|---|---|---|
| quer um gesto | `medal_idle` + desenho do gesto | "Dê pulinhos", "Fique em cima", "Suba devagar", "Pare no chão", "Arraste no chão", "Pare na planta", "Pare na pedra", "Pare no tronco", "Vai e vem rápido", "Fuja dele", "Pare e puxe" |
| fazendo certo | `medal_ok`, `mark_ok` no canto, pulinho leve | "Isso!" |
| fazendo o que ele detesta | `medal_bad`, tremendo, `mark_x` no canto | "Devagar!", "Mais raso!", "No chão!" ou "Mexa a isca!" (do `hates`) |
| **isca errada** | `medal_bad` com a isca que está na linha e o `mark_x` por cima → seta → `medal_ok` com a isca certa | "Isca errada" |
| **vara errada** (a certa não vai nesta vara) | igual, com as varas | "Vara errada" |

- Errado aparece assim que o peixe chega perto e olha (sem encher o "?"), por ~2,5 s; depois ele vai embora.
- **Já na mira**, peixe que não quer a isca atual tem um `mark_x` pequeno (16 u) no canto dele; os que querem, nada. Tocar nele abre a plaquinha.
- Plaquinha: duas linhas com desenho e `mark_ok`/`mark_x`: **Vara** e **Isca**; botão "Trocar" troca as duas se precisar; sem ter, diz onde conseguir.
- O "?" e o medalhão nunca se cobrem, não cobrem a isca nem o peixe e ficam dentro da tela. Dominado (3 patinhas): some, menos o erro de isca/vara.

## B. Poucos peixes, sorteados por raridade (motor)
1. **2 ou 3 peixes por vez** (nunca mais; lenda conta como um). Pelo menos 1 e no máximo 2 querem a sua isca; o outro é de passagem, da faixa vizinha.
2. **A lagoa se renova:** quando um vai embora (fugiu, recusou, cansou) ou a cada 9 a 14 s sem ninguém interessado, entra outro nadando pela borda, já sorteado no plano (`arrivals`, na ordem; o replay dá o mesmo resultado).
   Quem sai nada até a borda. Nunca fica mais de ~6 s sem nenhum peixe que queira a sua isca.
3. **Raridade** em `fishing.json → fish.<id>.rarity` (0 a 3) e chances em `lake_fishing.json → rarity`:

| | Chance por sorteio | Raso | Meio | Fundo |
|---|---|---|---|---|
| 0 Comum | 62% | lambari, tilápia | carpa, pacu | traíra, tucunaré |
| 1 Incomum | 26% | barrigudinho, cará | tambaqui, curimbatá | pintado, aruanã |
| 2 Raro | 9% | mandi | matrinxã | pirarara |
| 3 Muito raro | 3% | piau | cascudo | poraquê |

   Sorteia a raridade, depois a espécie dentro dela (respeitando a hora; faixa vazia desce uma). A ajuda certa (`piece`) dobra o peso da espécie dela. Nível e sequência não mudam as chances.
4. **Sorte que acumula** (`fishing.rare_wait`, opcional no save): a cada lançamento sem aparecer Raro ou melhor, +1,5 ponto na chance de Raro e +0,5 na de Muito raro; em 20 lançamentos vem um garantido. Apareceu, zera.
5. Pedido de missão, desafio do dia, encomenda, peixe dourado e tutorial continuam garantidos (`wanted`), sem sorteio. As fases do crescimento e as receitas pedem só peixes comuns ou incomuns: conferir e avisar se alguma pedir raro.
6. Preço, XP e tamanho não mudam.

## C. Raridade na tela
- Selo `rare_<n>` (concha de bronze, concha prateada, estrela-do-mar dourada, pérola) com o nome (Comum, Incomum, Raro, Muito raro) na página do almanaque, no cartão do peixe pego e na plaquinha; só o selo na etiqueta de "avistou" e em cada peixe de "Quem pode aparecer".
- Peixe raro chegando: brilho dourado seguindo ele e "Raro!" uma vez; muito raro: brilho perolado, "Muito raro!" e o Tiro fica de orelha em pé. Menos animação: brilho parado.
- Peixe nunca visto também mostra o selo na sombra do almanaque, para a pessoa saber que é difícil.

## D. Medida e testes
Robôs: nunca mais de 3 na água; distribuição de 2.000 sorteios dentro de ±2 pontos da tabela; garantia aos 20; tempo até a mordida com o gesto certo ≤ 15 s; "faz nada"/"reposiciona" 0; replay igual com chegadas.
Só os testes do que mudou.
