# Servidor do Tiro Adventure (Cloudflare)

Contas, jogos salvos e histórico do que cada pessoa faz. Um Worker (`src/`) e dois bancos D1. Desenho e decisões em `docs/plans/nuvem/README.md`.

| Peça | O que é |
|---|---|
| `src/index.ts` | rotas; `contas.ts` (visitante, criar, entrar, senha, apagar), `sincronizar.ts` (o único endereço usado enquanto se joga), `painel.ts` + `painel.html`, `limpeza.ts` (todo dia, 4h20) |
| `migrations/contas` | quem é a pessoa, aparelhos, entradas, jogos e cópias do save |
| `migrations/historico` | sessões, passos, estoque, economia por dia, marcos. Sem nome nem e-mail: só o uid do jogo |
| `test/` | `servidor.test.mjs` (motor do Cloudflare de verdade, `workerd`) e `jogo.test.mjs` (o Godot falando com ele) |

```bash
cd servidor && npm install
npm run tipos && npm run testar      # GODOT_BIN=... se o godot não estiver no PATH
npx wrangler deploy --env dev        # precisa de entrada no Cloudflare; os segredos já guardados lá ficam
npx wrangler d1 migrations apply tiro-historico-dev --env dev --remote
```

## Regras

- **Mudou tabela: migração nova e numerada**, nunca editar a que já rodou. Campo solto novo vai em `dados`/`resumo` (JSON) e não precisa de migração; para consultar rápido, coluna gerada, como `jogadores.capitulo`.
- **Mudou o formato do pacote: aumente `esq`** e continue aceitando o anterior (aparelhos ficam com versão velha por semanas).
- `passos` nunca é alterado. Resumo errado se refaz a partir dele (`extrato` é a visão linha a linha).
- Gravar passos é `INSERT` seco de propósito: pacote repetido ao mesmo tempo falha inteiro, somas junto, e o jogo manda de novo.
- Nenhum segredo no repositório (é público). `TEMPERO` só existe no Cloudflare; **perder ou trocar o valor invalida todas as senhas**.
- A conta do Cloudflare é dividida com o site do casamento: não mexa em `site-casamento*`, e não suba `TETO_LINHAS_DIA` no plano grátis (100 mil linhas por dia para a conta toda).
- Dev e prod são Workers e bancos separados; o servidor recusa canal trocado. Prod ainda não existe.
- E-mail: falta o binding `EMAIL` + `EMAIL_DE` (precisa de domínio próprio e do plano pago). Sem eles, `/v1/senha/pedir` responde `email_desligado`.

## Pacote de `/v1/sincronizar`

`[4 bytes: tamanho][carta: JSON em gzip][save em gzip, opcional]`. Na carta: `esq`, `agora`, `jogo {uid, lugar, canal, criado_em}`, `sessao {uid, comecou_em, ativo_s, fim, versao, plataforma, inicio, dados}`, `passos`, `resumo`, `save {rev_base, versao_save, salvo_em, marca}`.
Passo: `[n, ms desde o começo, tipo, alvo, onde, moedas, eco, conta, dados]`. Resposta: `ate_n` (até onde chegou), `rev`, `conflito`, `pausa_s`.

## Convite do painel

`/painel` só abre para conta com papel `equipe`. Convite novo: gravar em `codigos` (`tipo = 'equipe'`) o HMAC-SHA256 de `equipe:<código>` com o `TEMPERO`, com validade, e mandar `/painel#convite=<código>`. Vale uma vez.
