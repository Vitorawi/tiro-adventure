# Pesca v2: "A lagoa viva" (APROVADA pelo Vitor em 23/12/2026: "gostei da ideia, pode fazer bem completo")

Elenco, peças e almanaque em `02_PEIXES.md` (vale sobre a seção 6); contrato do motor em `03_MOTOR.md`.

Pedido do Vitor: repensar a pesca inteira. A parte do lago é ruim (não dá para ver a boia nem o "!") e o minigame precisa ser mais
dinâmico, divertido, variado e difícil. Alvos visuais: `tools/art/pesca_v2/fonte/alvo_atrair.png` e `alvo_briga.png`.
Substitui o fluxo do lago (`FishingFlow`, `FishingPanel`, `FishingBobber`) e a barra (`FishingGame`/`FishingSim`). Peixes, varas, iscas,
pratos, missões e contadores continuam.

## 0. O que está fraco hoje
- **Lago:** tudo acontece num pedacinho do mapa; boia de ~16 px, "!" de 26 px, HUD e abas por cima, metade da tela é grama.
- **Espera:** 4 a 10 s sem fazer nada. O peixe é sorteado escondido: você não escolhe nem vê.
- **Briga:** uma barra vertical num quadro. Não há água, nem peixe de verdade, nem Tiro. Os nove peixes são o mesmo jogo com outra velocidade.
- **Vara e nível não mudam a barra:** `bar_base` 0,459 já passa do teto `bar_max` 0,34, então a barra fica sempre igual (a vara só muda o
  dreno da rede e o repique).

## 1. De onde veio
| Referência | O que ela ensina | Aqui |
|---|---|---|
| Zelda: Link's Awakening | lagoa vista de lado; você VÊ os peixes e leva a isca até o que quer | a **lagoa em corte** e escolher o peixe |
| Zelda: Ocarina of Time / Twilight Princess | mexer a isca para provocar; o peixe luta para fugir | o **jeitinho** de cada peixe |
| Jogos de pesca com linha (Fable, Sea of Stars) | recolher quando ele cansa, aliviar quando ele puxa | a **linha que muda de cor** |
| Ridiculous Fishing | a subida também é jogo: desviar e juntar coisas no caminho | bolhas de prêmio e galhos na subida |
| Dredge | cada tipo de peixe é um desafio diferente | cada espécie com um **golpe** próprio |
| Stardew Valley (o nosso hoje) | barra estressa num jogo calmo e cansa se for a única mecânica | sai |

Fontes: taxonomia de Davide Aversa (Game Developer), Practice Flip, GameDev's Journey, Dredge Wiki, Zelda Wiki, Wikipedia (Ridiculous Fishing).

## 2. Ideia em uma linha
**Escolha um peixe, provoque com a isca e traga-o até o Tiro puxando para o lado contrário.** Tudo na mesma cena, sem trocar de tela.

## 3. A cena
- Tocou na lagoa do Sítio: a câmera mergulha nela e abre a tela cheia (sem HUD nem abas, X com confirmação só durante a briga).
- Em cima (28%): céu, vila, cachoeira, deque com o **Tiro** e a vara. Embaixo: a água cortada de lado.
- **Três fundos**, a câmera desce com a isca: **Raso** (claro), **Meio** (verde-azulado, tronco e pedras) e **Fundo** (azul-escuro).
  Vara de bambu chega ao Raso, molinete ao Meio, vara do pescador ao Fundo. O Fundo aparece desde o começo, com vultos: dá vontade de voltar.
- De 5 a 7 peixes nadando, cada um do tamanho que tem de verdade. **Espécie que você nunca pegou é só um vulto.** Peixe grande = briga maior.
- A lagoa muda: manhã, tarde e noite (vaga-lumes, peixes de fundo sobem). No mapa ficam só brilhos e um peixe que pula.

## 4. Atrair (4 a 12 s, sempre fazendo algo)
1. **Lançar:** segurar e arrastar de lado mira onde a isca cai; soltar lança.
2. **Mexer a isca:** ela afunda sozinha; dedo encostado puxa para cima; arrastar leva um pouco para o lado. O dedo pode ficar em qualquer lugar da tela.
3. **Peixe interessado** vira para ela com "?" e chega perto. Cada um gosta de um jeito (o caderno de peixes registra depois da 1ª captura):
   pulinhos · parada no fundo · subindo devagar · fugindo dele.
4. Ele belisca (a isca treme de leve, 0 a 2 vezes) e **morde**: a isca some, a vara enverga, "!" grande, vibração. **Toque em qualquer lugar.**
   Janela de 1,0 s no nível 1 a 0,6 s no 10. Nos primeiros 0,3 s = **fisgada perfeita**: ele começa cansado.
- Tocou antes ou perdeu a hora: ele se assusta e se afasta. A isca fica, e há outros peixes ali. A isca só é gasta quando fisga.
- Sem relógio e sem castigo: esta metade é a parte calma.

## 5. A briga (o coração)
Um dedo só: **encostado = recolhe a linha; para os lados = puxa a vara para aquele lado** (arrasto relativo, como na Chuva).
| O peixe | Como se vê | O que fazer |
|---|---|---|
| **Calmo** | nada devagar | recolher: ele sobe |
| **Corre** para um lado | o corpo curva 0,35 s antes, seta coral | puxar para o lado **contrário**: cansa e não força a linha |
| **Mergulha** | cabeça para baixo | soltar e deixar a linha correr |
| **Salta** (perto da superfície) | sai da água em câmera lenta | soltar no ar; tocar no ponto mais alto = Perfeito |
| **Cansado** | estrelinhas, 2,5 s | recolher à vontade, sobe 3× mais rápido |

- **A linha é o medidor:** creme → amarela → laranja → vermelha tremendo. Não há barra para olhar; o olho fica no peixe.
- **Três nós.** Linha vermelha até o fim: solta um nó, o peixe desce um pouco e a briga continua. Sem nós, ele escapa (a isca vai junto, fica XP pequeno).
- **O caminho importa:** galhos e pedras com contorno coral prendem a linha; bolhas com moeda, isca ou item são pegas passando o peixe por elas.
- **Força do Tiro:** puxar certo enche a patinha. Cheia, toque no Tiro: ele crava as patas e puxa 2 s sem forçar a linha.
- **Final:** na beira, o Tiro espera com o puçá; tocar quando o peixe está em cima = "Na rede!". Errou, ele dá mais uma volta.
- Duração: lambari 6–8 s, tilápia ~15 s, pacu ~20 s, tucunaré ~28 s, pintado ~40 s, lendário 60–75 s.

## 6. Cada peixe luta do seu jeito
| Peixe | Fundo | Gosta de | Golpe |
|---|---|---|---|
| Lambari | Raso | pulinhos | ziguezague curto; o cardume vem atrás: dá para trazer 2 ou 3 |
| Cará | Raso | parada perto das plantas | enfia-se nas plantas: puxar de um lado e do outro solta |
| Tilápia | Raso | subindo devagar | alterna os lados com calma (é a professora do "lado contrário") |
| Carpa | Meio | parada no fundo | mergulha e levanta lodo: some por 1 s, siga a linha |
| Pacu | Meio | perto da superfície | saltos |
| Tambaqui | Meio | parada, depois um puxão | cabo de guerra: corridas longas e pesadas |
| Traíra | Fundo | fugindo dela | finge um lado e vai para o outro; rói a linha (não aguenta laranja muito tempo) |
| Tucunaré | Fundo | rápida, fugindo | corrida + dois ou três saltos seguidos |
| Pintado | Fundo | parada no escuro | dá a volta nos troncos; três fôlegos |
| Dourado secreto | — | minhoca gorda | mistura de todos; continua valendo só com Perfeito |

**Lendários** (depois do nível 5, no máximo um por dia, avisado por um vulto enorme): **Dona Barriguda** (tambaqui), **Relâmpago** (tucunaré) e
**Vovô do Fundo** (pintado). Três fases, golpe novo em cada uma. Escapou, volta outro dia. Rendem foto no Álbum e troféu na Casa.

## 7. Dificuldade e variedade
Nível de pesca de 1 a 10 (hoje vai até 5), sobe com XP e nunca desce. Vale para a lagoa inteira; o tamanho e a espécie do peixe somam por cima.
| Nível | Novidade |
|---|---|
| 1 | "Puxe para o lado contrário!" |
| 2 | bolhas de prêmio |
| 3 | galhos no caminho |
| 4 | saltos |
| 5 | tartaruga curiosa: quer a isca; um toque e ela vai embora |
| 6 | correnteza da cachoeira empurra para um lado |
| 7 | finta: o peixe troca de lado no meio da corrida |
| 8 | lontra ladra: persegue o peixe fisgado; toque nela |
| 9 | noite de peixe grande: menos luz, vultos maiores |
| 10 | tudo junto |

- **Sequência:** peixes seguidos sem escapar trazem peixes maiores e raros (até ×3). Sair da lagoa zera. É o "só mais um".
- **Desafio do dia** da vovó ("uma tilápia grande", "sem perder nó"), como na Bolinha e na Chuva.
- **Coleção de 8 boias**, só enfeite.
- **Tiro animado:** com ele animado, a linha ganha uma bolha de moedas a mais na água rasa da isca (entra no plano, não no motor).
- **As varas passam a valer:** chegam mais fundo, a linha esquenta mais devagar e a do pescador tem 4 nós.
- **Três patinhas por peixe:** fisgou bem · não perdeu nó · na rede de primeira. Três = "perfeito" (o que as missões já contam).

## 8. O que não muda
- Os 9 peixes + o dourado, as 3 varas, as iscas (cada isca atrai o seu grupo), preços, pratos, caderno, geladeira cheia e baú (vira um baú no fundo).
- Missões e contadores (`fish`, `fish:<id>`, `fish_size:*`, `fish_big`, `fish_perfect`...). Peixe pedido por missão **sempre está na lagoa**.
- O tamanho passa a ser do peixe que você vê (e escolhe), não da nota. A garantia de um Grande a cada 8 continua.
- `SAVE_VERSION` 47; campos novos opcionais.
- Tutorial da vovó refeito e mais curto: lançar, provocar, tocar, puxar para o lado. O primeiro lambari não escapa.

## 9. Como construir (ordem)
1. **Motor puro** `LakeFishing` + `data/lake_fishing.json` (passo fixo, mesma semente = mesma pescaria, o `GameState` refaz pelos toques), robôs fraco/médio/bom.
2. **Cena jogável com arte provisória**, para o Vitor sentir a briga no celular **antes** de gastar com arte. Portão.
3. **Arte** (Scenario): fundos em camadas, peixes em quadros de nado, Tiro puxando/com puçá, objetos, interface.
4. Tela final, som/vibração, tutorial, missões e retirada do fluxo antigo.
5. Níveis 5–10, lendários, sequência, desafio e boias.

Metas para os robôs (a calibrar): pessoa média traz 95% dos peixes do Raso, 75% do Meio, 55% do Fundo e ~30% dos lendários.

## 10. Ideias que ficaram de fora
- **Só a descida/subida (Ridiculous Fishing):** muito divertido, mas vira arcade e fica parecido com a Chuva.
- **Só ritmo (Dredge):** fácil de fazer, mas o olho fica num anel e não no peixe.
- **Lixo na linha:** o Vitor já tinha dito que não.
