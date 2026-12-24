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

## E. Controle novo da isca e da fisgada — PRIORIDADE 1 (vale sobre 01_JOGO e 06, seção G)
Pedido do Vitor: "tá muito difícil, não consigo pegar ninguém; o subir e descer tá muito misturado com o puxar, aí fica dando cedo demais, porém eu estava tentando manter ela no padrão". Causa: o mesmo toque sobe a isca, segura a altura e fisga; e a isca afunda sozinha.

**1. A isca anda com o dedo.** Arrastar em qualquer lugar da tela leva a isca junto, nos dois eixos (relativo, ganho ~1,5; encostar nunca move). **Sem gravidade:** soltou ou parou, ela fica onde está. Nada de tocar para subir.
**2. Desce sozinha até a altura certa.** Depois do lançamento a isca desce em ~1,2 s até o meio da faixa da isca (raso, meio, fundo) e para, com um "plim". A pessoa mexe nela dentro da faixa (folga de ~60 u); a câmera acompanha.
   Tocar durante a descida para ali mesmo.
**3. Nunca mais "cedo demais".** Beliscadas são só aviso: a isca treme, e tocar, mexer ou parar **não espanta ninguém**. Quando ele começa a beliscar, o gesto já valeu: não precisa manter o padrão, a dica vira "Espere..." e a isca fica presa ao lugar com folga.
**4. Fisgar é puxar para cima.** Mordeu: "!" grande, vibração e o anel. Vale **deslizar para cima ou tocar**, o que a pessoa fizer primeiro. Quem estava dando pulinhos fisga no próximo pulinho, sem querer. Janela de **2,2 s** (1,6 s no nível 10); os primeiros 0,6 s valem "Perfeito!".
   Passou o tempo: ele solta e **continua ali**, com o "?" pela metade, e volta a morder; só na terceira vez vai embora.
**5. Gestos com folga, um truque simples cada** (números de partida):
   | Gesto | Vale quando |
   |---|---|
   | Dê pulinhos | sobe e desce ≥ 12 u, duas vezes em 2 s (qualquer tamanho até 70 u) |
   | Fique em cima | na faixa de cima (faixa clara desenhada na água) |
   | Suba devagar | sobe sem parar por ~1 s; só não vale se for um puxão |
   | Pare no chão / planta / pedra / tronco | a isca dentro da área marcada e parada por 0,5 s (tremida do dedo até 14 u não conta) |
   | Arraste no chão | na faixa do chão, andando de lado |
   | Vai e vem rápido | duas idas e voltas de ≥ 25 u em 2 s |
   | Fuja dele | afastar a isca do peixe por ~0,6 s; ele vem atrás |
   | Pare e puxe | parada 0,6 s e um puxão para cima |
   - Fazendo certo, o "?" enche em **~2 s**; parou de fazer, **não esvazia** por 1,5 s, depois bem devagar. O que ele detesta só trava o "?" e avisa; espanta só depois de 3 s seguidos.
   - **Lugar marcado:** planta, pedra, tronco, chão ou faixa de cima brilha na cor da dica enquanto o peixe quer aquilo.
   - **Mão fantasma:** até pegar a espécie pela primeira vez, uma mãozinha transparente faz o gesto ao lado da isca, em laço, até a pessoa acertar.
   - Viagem continua segura: arrasto longo de um lado para o outro (> 90 u sem voltar) não atrai nem espanta.
**6. Briga mais mansa no começo.** Metas de peixe na rede depois de fisgado:
   | Robô | Raso | Meio | Fundo | Lendas |
   |---|---|---|---|---|
   | iniciante (reage em 0,45 s, erra o lado 15%) | ≥ 92% | ≥ 78% | ≥ 60% | ≥ 25% |
   | médio | ≥ 99% | ≥ 93% | ≥ 82% | ≥ 60% |
   E **do lançamento até a mordida: ≥ 95%** para o iniciante em todas as espécies, em 5 a 12 s. Os níveis 1 a 3 são ainda mais mansos (linha esquenta ~25% menos).
**7. Robô novo "mão real":** dedo com tremida, anda em passos de 1/60 s, faz o gesto torto (±30% de tamanho e ritmo), às vezes solta e reposiciona, e reage com 0,3 a 0,6 s. É com ele que se medem as metas; robô perfeito não serve para provar que é fácil.
   "Faz nada" segue 0; "reposiciona" ≤ 2%.
**8. Tela:** o botão redondo com setas (`hold`/`let_go`) sai da fase da isca; no lugar, só um rastro discreto do dedo. Tutorial refeito nesses passos: arraste a isca → faça os pulinhos (mão fantasma) → espere → **puxe para cima!** Quem já fez a aula vê uma folha curta "Mudou: agora a isca segue o seu dedo", com a mão fazendo os dois gestos, uma vez (`progress.seen["ui:lake_control_2"]`).

API: `run.move(dx, dy)` no lugar de `drag(dx)` na fase da isca (na briga só o `dx` conta); `press()/release()` continuam; fisgada por toque ou por subida ≥ 14 u em 0,2 s decidida no motor; `inputs` guarda os dois eixos e o replay dá o mesmo resultado.

## F. Janelas bonitas (pedido do Vitor: "ficou meio feio as janelas, né")
**Alvo visual: `img/alvo_janela.png`.** Arte em `tools/art/pesca_v2/fonte/janelas.png`: `win_frame` (madeira do píer com corda), `win_title` (tábua pendurada na corda), `win_card`, `win_card_on` (dourado), `win_card_off` (trancado), `win_water` (janelinha de água).
- NinePatch com as quinas inteiras: os nós da corda e a tábua nunca esticam. O canto de baixo à esquerda da moldura é refeito espelhando o da direita; a flor é a peça `lily_flower` solta por cima, sem esticar.
- **Uma peça só, `LakeWindow`** (`scripts/ui/lake_window.gd`): moldura, tábua com título, X no canto (alvo 44), miolo com margem de 30 u, altura do conteúdo, entrada num pulinho e fundo escurecido. Fecha no X e tocando fora.
- **Usam ela todas as janelas da lagoa:** escolha de vara, isca e ajuda; plaquinha do peixe; "Mudou!"; apresentação do peixe fisgado; balão da vovó no tutorial (moldura baixa, sem tábua); confirmação e avisos que ainda sejam um retângulo creme.
  O cartão do peixe pego ganha a moldura e a tábua ("Novo no almanaque!", "Pegou!"), mantendo o tamanho compacto. Os três botões de baixo (Vara, Isca, Ajuda) usam `win_card`, e `win_card_on` no que está aberto.
- Texto: fonte da madeira, título creme com contorno, 14 u no mínimo nos nomes e 12 no resto, nada cortado nem saindo do cartão. Lista que não couber rola.
- Nenhum `StyleBoxFlat` como fundo de janela na pesca; continua só em etiqueta pequena.
