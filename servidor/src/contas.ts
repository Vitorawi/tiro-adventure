import type { Ambiente } from "./ambiente";
import { conferirSenha, guardarSenha, resumoDe, seisNumeros, selo, sorteado, iguais } from "./cripto";
import { bytes as responder, json, lerJson, objeto, Recusa, texto, uid, type Objeto } from "./http";

const DIA = 86_400_000;
/** Uma entrada vale 180 dias sem uso; cada dia jogado renova. */
const ACESSO_DURA = 180 * DIA;
const CODIGO_DURA = 15 * 60_000;
const CODIGO_TENTATIVAS = 5;

export interface Quem {
  conta: number;
  contaUid: string;
  aparelho: number | null;
  tipo: string;
  papel: string;
  resumo: string;
}

/** Conta uma tentativa; passou de `max` na janela, recusa. */
export async function frear(amb: Ambiente, chave: string, max: number, janela: number): Promise<void> {
  const agora = Date.now();
  const linha = await amb.CONTAS.prepare(
    `INSERT INTO freios (chave, vezes, ate) VALUES (?1, 1, ?2)
     ON CONFLICT (chave) DO UPDATE SET vezes = iif(ate < ?3, 1, vezes + 1), ate = iif(ate < ?3, ?2, ate)
     RETURNING vezes`,
  ).bind(chave, agora + janela, agora).first<{ vezes: number }>();
  if ((linha?.vezes ?? 0) > max) throw new Recusa(429, "muitas_tentativas", "Muitas tentativas. Espere um pouco.");
}

/** O endereço de internet nunca é guardado: só um selo dele, que não dá para desfazer. */
const deOnde = async (amb: Ambiente, pedido: Request) =>
  (await selo(amb.TEMPERO, pedido.headers.get("CF-Connecting-IP") ?? "local")).slice(0, 24);

export async function quemE(amb: Ambiente, pedido: Request): Promise<Quem | null> {
  const acesso = /^Bearer ([0-9a-f]{64})$/.exec(pedido.headers.get("Authorization") ?? "")?.[1];
  if (!acesso) return null;
  const resumo = await resumoDe(acesso);
  const agora = Date.now();
  const l = await amb.CONTAS.prepare(
    `SELECT a.conta_id, a.aparelho_id, a.usado_em, c.uid, c.tipo, c.papel
     FROM acessos a JOIN contas c ON c.id = a.conta_id WHERE a.resumo = ? AND a.expira_em > ?`,
  ).bind(resumo, agora).first<{ conta_id: number; aparelho_id: number | null; usado_em: number; uid: string; tipo: string; papel: string }>();
  if (!l) return null;
  if (agora - l.usado_em > DIA) {
    await amb.CONTAS.batch([
      amb.CONTAS.prepare("UPDATE acessos SET usado_em = ?, expira_em = ? WHERE resumo = ?").bind(agora, agora + ACESSO_DURA, resumo),
      amb.CONTAS.prepare("UPDATE contas SET vista_em = ? WHERE id = ?").bind(agora, l.conta_id),
    ]);
  }
  return { conta: l.conta_id, contaUid: l.uid, aparelho: l.aparelho_id, tipo: l.tipo, papel: l.papel, resumo };
}

export async function exigir(amb: Ambiente, pedido: Request): Promise<Quem> {
  const quem = await quemE(amb, pedido);
  if (!quem) throw new Recusa(401, "sem_acesso", "Entre de novo na sua conta.");
  return quem;
}

async function abrirAcesso(amb: Ambiente, conta: number, aparelho: Objeto): Promise<string> {
  const acesso = sorteado(32);
  const agora = Date.now();
  const linha = await amb.CONTAS.prepare(
    `INSERT INTO aparelhos (conta_id, uid, plataforma, modelo, sistema, idioma, criado_em, visto_em)
     VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?7)
     ON CONFLICT (conta_id, uid) DO UPDATE SET visto_em = ?7, sistema = excluded.sistema RETURNING id`,
  ).bind(conta, uid(aparelho.uid, "aparelho"), texto(aparelho.plataforma, 20), texto(aparelho.modelo, 60),
    texto(aparelho.sistema, 60), texto(aparelho.idioma, 12), agora).first<{ id: number }>();
  await amb.CONTAS.prepare(
    "INSERT INTO acessos (resumo, conta_id, aparelho_id, criado_em, usado_em, expira_em) VALUES (?, ?, ?, ?, ?, ?)",
  ).bind(await resumoDe(acesso), conta, linha!.id, agora, agora, agora + ACESSO_DURA).run();
  return acesso;
}

const anotar = (amb: Ambiente, conta: number, acao: string, dados: Objeto = {}) =>
  amb.CONTAS.prepare("INSERT INTO diario_conta (conta_id, em, acao, dados) VALUES (?, ?, ?, ?)")
    .bind(conta, Date.now(), acao, JSON.stringify(dados));

/** Primeira vez no jogo: conta sem e-mail, criada sem a pessoa perceber. */
export async function visitante(amb: Ambiente, pedido: Request): Promise<Response> {
  await frear(amb, `visitante:${await deOnde(amb, pedido)}`, 30, DIA);
  const corpo = await lerJson(pedido);
  const aparelho = objeto(corpo.aparelho);
  uid(aparelho.uid, "aparelho");
  const agora = Date.now();
  const contaUid = sorteado(16);
  const linha = await amb.CONTAS.prepare("INSERT INTO contas (uid, criada_em, vista_em) VALUES (?, ?, ?) RETURNING id")
    .bind(contaUid, agora, agora).first<{ id: number }>();
  return json({ acesso: await abrirAcesso(amb, linha!.id, aparelho), conta: contaUid, tipo: "visitante" });
}

function lerEmail(v: unknown): { email: string; chave: string } {
  const email = texto(v, 200).trim();
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/.test(email)) throw new Recusa(400, "email_invalido", "Confira o e-mail.");
  return { email, chave: email.toLowerCase() };
}

function lerSenha(v: unknown): string {
  if (typeof v !== "string" || v.length < 8) throw new Recusa(400, "senha_curta", "A senha precisa de 8 letras ou mais.");
  if (v.length > 200) throw new Recusa(400, "senha_longa", "A senha está longa demais.");
  return v;
}

/** O visitante vira conta com e-mail e senha: a mesma conta, com os mesmos jogos. */
export async function criar(amb: Ambiente, pedido: Request): Promise<Response> {
  const quem = await exigir(amb, pedido);
  await frear(amb, `criar:${await deOnde(amb, pedido)}`, 20, DIA);
  if (quem.tipo !== "visitante") throw new Recusa(409, "ja_tem_conta", "Você já tem uma conta.");
  const corpo = await lerJson(pedido);
  const { email, chave } = lerEmail(corpo.email);
  const senha = lerSenha(corpo.senha);
  const ocupado = "Este e-mail já tem conta. Toque em Entrar.";
  if (await amb.CONTAS.prepare("SELECT 1 FROM contas WHERE email_chave = ?").bind(chave).first())
    throw new Recusa(409, "email_ja_usado", ocupado);
  const agora = Date.now();
  const segredo = await guardarSenha(amb.TEMPERO, senha);
  try {
    await amb.CONTAS.batch([
      amb.CONTAS.prepare("UPDATE contas SET tipo = 'jogador', email = ?, email_chave = ?, nome = ? WHERE id = ?")
        .bind(email, chave, texto(corpo.nome, 40).trim(), quem.conta),
      amb.CONTAS.prepare("INSERT INTO credenciais (conta_id, tipo, segredo, criada_em, trocada_em) VALUES (?, 'senha', ?, ?, ?)")
        .bind(quem.conta, segredo, agora, agora),
      anotar(amb, quem.conta, "criou"),
    ]);
  } catch (e) {
    if (String(e).includes("UNIQUE")) throw new Recusa(409, "email_ja_usado", ocupado); // dois pedidos ao mesmo tempo
    throw e;
  }
  return json({ ok: true, conta: quem.contaUid, tipo: "jogador" });
}

/** Entrar num aparelho. Se ele jogava como visitante, os jogos dali passam para a conta. */
export async function entrar(amb: Ambiente, pedido: Request): Promise<Response> {
  const corpo = await lerJson(pedido);
  const { chave } = lerEmail(corpo.email);
  const senha = texto(corpo.senha, 200);
  await frear(amb, `entrar:${await deOnde(amb, pedido)}`, 60, 3_600_000);
  await frear(amb, `entrar:${await selo(amb.TEMPERO, chave)}`, 10, 15 * 60_000);
  const l = await amb.CONTAS.prepare(
    "SELECT c.id, c.uid, c.nome, k.segredo FROM contas c JOIN credenciais k ON k.conta_id = c.id AND k.tipo = 'senha' WHERE c.email_chave = ?",
  ).bind(chave).first<{ id: number; uid: string; nome: string; segredo: string }>();
  // Sem conta, gasta o mesmo tempo: a demora não diz se o e-mail existe.
  const { certa, antiga } = await conferirSenha(amb.TEMPERO, senha, l?.segredo ?? `pbkdf2-sha256$100000$${"00".repeat(16)}$${"00".repeat(32)}`);
  if (!l || !certa) throw new Recusa(401, "nao_confere", "E-mail ou senha não conferem.");
  if (antiga) await trocarSegredo(amb, l.id, senha).run();
  const antes = await quemE(amb, pedido);
  if (antes && antes.tipo === "visitante" && antes.conta !== l.id) {
    await amb.CONTAS.batch([
      amb.CONTAS.prepare("UPDATE jogos SET conta_id = ? WHERE conta_id = ?").bind(l.id, antes.conta),
      amb.CONTAS.prepare("DELETE FROM contas WHERE id = ?").bind(antes.conta),
      anotar(amb, l.id, "juntou_visitante"),
    ]);
  }
  const acesso = await abrirAcesso(amb, l.id, objeto(corpo.aparelho));
  await amb.CONTAS.batch([
    anotar(amb, l.id, "entrou"),
    amb.CONTAS.prepare("DELETE FROM freios WHERE chave = ?").bind(`entrar:${await selo(amb.TEMPERO, chave)}`),
  ]);
  return json({ acesso, conta: l.uid, nome: l.nome, tipo: "jogador", jogos: await jogosDe(amb, l.id) });
}

const trocarSegredo = (amb: Ambiente, conta: number, segredo: string) =>
  amb.CONTAS.prepare(
    `INSERT INTO credenciais (conta_id, tipo, segredo, criada_em, trocada_em) VALUES (?1, 'senha', ?2, ?3, ?3)
     ON CONFLICT (conta_id, tipo) DO UPDATE SET segredo = ?2, trocada_em = ?3`,
  ).bind(conta, segredo, Date.now());

export async function sair(amb: Ambiente, pedido: Request): Promise<Response> {
  const quem = await exigir(amb, pedido);
  await amb.CONTAS.prepare("DELETE FROM acessos WHERE resumo = ?").bind(quem.resumo).run();
  return json({ ok: true });
}

/** Responde igual exista ou não a conta, para ninguém descobrir quem joga. */
export async function pedirSenha(amb: Ambiente, pedido: Request, ctx: ExecutionContext): Promise<Response> {
  const { email, chave } = lerEmail((await lerJson(pedido)).email);
  if (!amb.EMAIL || !amb.EMAIL_DE) throw new Recusa(503, "email_desligado", "A recuperação de senha ainda não está ligada.");
  await frear(amb, `senha:${await deOnde(amb, pedido)}`, 20, 3_600_000);
  await frear(amb, `senha:${await selo(amb.TEMPERO, chave)}`, 4, 3_600_000);
  ctx.waitUntil(mandarCodigo(amb, email, chave).catch((e) => console.error(JSON.stringify({ o: "email", erro: String(e) }))));
  return json({ ok: true, fala: "Se este e-mail tem conta, o código já está a caminho." });
}

async function mandarCodigo(amb: Ambiente, email: string, chave: string): Promise<void> {
  const conta = await amb.CONTAS.prepare("SELECT id FROM contas WHERE email_chave = ?").bind(chave).first<{ id: number }>();
  if (!conta) return;
  const codigo = seisNumeros();
  const agora = Date.now();
  await amb.CONTAS.batch([
    amb.CONTAS.prepare("DELETE FROM codigos WHERE conta_id = ? AND tipo = 'senha'").bind(conta.id),
    amb.CONTAS.prepare("INSERT INTO codigos (tipo, conta_id, resumo, criado_em, expira_em) VALUES ('senha', ?, ?, ?, ?)")
      .bind(conta.id, await selo(amb.TEMPERO, `${conta.id}:${codigo}`), agora, agora + CODIGO_DURA),
  ]);
  await amb.EMAIL!.send({
    from: { email: amb.EMAIL_DE!, name: "Tiro Adventure" },
    to: email,
    subject: `${codigo} é o seu código do Tiro Adventure`,
    text: `Seu código para trocar a senha é ${codigo}.\n\nEle vale por 15 minutos. Se não foi você que pediu, pode ignorar este e-mail.`,
  });
}

/** Código certo: troca a senha, fecha todas as entradas antigas e já entra neste aparelho. */
export async function trocarSenha(amb: Ambiente, pedido: Request): Promise<Response> {
  const corpo = await lerJson(pedido);
  const { chave } = lerEmail(corpo.email);
  const senha = lerSenha(corpo.senha);
  await frear(amb, `trocar:${await deOnde(amb, pedido)}`, 30, 3_600_000);
  const errado = new Recusa(401, "codigo_errado", "Código errado ou vencido.");
  // Gasta a tentativa antes de conferir: pedidos ao mesmo tempo não ganham chances a mais.
  const l = await amb.CONTAS.prepare(
    `UPDATE codigos SET tentativas = tentativas + 1
     WHERE tipo = 'senha' AND usado_em IS NULL AND expira_em > ? AND tentativas < ?
       AND conta_id = (SELECT id FROM contas WHERE email_chave = ?)
     RETURNING id, conta_id, resumo`,
  ).bind(Date.now(), CODIGO_TENTATIVAS, chave).first<{ id: number; conta_id: number; resumo: string }>();
  if (!l || !iguais(await selo(amb.TEMPERO, `${l.conta_id}:${texto(corpo.codigo, 12).trim()}`), l.resumo)) throw errado;
  const segredo = await guardarSenha(amb.TEMPERO, senha);
  const usado = await amb.CONTAS.prepare("UPDATE codigos SET usado_em = ? WHERE id = ? AND usado_em IS NULL")
    .bind(Date.now(), l.id).run();
  if (usado.meta.changes !== 1) throw errado;
  await amb.CONTAS.batch([
    trocarSegredo(amb, l.conta_id, segredo),
    amb.CONTAS.prepare("DELETE FROM acessos WHERE conta_id = ?").bind(l.conta_id),
    amb.CONTAS.prepare("UPDATE contas SET email_confirmado_em = ? WHERE id = ?").bind(Date.now(), l.conta_id),
    anotar(amb, l.conta_id, "trocou_senha"),
  ]);
  return json({ acesso: await abrirAcesso(amb, l.conta_id, objeto(corpo.aparelho)), jogos: await jogosDe(amb, l.conta_id) });
}

async function jogosDe(amb: Ambiente, conta: number): Promise<Objeto[]> {
  const { results } = await amb.CONTAS.prepare(
    "SELECT uid, lugar, canal, criado_em, visto_em, rev, marca, resumo FROM jogos WHERE conta_id = ? AND apagado_em IS NULL ORDER BY visto_em DESC",
  ).bind(conta).all<Objeto & { resumo: string }>();
  return results.map((j) => ({ ...j, resumo: JSON.parse(j.resumo) }));
}

export async function minhaConta(amb: Ambiente, pedido: Request): Promise<Response> {
  const quem = await exigir(amb, pedido);
  const c = await amb.CONTAS.prepare("SELECT uid, tipo, nome, email, criada_em FROM contas WHERE id = ?").bind(quem.conta).first<Objeto>();
  return json({ conta: c, jogos: await jogosDe(amb, quem.conta) });
}

/** Baixar o jogo salvo (a cópia que vale, ou a do conflito com ?conflito=1). */
export async function baixarCopia(amb: Ambiente, pedido: Request, jogoUid: string): Promise<Response> {
  const quem = await exigir(amb, pedido);
  const conflito = new URL(pedido.url).searchParams.has("conflito");
  const c = await amb.CONTAS.prepare(
    `SELECT c.rev, c.versao_save, c.marca, c.conteudo FROM copias c JOIN jogos j ON j.id = c.jogo_id
     WHERE j.uid = ? AND j.conta_id = ? AND j.apagado_em IS NULL AND c.motivo = ? ${conflito ? "" : "AND c.rev = j.rev"}
     ORDER BY c.id DESC LIMIT 1`,
  ).bind(uid(jogoUid, "jogo"), quem.conta, conflito ? "conflito" : "normal")
    .first<{ rev: number; versao_save: number; marca: string; conteudo: number[] }>();
  if (!c) throw new Recusa(404, "sem_copia");
  return bytes(c);
}

const bytes = (c: { rev: number; versao_save: number; marca: string; conteudo: number[] }) =>
  responder(new Uint8Array(c.conteudo), { "X-Rev": String(c.rev), "X-Versao-Save": String(c.versao_save), "X-Marca": c.marca });

/** A pessoa apagou um jogo no aparelho. */
export async function apagarJogo(amb: Ambiente, pedido: Request, jogoUid: string): Promise<Response> {
  const quem = await exigir(amb, pedido);
  const j = await amb.CONTAS.prepare("UPDATE jogos SET apagado_em = ? WHERE uid = ? AND conta_id = ? RETURNING id")
    .bind(Date.now(), uid(jogoUid, "jogo"), quem.conta).first();
  if (!j) throw new Recusa(404, "sem_jogo");
  return json({ ok: true });
}

/** Apagar a conta de verdade (a Apple exige): dados pessoais e jogos agora, o histórico na próxima limpeza. */
export async function apagarConta(amb: Ambiente, pedido: Request): Promise<Response> {
  const quem = await exigir(amb, pedido);
  if (quem.tipo !== "visitante") {
    await frear(amb, `apagar:${quem.conta}`, 10, 3_600_000);
    const l = await amb.CONTAS.prepare("SELECT segredo FROM credenciais WHERE conta_id = ? AND tipo = 'senha'")
      .bind(quem.conta).first<{ segredo: string }>();
    const senha = texto((await lerJson(pedido)).senha, 200);
    if (!l || !(await conferirSenha(amb.TEMPERO, senha, l.segredo)).certa) throw new Recusa(401, "nao_confere", "A senha não confere.");
  }
  const { results } = await amb.CONTAS.prepare("SELECT uid FROM jogos WHERE conta_id = ?").bind(quem.conta).all<{ uid: string }>();
  // Primeiro o pedido de limpeza: se algo falhar depois, a pessoa tenta de novo e nada fica para trás.
  await amb.HISTORICO.prepare("INSERT OR IGNORE INTO apagar (jogo, pedido_em) SELECT value, ?2 FROM json_each(?1)")
    .bind(JSON.stringify(results.map((r) => r.uid)), Date.now()).run();
  await amb.CONTAS.batch([
    amb.CONTAS.prepare("DELETE FROM diario_conta WHERE conta_id = ?").bind(quem.conta),
    amb.CONTAS.prepare("DELETE FROM contas WHERE id = ?").bind(quem.conta),
  ]);
  return json({ ok: true });
}
