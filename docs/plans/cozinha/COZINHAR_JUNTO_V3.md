# Cozinhar junto v3: "Capricha, chef!" (24/12/2026, desenho aprovado; só a prévia existe, nada no jogo)

Pedido do Vitor: manter as etapas (a última pode melhorar), melhorar interface e mecânicas, ficar mais legal, desafiador e instigante, com a estética
dos minigames novos. "Quero algo que a pessoa se anime de tentar fazer 3 estrelas."
Alvos visuais: `tools/art/cozinha_v3/fonte/alvo_picar.jpg`, `alvo_mexer.jpg`, `alvo_montar.jpg` (prancha: `prancha_alvos.png`).

## 0. De onde veio
| Referência | O que ela ensina | Aqui |
|---|---|---|
| Cooking Mama | cada comida tem um gesto próprio; medalha no fim | **cada ingrediente é um brinquedo diferente** |
| Slice Master e jogos de fatiar | cortes certos seguidos sobem o multiplicador | sequência que atravessa as três etapas |
| Dave the Diver (servir o chá) | segurar e soltar na linha; servir bem dá gorjeta maior | a despejada curta antes de montar |
| Papa's (Freezeria, Pizzeria) | a montagem fica na tela do jeito que você fez | **montar a carinha no prato** |

## 1. O que está fraco hoje
- Metade da tela é HUD, janela e abas.
- Nada aperta: a linha de corte espera parada, a panela só pede giro, a concha só pede segurar.
- Todo prato joga igual, só a cenoura tem arte própria.
- A pessoa só descobre as estrelas no final, sem saber o que faltou, e não pode tentar de novo.

## 2. Ideia em uma linha
**Encha a barra das 3 estrelas em ~35 segundos: corte no ritmo, segure o ponto da panela e monte a carinha no prato.**

## 3. Tela
Tela cheia, sem HUD nem abas (como Bolinha, Chuva e Truques). Em cima, só a **barra das três estrelas** enchendo ao vivo e o X. O Tiro de chapéu de chef fica
atrás do balcão e reage a tudo. Embaixo, área livre para o polegar. Texto: só "Perfeito!", "Boa!" e o ×N da sequência.

## 4. As três etapas
### Picar (~12 s): cada ingrediente é um brinquedo
A linha da vez acende e um anel fecha em volta: cortar com o anel fechado é Perfeito. Cortar antes ou depois ainda vale. Os próximos ingredientes esperam na fila.
| Gesto | Ingredientes |
|---|---|
| **Fatiar** no ritmo | cenoura, abobrinha, banana, batata, batata-doce |
| **Abrir** com um corte longo e bater as sementes | abóbora, melancia, maçã |
| **Quebrar**: dois toques e puxar para os lados | ovo |
| **Debulhar**: esfregar | milho, peixe e peixe grande (escamas) |
| **Medir**: segurar e soltar na linha | aveia, arroz, leite |

### Mexer (~12 s): segurar o ponto
Girar mantém o ponteiro no verde; devagar gruda, rápido respinga. O que aparece no caminho:
- **Bolha:** incha e vai espirrar; toque nela a tempo.
- **Troca de lado:** a seta vira, gire ao contrário.
- **O Tiro pede:** ele late e aponta um tempero; toque no certo.

### Montar (~10 s): substitui o Servir
1. Uma despejada curta: segurar e soltar na linha.
2. A pinça balança com um pedaço do que você cortou: **toque para soltar** no contorno. De 3 a 5 peças formam um desenho (carinha do Tiro, patinha, coração, osso, flor).
3. Caiu torto, **fica torto**: a carinha sai engraçada, e é ela que aparece no cartão final.

## 5. Estrelas que dão vontade
- **Barra ao vivo:** dá para ver a terceira estrela chegando. Boa = 10, Perfeito = 15; seguidos: ×1,5 com 4, ×2 com 8, ×3 com 14. A sequência passa de uma etapa para outra.
- **Pontos pelo máximo do prato**, para um petisco de um ingrediente e uma sopinha de três terem a mesma régua. Cortes iniciais: 1 estrela sempre, 2 com 50%, 3 com 78%.
- **Toque final:** a última peça é dourada e vale o dobro. Quase sempre é ela que decide a terceira estrela.
- **"Faltou pouco!":** o cartão mostra a barra, a etapa que custou a estrela e o botão **Tentar de novo**, sem gastar ingrediente (nada é consumido até guardar ou dar).
- **O prêmio aparece antes:** no botão Cozinhar junto e no cartão, o que as 3 estrelas dão: fica pronto em 1/4 do tempo, a carroça paga mais, os amigos querem.
- **Prato perfeito:** tudo Perfeito põe uma coroa no prato, no Livro de receitas. Só enfeite.

## 6. Dificuldade
Cresce com o nível de cozinheiro que já existe (1 a 9), uma novidade por vez: bolha, troca de lado, pedido do Tiro, desenhos de 5 peças, pinça mais rápida.
Prato dominado e Mão leve continuam alargando as zonas: receita nova desafia, receita querida fica gostosa.
Errar nunca estraga o prato nem gasta ingrediente. Pular continua (1 estrela).

## 7. O que não muda
Contrato com o `GameState` (`cook(stars, together)`), corte de tempo 25/50/75%, ensopado secreto com 3 estrelas, Gororoba sem minigame, pontos de cozinheiro,
`together:<receita>`, missões e a lição `cook` (textos e alvos acompanham). A coroa seria campo opcional do prato; sem `SAVE_VERSION` novo.

## 8. Motor e arquivos (previsto)
- `scripts/state/cook_play.gd` (`CookPlay`, puro, passo 1/60: `plan/new_run/replay`), dados em `data/cooking.json`; tela `cook_together.gd` refeita com o mundo em arquivo próprio.
- Arte `tools/cozinha_v3_art.py` → `ui/cook_together/v3/`: cozinha inteira, Tiro chef (6 poses), 15 ingredientes inteiros e cortados, panela, pinça, tigela, peças da carinha.
- Testes do motor e da tela por toque, robô lento/médio/bom e capturas nas três resoluções.

## 9. Metas do robô (3 estrelas médio/bom)
Cozinheiro 1: 55/90 · 5: 40/80 · 9: 25/65. Lento nunca fica sem prato. Partida de 30 a 40 s.

## 10. Etapas
1. Motor, medida e tela com arte provisória (dá para jogar e sentir o ritmo).
2. Arte: cozinha, Tiro chef, os cinco gestos e os 15 ingredientes.
3. Cartão final, tentar de novo, coroa no Livro, lição e celular.

## 11. Prévia jogável (24/12/2026)
- Link privado do Vitor: https://claude.ai/artifact/7NipjF4razFX82SvNLfUXU (HTML em `tools/art/cozinha_v3/previa/`, números no `CONFIG` de `game.js`; arte por `recorte.py`; teste `teste_previa.py`).
- Decidido pelo Vitor: Tentar de novo livre, sem gastar ingrediente; **Pular também no menu** (1 estrela), além do X.
- Mudança sobre a seção 5: um erro desce UM degrau do multiplicador (×3 → ×2 → ×1,5 → ×1), não zera.
- Robô, 3 estrelas do médio em 36 partidas por nível: nível 1 24, nível 5 26, nível 9 16; perfeito sempre; lento 1 ou 2. Partida ~36 s. Falta conferir com gente e no celular.

### Prévia 2 (24/12/2026, retorno do Vitor: "girar muito instável", "nas bolhas solto e perco o ritmo", "não pediu para mudar de lado"); vale sobre a seção 4
- **Giro = quanto a direção do dedo virou** nos últimos 0,7 s (soma das viradas), não o ângulo em volta do centro da panela: círculo torto, pequeno ou fora do centro dá ponteiro firme.
- **Embalo:** soltar segura o ponteiro 0,7 s e depois ele cai devagar.
- **Bolha** estoura quando a colher passa (centro ou beirada da panela: fechar ou abrir o círculo, sem soltar); toque e segundo dedo também valem. Dura 2,6 s, uma por vez, nunca junto da troca ou do pedido.
- **Troca de lado em todos os níveis** (1/1/2 vezes), 1,6 s de aviso sem cobrar; o pedido do Tiro também não derruba o ponteiro.
- Cortes por nível de cozinheiro: 2ª estrela 50% → 62%, 3ª 80% → 92%. Teste `teste_mexer.py`.

### Prévia 3 (24/12/2026, retorno: "as bolhas ficam onde o dedo já está, vamos só deixar o girar e mudar o lado"; "a última etapa eu gostei, mas mais profissional e interessante"); vale sobre as seções 4, 5 e a prévia 2
- **Mexer = só girar e trocar de lado** (2/2/3 trocas, 10,5 s). Sem bolhas e sem pedido de tempero. Regra geral: nada importante embaixo do dedo.
- **Montar = empratamento de chef:** despejar → **creme** (bisnaga por arrasto relativo ×1,15, o dedo fica na madeira; 2 acertos pelo desvio médio; o traço fica como a pessoa fez, só sem o tremor) → **peças na pinça** → **tampa de prata** que revela o prato (um toque pula).
- Um desenho por prato: Carinha do Tiro, Girassol (o prato gira a cada pétala), Patinha. Modelo pequeno ao lado do Tiro.
- Arte: `fonte/guarnicoes.png` e `fonte/empratar.png` (Scenario, 8 CU). Expressão do Tiro troca com achatadinho, sem misturar dois rostos.
- Cortes: 2ª estrela 50% → 62%, 3ª 86% → 92% (nível 1 → 9). Robô médio 3★: 100/94/62%; lento: 18/4/0%. Falta calibrar com gente.
- Montar leva 11 a 17 s; partida 35 a 40 s. Testes `teste_montar.py`, `teste_mexer.py`, `teste_previa.py`.

### Prévia 4 (24/12/2026, retorno: "o mexer está estranho quando tem que mudar de lado"; "no ovo não está óbvio quando tem que clicar, e para o lado também"); vale sobre a prévia 3
- **Troca de lado = um momento próprio:** aviso amarelo 0,9 s antes; depois o relógio e o ponteiro PARAM, "Gire ao contrário!" no lugar do medidor, duas setas grandes girando no sentido certo e um anel que enche de verde (0,55 volta). Sem limite de tempo; virar em até 1,9 s = Perfeito ("Virou!"), depois = Boa, nunca fraco. Cada troca conta como acerto. Setinhas na beirada mostram o sentido o tempo todo.
- **Picar: regra única do anel.** Anel = hora de tocar ou cortar; fica verde e cheio na hora certa. Puxar, esfregar e sementes não têm mais anel, só uma folga (1,8 anel).
- **Frase fixa embaixo da tábua em todo gesto** ("Espere o anel..." → "Toque!"/"Corte!"; "Puxe para o lado!", "Toque nas sementes!", "Esfregue!", "Segure o dedo").
- **Ovo:** racha, deita, as metades balançam e abrem acompanhando o dedo; mãozinha sempre que é para puxar.
- Cada gesto tem a sua lição (`pull`, `seeds`, `turn`): antes a dica de puxar e a das sementes nunca apareciam.
- Robô médio 3★: 100/99/80%; lento 11/0/0%. Teste novo `teste_dicas.py`.

### Prévia 5 (24/12/2026, retorno: molho "ficar muito pequeno ou encher a cumbuca, deixa mais óbvio"; avisar onde começa o desenho; só desenhos de cachorro; óbvio que precisa apertar para encher; grãos mais óbvios); vale sobre a prévia 4
- **Segurar e soltar (aveia e tigela) usam a mesma peça:** botão grande "SEGURE" com mãozinha, que vira "SOLTE!" vermelho; medidor azul/verde/vermelho igual ao do Mexer; faixa verde dentro da tigela; palavra em cima. Tocar em qualquer lugar também vale. Soltou cedo: "Falta! Segure mais", sem castigo. Enchimento mais lento (0,42/s). Passou: espirra, mas o molho volta sozinho à altura certa, então o desenho sempre cabe.
- **Creme:** ponto verde pulsando com a etiqueta "Comece aqui", trilho claro do desenho e luz correndo no sentido. Arrasto 1:1: desenhar com o dedo em cima da linha funciona igual a arrastar embaixo.
- **Só desenhos de cachorro:** o Girassol saiu; a Papinha da roça vira **Ossinho** (contorno de osso em creme, patinhas e osso de abóbora, milho). Arte `fonte/ossinho.png`. Ideias para os próximos pratos: casinha, coleira, bolinha, Tiro dormindo.
- Robô médio 3★: 100/99/84%; lento 12/4/0%. Teste novo `teste_segure.py`.
