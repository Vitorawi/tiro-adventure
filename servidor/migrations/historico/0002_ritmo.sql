-- O ritmo do jogo: cada partida de minijogo numa linha, e cada marco com o retrato daquele momento.

ALTER TABLE marcos ADD COLUMN dados TEXT NOT NULL DEFAULT '{}';
-- missao:<id>  {cap, tipo, quem, aberta, jogo}: segundos que ficou aberta (relógio) e segundos jogando até fazer
-- capitulo:<n> {t, moedas, fase, feito}: segundos de jogo até ali e todos os contadores (a diferença é o que se fez no capítulo)

CREATE TABLE partidas (
  jogo TEXT NOT NULL,
  sessao INTEGER NOT NULL,
  n INTEGER NOT NULL,                           -- o passo desta partida
  em INTEGER NOT NULL,
  minijogo TEXT NOT NULL,                       -- bolinha, passeio, pesca, cozinhar_junto...
  alvo TEXT NOT NULL DEFAULT '',                -- o caminho, o peixe, o prato, o truque
  capitulo INTEGER NOT NULL DEFAULT 0,
  nivel INTEGER,
  estrelas INTEGER,
  pontos INTEGER,
  segundos REAL,
  desistiu INTEGER NOT NULL DEFAULT 0,
  canal TEXT NOT NULL,
  versao TEXT NOT NULL DEFAULT '',
  PRIMARY KEY (jogo, sessao, n)
) WITHOUT ROWID;
