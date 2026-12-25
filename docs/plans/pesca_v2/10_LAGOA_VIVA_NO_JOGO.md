# Lagoa viva e briga de três cores no jogo (24/12/2026)

Aprovado pelo Vitor no laboratório (`tools/lab_briga/`) e levado para o jogo. Como funciona e onde está cada coisa: `README.md` desta pasta.

## Decisões da passagem para o jogo
- **Motor:** `lake_call.gd` e `lake_duel.gd` são o porte linha a linha de `lago.js` e `motor.js`, com o mesmo sorteio (`lake_rng.gd`).
  `lake_port_test` refaz 44 partidas gravadas no laboratório e tem de bater igual. Os números saem de `exportar.js`.
- **Lagoa única:** os três fundos já têm peixe; trocar a isca só muda quem vem para a frente (`Run.set_bait`). Só a minhoca gorda pede outra lagoa.
- **Vara não se escolhe:** vai sempre a melhor (`GameState.current_rod`); ela manda nas iscas que a pessoa pode levar.
- **Ajudas:** seis, uma por vez, cada uma com um efeito medido pelos robôs (`helps` no JSON). A primeira ganha já vai na linha.
- **Dificuldade por nível:** `levels[].diff` de 0,3 a 1,75; a primeira pescaria não falha e não gasta isca.
- **Sem isca:** a lagoa abre de vitrine; tocar na água ou no cartão diz onde conseguir (`LakeGame.can_drop`).
- **Sair:** o X fica sempre no mesmo canto, também com o cartão do fim aberto; só no meio da briga ele pergunta.
- **Nada engasga:** `LakeWarm` carrega as figuras e cria as letras grandes atrás da cortina; as dos peixes que entram depois vêm uma por
  quadro (`LakeArt.want_plan`). Letra grande é sempre a de tamanho `LakePen.BIG`, ampliada pelo desenho. Ao sair, `LakeArt.release()`.

## Arte
Peças novas por `tools/pesca_v3_art.py` (a partir de `tools/lab_briga/preparar.py`); caras de frente dos 13 peixes que faltavam por
`tools/pesca_frentes.py`. A arte que só a pesca antiga usava saiu do jogo (`RETIRED` em `tools/pesca_v2_art.py`); as poses do Tiro que dão
origem às novas moram em `tools/art/pesca_v2/poses/`.
