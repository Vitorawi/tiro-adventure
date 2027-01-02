# Nuvem: contas, jogo salvo e histórico

Pedido do Vitor (02/01/2027): dados do jogo no Cloudflare, entrar e recuperar senha, e ver tudo o que cada um faz (tempos, ordem, o que tem, já teve e vendeu) para contabilizar a economia. **Ninguém pode sentir no jogo.** Estado: pronto e testado, **desligado** em `game/data/cloud.json`; servidor de testes no ar (`tiro-adventure-dev`), sem uso.

## Hierarquia
conta → jogo (`GameState.game_id`, vai no save) → sessão (abrir até sair, ou 10 min fora) → passo (uma ação inteira).

## No jogo
- `autoload/cloud.gd` (`Cloud`): sessão, hora de mandar, conta. `scripts/cloud/step_recorder.gd`: um passo por `state_changed`, com os contadores de `GameState._count` (`count_tap`) e a diferença de moedas, itens, construções, coleção, animais e canteiros. `scripts/cloud/cloud_outbox.gd`: o que falta mandar, em `cloud/`.
- **Ação nova no jogo não precisa avisar nada.** Se mexer em moeda ou item sem contar nada, sai como `sem_motivo`: chame `GameState._tell("nome:alvo")` na ação. Confira com `tests/cloud_coverage.gd` (robô joga a semana, lista os nomes e fecha o livro).
- Nome do passo: primeiro contador que não esteja em `quiet_keys` (`cloud.json`), trocado por `names`.
- O save do aparelho sempre manda. Conflito entre aparelhos: `Cloud.save_conflict`, `keep_this_game()` ou `bring_game(uid)` (usa `SaveManager.adopt`, que nunca cobre outro jogo).
- Conta: `create_account`, `sign_in`, `ask_password_code`, `change_password`, `sign_out`, `delete_account`, `games` devolvem "" ou a frase pronta. **Faltam as telas.**
- Pelo editor e nos testes a nuvem nunca liga sozinha.

## Medido (máquina de testes, `tests/cloud_weight.gd`)
Ação de 9 ms sem diferença com a nuvem ligada; batida de 1 s 0,007 ms; guardar no disco 1,3 ms; pacote com save 1,2 ms e 5,6 KB (120 passos). Semana do robô: 340 a 380 passos, sem contar telas.

## Falta
1. OK do Vitor para ligar no TestFlight (`enabled.dev`) e medir no iPhone. 2. Telas de conta, no padrão de telas. 3. Domínio e plano pago para o e-mail. 4. Texto de privacidade (crianças). 5. Servidor prod. 6. Com muitos jogadores, mandar `passos` para o Basin/R2 e deixar só os resumos no D1.
7. Visitante que fica 180 dias sem abrir perde a entrada e o jogo dele passa a ser recusado (`jogo_de_outra_conta`): decidir antes do público (prazo maior ou número novo de jogo).
