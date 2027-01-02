-- Banco CONTAS: quem é a pessoa, em que aparelhos entra e o jogo salvo. Nada de histórico aqui.
-- Horários sempre em milissegundos Unix (UTC). Colunas "dados"/"resumo" são JSON para crescer sem migração.

CREATE TABLE contas (
  id INTEGER PRIMARY KEY,
  uid TEXT NOT NULL UNIQUE,
  tipo TEXT NOT NULL DEFAULT 'visitante',      -- visitante (sem e-mail) | jogador
  papel TEXT NOT NULL DEFAULT 'jogador',       -- jogador | equipe (abre o painel)
  nome TEXT NOT NULL DEFAULT '',
  email TEXT,
  email_chave TEXT UNIQUE,                     -- e-mail normalizado, é por ele que se procura
  email_confirmado_em INTEGER,
  criada_em INTEGER NOT NULL,
  vista_em INTEGER NOT NULL,
  dados TEXT NOT NULL DEFAULT '{}'
);

-- Um jeito de entrar por linha. Hoje só senha; Apple e Google entram como novos tipos.
CREATE TABLE credenciais (
  conta_id INTEGER NOT NULL REFERENCES contas(id) ON DELETE CASCADE,
  tipo TEXT NOT NULL,
  segredo TEXT NOT NULL,                       -- senha: "pbkdf2-sha256$iterações$sal$resumo"
  criada_em INTEGER NOT NULL,
  trocada_em INTEGER NOT NULL,
  PRIMARY KEY (conta_id, tipo)
) WITHOUT ROWID;

CREATE TABLE aparelhos (
  id INTEGER PRIMARY KEY,
  conta_id INTEGER NOT NULL REFERENCES contas(id) ON DELETE CASCADE,
  uid TEXT NOT NULL,
  plataforma TEXT NOT NULL DEFAULT '',
  modelo TEXT NOT NULL DEFAULT '',
  sistema TEXT NOT NULL DEFAULT '',
  idioma TEXT NOT NULL DEFAULT '',
  criado_em INTEGER NOT NULL,
  visto_em INTEGER NOT NULL,
  UNIQUE (conta_id, uid)
);

-- Entradas abertas. Só o resumo do código de acesso fica guardado, nunca o código.
CREATE TABLE acessos (
  resumo TEXT PRIMARY KEY,
  conta_id INTEGER NOT NULL REFERENCES contas(id) ON DELETE CASCADE,
  aparelho_id INTEGER REFERENCES aparelhos(id) ON DELETE CASCADE,
  criado_em INTEGER NOT NULL,
  usado_em INTEGER NOT NULL,
  expira_em INTEGER NOT NULL
) WITHOUT ROWID;
CREATE INDEX acessos_conta ON acessos (conta_id);

-- Códigos de uso único: recuperar senha e convite do painel.
CREATE TABLE codigos (
  id INTEGER PRIMARY KEY,
  tipo TEXT NOT NULL,                          -- senha | equipe
  conta_id INTEGER REFERENCES contas(id) ON DELETE CASCADE,
  resumo TEXT NOT NULL,
  criado_em INTEGER NOT NULL,
  expira_em INTEGER NOT NULL,
  tentativas INTEGER NOT NULL DEFAULT 0,
  usado_em INTEGER
);
CREATE INDEX codigos_conta ON codigos (conta_id, tipo);

-- Cada "novo jogo" que a pessoa começa.
CREATE TABLE jogos (
  id INTEGER PRIMARY KEY,
  uid TEXT NOT NULL UNIQUE,                    -- criado no aparelho; é o único elo com o banco HISTORICO
  conta_id INTEGER NOT NULL REFERENCES contas(id) ON DELETE CASCADE,
  lugar INTEGER NOT NULL DEFAULT 1,            -- o espaço de save (1 a 5) no aparelho
  canal TEXT NOT NULL DEFAULT 'dev',
  criado_em INTEGER NOT NULL,
  visto_em INTEGER NOT NULL,
  apagado_em INTEGER,
  rev INTEGER NOT NULL DEFAULT 0,              -- cópia que vale; 0 = nenhuma ainda
  marca TEXT NOT NULL DEFAULT '',              -- impressão digital da cópia que vale
  resumo TEXT NOT NULL DEFAULT '{}'
);
CREATE INDEX jogos_conta ON jogos (conta_id);

-- Cópias do jogo salvo, compactadas do jeito que o aparelho mandou.
CREATE TABLE copias (
  id INTEGER PRIMARY KEY,
  jogo_id INTEGER NOT NULL REFERENCES jogos(id) ON DELETE CASCADE,
  rev INTEGER NOT NULL,                        -- em conflito: a rev de onde o aparelho partiu
  motivo TEXT NOT NULL DEFAULT 'normal',       -- normal | conflito
  dia INTEGER NOT NULL,                        -- AAAAMMDD: fica a última de cada dia
  criada_em INTEGER NOT NULL,
  salvo_em INTEGER NOT NULL,
  versao_save INTEGER NOT NULL,
  versao_jogo TEXT NOT NULL DEFAULT '',
  aparelho_id INTEGER,
  tamanho INTEGER NOT NULL,
  marca TEXT NOT NULL,
  resumo TEXT NOT NULL DEFAULT '{}',
  conteudo BLOB NOT NULL
);
CREATE INDEX copias_jogo ON copias (jogo_id, rev);

-- Contagem de tentativas (entrar, pedir código, criar visitante), por janela de tempo.
CREATE TABLE freios (
  chave TEXT PRIMARY KEY,
  vezes INTEGER NOT NULL,
  ate INTEGER NOT NULL
) WITHOUT ROWID;

-- O que aconteceu com a conta (entrou, trocou a senha, apagou...).
CREATE TABLE diario_conta (
  id INTEGER PRIMARY KEY,
  conta_id INTEGER NOT NULL,
  em INTEGER NOT NULL,
  acao TEXT NOT NULL,
  dados TEXT NOT NULL DEFAULT '{}'
);
