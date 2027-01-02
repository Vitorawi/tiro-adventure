-- Banco HISTORICO: o que foi feito em cada jogo. Aqui não há nome nem e-mail: só o uid do jogo.
-- Um passo = uma ação inteira da pessoa, com tudo o que ela mudou.

CREATE TABLE jogadores (                        -- uma linha por jogo: onde está hoje
  jogo TEXT PRIMARY KEY,
  canal TEXT NOT NULL,
  plataforma TEXT NOT NULL DEFAULT '',
  criado_em INTEGER NOT NULL,
  visto_em INTEGER NOT NULL,
  sessoes INTEGER NOT NULL DEFAULT 0,
  passos INTEGER NOT NULL DEFAULT 0,
  ativo_s INTEGER NOT NULL DEFAULT 0,
  versao TEXT NOT NULL DEFAULT '',
  capitulo INTEGER GENERATED ALWAYS AS (json_extract(resumo, '$.capitulo')) VIRTUAL,
  fase TEXT GENERATED ALWAYS AS (json_extract(resumo, '$.fase')) VIRTUAL,
  moedas INTEGER GENERATED ALWAYS AS (json_extract(resumo, '$.moedas')) VIRTUAL,
  resumo TEXT NOT NULL DEFAULT '{}'
) WITHOUT ROWID;

CREATE TABLE sessoes (                          -- da abertura do jogo até sair (ou 10 min fora)
  id INTEGER PRIMARY KEY,
  uid TEXT NOT NULL UNIQUE,
  jogo TEXT NOT NULL,
  comecou_em INTEGER NOT NULL,
  visto_em INTEGER NOT NULL,
  terminou_em INTEGER,
  ativo_s INTEGER NOT NULL DEFAULT 0,
  ultimo_n INTEGER NOT NULL DEFAULT 0,          -- até que passo já chegou
  canal TEXT NOT NULL,
  versao TEXT NOT NULL DEFAULT '',
  plataforma TEXT NOT NULL DEFAULT '',
  desvio_ms INTEGER NOT NULL DEFAULT 0,         -- relógio do servidor menos o do aparelho
  limpa INTEGER NOT NULL DEFAULT 0,             -- 1 = o passo a passo já venceu e saiu
  dados TEXT NOT NULL DEFAULT '{}'
);
CREATE INDEX sessoes_jogo ON sessoes (jogo, comecou_em);

CREATE INDEX sessoes_velhas ON sessoes (visto_em) WHERE limpa = 0;

CREATE TABLE passos (                           -- o livro completo; nunca é alterado
  sessao INTEGER NOT NULL,
  n INTEGER NOT NULL,                           -- 1, 2, 3... dentro da sessão
  em INTEGER NOT NULL,
  tipo TEXT NOT NULL,                           -- harvest, sold, feed, tela...
  alvo TEXT NOT NULL DEFAULT '',
  onde TEXT NOT NULL DEFAULT '',                -- tela em que a pessoa estava
  moedas INTEGER,                               -- saldo depois do passo
  eco TEXT,                                     -- {"coins": 30, "carrot": -5}: o que entrou e saiu
  conta TEXT,                                   -- contadores do jogo que andaram neste passo
  dados TEXT,
  PRIMARY KEY (sessao, n)
) WITHOUT ROWID;

CREATE TABLE estoque (                          -- o que cada jogo tem, já teve e já gastou
  jogo TEXT NOT NULL,
  recurso TEXT NOT NULL,
  tem INTEGER NOT NULL,
  entrou INTEGER NOT NULL DEFAULT 0,
  saiu INTEGER NOT NULL DEFAULT 0,
  primeiro_em INTEGER NOT NULL,
  ultimo_em INTEGER NOT NULL,
  PRIMARY KEY (jogo, recurso)
) WITHOUT ROWID;

CREATE TABLE economia_dia (                     -- de onde vem e para onde vai cada recurso, por dia
  dia INTEGER NOT NULL,
  canal TEXT NOT NULL,
  versao TEXT NOT NULL,
  motivo TEXT NOT NULL,                         -- o tipo do passo
  recurso TEXT NOT NULL,
  entrou INTEGER NOT NULL DEFAULT 0,
  saiu INTEGER NOT NULL DEFAULT 0,
  vezes INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (dia, canal, versao, motivo, recurso)
) WITHOUT ROWID;

CREATE TABLE jogadores_dia (                    -- quem jogou em cada dia e quanto (volta, retenção)
  dia INTEGER NOT NULL,
  jogo TEXT NOT NULL,
  canal TEXT NOT NULL,
  ativo_s INTEGER NOT NULL DEFAULT 0,
  passos INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (dia, jogo)
) WITHOUT ROWID;

CREATE TABLE marcos (                           -- a primeira vez de cada marco (capítulo, fase...)
  jogo TEXT NOT NULL,
  marco TEXT NOT NULL,
  em INTEGER NOT NULL,
  ativo_s INTEGER NOT NULL,                     -- minutos de jogo até ali
  sessao INTEGER NOT NULL,
  canal TEXT NOT NULL,
  PRIMARY KEY (jogo, marco)
) WITHOUT ROWID;

CREATE TABLE divergencias (                     -- o jogo abriu com um saldo que o livro não explica
  id INTEGER PRIMARY KEY,
  jogo TEXT NOT NULL,
  sessao INTEGER NOT NULL,
  em INTEGER NOT NULL,
  recurso TEXT NOT NULL,
  esperado INTEGER NOT NULL,
  veio INTEGER NOT NULL
);
CREATE INDEX divergencias_jogo ON divergencias (jogo);

CREATE TABLE tipos (                            -- catálogo que se preenche sozinho: cada tipo novo do jogo
  tipo TEXT PRIMARY KEY,
  visto_em INTEGER NOT NULL,
  versao TEXT NOT NULL
) WITHOUT ROWID;

CREATE TABLE uso (                              -- quanto o servidor gravou no dia (o teto sai daqui)
  dia INTEGER PRIMARY KEY,
  pedidos INTEGER NOT NULL DEFAULT 0,
  linhas INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE apagar (                           -- jogos que a pessoa mandou apagar; a limpeza vai tirando
  jogo TEXT PRIMARY KEY,
  pedido_em INTEGER NOT NULL
) WITHOUT ROWID;

-- O extrato da economia, linha por linha, sem gravar nada a mais.
CREATE VIEW extrato AS
SELECT s.jogo, s.canal, s.versao, p.sessao, p.n, p.em + s.desvio_ms AS em, p.tipo AS motivo, p.alvo, p.onde,
       e.key AS recurso, CAST(e.value AS INTEGER) AS mudou, p.moedas AS moedas_depois
FROM passos p JOIN sessoes s ON s.id = p.sessao, json_each(p.eco) e
WHERE p.eco IS NOT NULL;
