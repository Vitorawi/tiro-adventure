import type { Ambiente } from "./ambiente";
import { exigir, type Quem } from "./contas";
import { dia, inteiro, json, lerAte, objeto, Recusa, texto, uid, type Objeto } from "./http";

/**
 * O único endereço que o jogo chama enquanto se joga. Um pacote leva os passos novos e, às vezes, o jogo salvo:
 *   [4 bytes: tamanho da carta][carta: JSON em gzip][jogo salvo em gzip, guardado do jeito que veio]
 * Pode ser mandado de novo à vontade: o que já chegou não conta duas vezes.
 */
const MAX_PACOTE = 1_600_000;
const MAX_CARTA = 4_000_000;
const MAX_COPIA = 1_500_000; // uma linha do D1 vai até 2 MB
const MAX_PASSOS = 1_000;
const MAX_JOGOS = 300;
const DIA_MS = 86_400_000;

type Mudancas = Record<string, number>;
interface Passo {
  n: number;
  em: number;
  tipo: string;
  alvo: string;
  onde: string;
  moedas: number | null;
  eco: Mudancas | null;
  conta: Mudancas | null;
  dados: Objeto | null;
}

export async function sincronizar(amb: Ambiente, pedido: Request): Promise<Response> {
  const quem = await exigir(amb, pedido);
  const pacote = await lerAte(pedido.body, MAX_PACOTE);
  if (pacote.byteLength < 5) throw new Recusa(400, "pacote_vazio");
  const fim = 4 + new DataView(pacote.buffer, pacote.byteOffset).getUint32(0, true);
  if (fim > pacote.byteLength) throw new Recusa(400, "pacote_cortado");
  const carta = await abrirCarta(pacote.subarray(4, fim));
  if (inteiro(carta.esq) !== 1) throw new Recusa(400, "esquema_desconhecido");

  const jogo = objeto(carta.jogo);
  const jogoUid = uid(jogo.uid, "jogo");
  const canal = texto(jogo.canal, 12) || "dev";
  // A versão publicada e a de testes nunca se misturam no mesmo banco.
  if ((canal === "prod") !== (amb.CANAL === "prod")) throw new Recusa(400, "canal_errado");
  const agora = Date.now();
  const dono = await acharJogo(amb, quem, jogoUid, jogo, canal, agora);

  const copia = pacote.subarray(fim);
  const [historico, salvo] = await Promise.all([
    gravarHistorico(amb, jogoUid, canal, jogo, carta, agora),
    copia.byteLength > 0 ? gravarCopia(amb, quem, dono, objeto(carta.save), copia, carta, agora) : { rev: dono.rev },
  ]);
  return json({ ok: true, ...historico, ...salvo });
}

async function abrirCarta(gz: Uint8Array): Promise<Objeto> {
  try {
    const aberto = new Blob([gz as Uint8Array<ArrayBuffer>]).stream().pipeThrough(new DecompressionStream("gzip"));
    return objeto(JSON.parse(new TextDecoder().decode(await lerAte(aberto, MAX_CARTA))));
  } catch (e) {
    if (e instanceof Recusa) throw e;
    throw new Recusa(400, "carta_invalida");
  }
}

interface Dono {
  id: number;
  rev: number;
  marca: string;
}

async function acharJogo(amb: Ambiente, quem: Quem, jogoUid: string, jogo: Objeto, canal: string, agora: number): Promise<Dono> {
  const achar = () =>
    amb.CONTAS.prepare("SELECT id, conta_id, rev, marca, apagado_em FROM jogos WHERE uid = ?").bind(jogoUid)
      .first<Dono & { conta_id: number; apagado_em: number | null }>();
  let l = await achar();
  if (!l) {
    await amb.CONTAS.prepare(
      `INSERT OR IGNORE INTO jogos (uid, conta_id, lugar, canal, criado_em, visto_em)
       SELECT ?1, ?2, ?3, ?4, ?5, ?6 WHERE (SELECT count(*) FROM jogos WHERE conta_id = ?2) < ?7`,
    ).bind(jogoUid, quem.conta, inteiro(jogo.lugar, 1, 9), canal, inteiro(jogo.criado_em) || agora, agora, MAX_JOGOS).run();
    l = await achar();
    if (!l) throw new Recusa(409, "jogos_demais");
  }
  if (l.conta_id !== quem.conta) throw new Recusa(403, "jogo_de_outra_conta");
  if (l.apagado_em !== null) throw new Recusa(410, "jogo_apagado");
  return l;
}

// --- O jogo salvo ---

async function gravarCopia(amb: Ambiente, quem: Quem, dono: Dono, save: Objeto, copia: Uint8Array, carta: Objeto, agora: number): Promise<Objeto> {
  if (copia.byteLength > MAX_COPIA) throw new Recusa(413, "save_grande_demais");
  const marca = texto(save.marca, 64);
  if (!/^[0-9a-f]{64}$/.test(marca)) throw new Recusa(400, "marca_invalida");
  if (marca === dono.marca) return { rev: dono.rev }; // já está aqui (a resposta se perdeu no caminho)
  const base = inteiro(save.rev_base, 0);
  const resumo = JSON.stringify(objeto(carta.resumo));
  const hoje = dia(agora);
  const campos = [hoje, agora, inteiro(save.salvo_em), inteiro(save.versao_save), texto(objeto(carta.sessao).versao, 40),
    quem.aparelho, copia.byteLength, marca, resumo, copia] as const;
  const colunas = "(jogo_id, rev, motivo, dia, criada_em, salvo_em, versao_save, versao_jogo, aparelho_id, tamanho, marca, resumo, conteudo)";
  if (base === dono.rev) {
    const r = await amb.CONTAS.batch([
      amb.CONTAS.prepare(
        `INSERT INTO copias ${colunas} SELECT ?1, ?2 + 1, 'normal', ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10, ?11, ?12
         WHERE (SELECT rev FROM jogos WHERE id = ?1) = ?2`,
      ).bind(dono.id, base, ...campos),
      amb.CONTAS.prepare("UPDATE jogos SET rev = rev + 1, marca = ?, visto_em = ?, resumo = ? WHERE id = ? AND rev = ?")
        .bind(marca, agora, resumo, dono.id, base),
      // Fica a última cópia de cada dia; a limpeza tira as antigas. Conflito resolvido também sai.
      amb.CONTAS.prepare(
        `DELETE FROM copias WHERE jogo_id = ?1 AND rev <= ?2 AND (dia = ?3 OR motivo = 'conflito')
         AND (SELECT rev FROM jogos WHERE id = ?1) = ?2 + 1`,
      ).bind(dono.id, base, hoje),
    ]);
    if (r[1].meta.changes === 1) return { rev: base + 1 };
  }
  // Outro aparelho andou com este jogo. Nada se perde: a cópia daqui fica guardada à parte até a pessoa escolher.
  await amb.CONTAS.batch([
    amb.CONTAS.prepare("DELETE FROM copias WHERE jogo_id = ? AND motivo = 'conflito' AND aparelho_id IS ?").bind(dono.id, quem.aparelho),
    amb.CONTAS.prepare(`INSERT INTO copias ${colunas} VALUES (?1, ?2, 'conflito', ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10, ?11, ?12)`)
      .bind(dono.id, base, ...campos),
  ]);
  const vale = await amb.CONTAS.prepare(
    "SELECT c.rev, c.salvo_em, c.resumo FROM copias c JOIN jogos j ON j.id = c.jogo_id AND j.rev = c.rev WHERE j.id = ? AND c.motivo = 'normal'",
  ).bind(dono.id).first<{ rev: number; salvo_em: number; resumo: string }>();
  return { rev: base, conflito: vale ? { ...vale, resumo: JSON.parse(vale.resumo) } : { rev: dono.rev } };
}

// --- O histórico ---

function mudancas(v: unknown): Mudancas | null {
  const sai: Mudancas = {};
  let quantas = 0;
  for (const [k, q] of Object.entries(objeto(v))) {
    const n = inteiro(q, -1e12, 1e12);
    if (n === 0 || ++quantas > 80) continue;
    sai[k.slice(0, 80)] = n;
  }
  return quantas > 0 ? sai : null;
}

/** No fio cada passo é uma lista, para pesar pouco: [n, ms desde o começo, tipo, alvo, onde, moedas, eco, conta, dados]. */
function lerPasso(v: unknown, comecou: number): Passo | null {
  if (!Array.isArray(v)) return null;
  const n = inteiro(v[0], 0);
  const tipo = texto(v[2], 60);
  if (n < 1 || tipo === "") return null;
  const dados = objeto(v[8]);
  return {
    n,
    em: comecou + inteiro(v[1], 0),
    tipo,
    alvo: texto(v[3], 80),
    onde: texto(v[4], 40),
    moedas: typeof v[5] === "number" ? inteiro(v[5]) : null,
    eco: mudancas(v[6]),
    conta: mudancas(v[7]),
    dados: Object.keys(dados).length > 0 && JSON.stringify(dados).length < 12_000 ? dados : null,
  };
}

interface SessaoGuardada {
  id: number;
  jogo: string;
  ultimo_n: number;
  ativo_s: number;
}

async function gravarHistorico(amb: Ambiente, jogo: string, canal: string, dadosJogo: Objeto, carta: Objeto, agora: number): Promise<Objeto> {
  const H = amb.HISTORICO;
  const s = objeto(carta.sessao);
  const sessaoUid = uid(s.uid, "sessao");
  const hoje = dia(agora);
  const [rs, rj, ru] = await H.batch([
    H.prepare("SELECT id, jogo, ultimo_n, ativo_s FROM sessoes WHERE uid = ?").bind(sessaoUid),
    H.prepare("SELECT ativo_s, sessoes FROM jogadores WHERE jogo = ?").bind(jogo),
    H.prepare("SELECT linhas FROM uso WHERE dia = ?").bind(hoje),
  ]);
  const velha = (rs.results[0] as SessaoGuardada | undefined) ?? null;
  const jogador = (rj.results[0] as { ativo_s: number; sessoes: number } | undefined) ?? null;
  if (velha && velha.jogo !== jogo) throw new Recusa(400, "sessao_de_outro_jogo");
  const ultimo = velha?.ultimo_n ?? 0;
  const gasto = (ru.results[0] as { linhas: number } | undefined)?.linhas ?? 0;
  if (gasto >= Number(amb.TETO_LINHAS_DIA)) {
    // Teto do dia: o aparelho segura os passos e manda depois. O jogo salvo continua entrando.
    return { ate_n: ultimo, pausa_s: 3_600 };
  }

  const comecou = inteiro(s.comecou_em) || agora;
  const desvioBruto = agora - (inteiro(carta.agora) || agora);
  const desvio = Math.abs(desvioBruto) > 120_000 ? desvioBruto : 0; // menos de 2 min é só a demora da rede
  const passos = (Array.isArray(carta.passos) ? carta.passos : []).slice(0, MAX_PASSOS)
    .map((p) => lerPasso(p, comecou))
    .filter((p): p is Passo => p !== null && p.n > ultimo)
    .sort((a, b) => a.n - b.n)
    .filter((p, i, t) => i === 0 || p.n !== t[i - 1].n);
  const ateN = passos.at(-1)?.n ?? ultimo;
  const ativo = Math.max(velha?.ativo_s ?? 0, inteiro(s.ativo_s, 0, 86_400 * 3));
  const ativoMais = ativo - (velha?.ativo_s ?? 0);
  const ativoAntes = (jogador?.ativo_s ?? 0) - (velha?.ativo_s ?? 0);
  const versao = texto(s.versao, 40);
  const plataforma = texto(s.plataforma, 20);
  const naData = (p: Passo) => Math.min(agora, Math.max(agora - 30 * DIA_MS, p.em + desvio));

  // Quem jogou sem internet conta no dia em que jogou, não no dia em que mandou.
  const visto = passos.length > 0 ? naData(passos[passos.length - 1]) : agora;

  // Somas do pacote, para gravar uma linha por recurso em vez de uma por passo.
  const estoque = new Map<string, { entrou: number; saiu: number; em: number }>();
  const economia = new Map<string, { d: number; m: string; r: string; e: number; s: number; v: number }>();
  const marcos: { m: string; em: number; a: number; d: string }[] = [];
  const partidas: unknown[][] = [];
  for (const p of passos) {
    const em = naData(p);
    if (p.tipo === "marco") marcos.push({ m: p.alvo, em, a: p.dados?.t === undefined ? ativoAntes + inteiro(p.dados?.a, 0, ativo) : inteiro(p.dados.t, 0, 86_400 * 3650), d: JSON.stringify(p.dados ?? {}) });
    if (p.tipo === "jogo") {
      const d = p.dados ?? {};
      const [jogou, ...resto] = p.alvo.split(":");
      const n = (v: unknown) => (typeof v === "number" ? v : null);
      partidas.push([p.n, em, jogou, resto.join(":"), n(d.cap) ?? 0, n(d.nivel), n(d.estrelas), n(d.pontos), n(d.s), d.desistiu || d.pulou ? 1 : 0]);
    }
    for (const [r, q] of Object.entries(p.eco ?? {})) {
      const t = estoque.get(r) ?? { entrou: 0, saiu: 0, em };
      const chave = `${dia(em)}\n${p.tipo}\n${r}`;
      const e = economia.get(chave) ?? { d: dia(em), m: p.tipo, r, e: 0, s: 0, v: 0 };
      if (q > 0) { t.entrou += q; e.e += q; } else { t.saiu -= q; e.s -= q; }
      t.em = em;
      e.v += 1;
      estoque.set(r, t);
      economia.set(chave, e);
    }
  }

  const sessaoId = "(SELECT id FROM sessoes WHERE uid = ?1)";
  const gravar: D1PreparedStatement[] = [
    H.prepare(
      `INSERT INTO sessoes (uid, jogo, comecou_em, visto_em, terminou_em, ativo_s, ultimo_n, canal, versao, plataforma, desvio_ms, dados)
       VALUES (?1, ?2, ?3, ?4, ?5, ?6, ?7, ?8, ?9, ?10, ?11, ?12)
       ON CONFLICT (uid) DO UPDATE SET visto_em = ?4, terminou_em = ?5, ativo_s = ?6, ultimo_n = ?7, dados = ?12`,
    ).bind(sessaoUid, jogo, comecou, agora, s.fim === true ? agora : null, ativo, ateN, canal, versao, plataforma, desvio,
      JSON.stringify(objeto(s.dados))),
    H.prepare(
      `INSERT INTO jogadores (jogo, canal, plataforma, criado_em, visto_em, sessoes, passos, ativo_s, versao, resumo)
       VALUES (?1, ?2, ?3, ?4, ?5, 1, ?6, ?7, ?8, ?9)
       ON CONFLICT (jogo) DO UPDATE SET visto_em = max(visto_em, ?5), plataforma = ?3, sessoes = sessoes + ?10, passos = passos + ?6,
         ativo_s = ativo_s + ?7, versao = ?8, resumo = ?9`,
    ).bind(jogo, canal, plataforma, inteiro(dadosJogo.criado_em) || comecou, visto, passos.length, ativoMais, versao,
      JSON.stringify(objeto(carta.resumo)), velha ? 0 : 1),
    H.prepare(
      `INSERT INTO jogadores_dia (dia, jogo, canal, ativo_s, passos) VALUES (?, ?, ?, ?, ?)
       ON CONFLICT (dia, jogo) DO UPDATE SET ativo_s = ativo_s + excluded.ativo_s, passos = passos + excluded.passos`,
    ).bind(dia(visto), jogo, canal, ativoMais, passos.length),
  ];
  if (!velha) gravar.push(...(await abrirSessao(H, jogo, sessaoUid, s.inicio, comecou, agora)));
  if (passos.length > 0) {
    gravar.push(
      // Sem "OR IGNORE": se o mesmo pacote chegar duas vezes ao mesmo tempo, o segundo falha inteiro, somas junto.
      H.prepare(
        `INSERT INTO passos (sessao, n, em, tipo, alvo, onde, moedas, eco, conta, dados)
         SELECT ${sessaoId}, value ->> 0, value ->> 1, value ->> 2, value ->> 3, value ->> 4, value ->> 5,
           value ->> 6, value ->> 7, value ->> 8 FROM json_each(?2)`,
      ).bind(sessaoUid, JSON.stringify(passos.map((p) => [p.n, p.em, p.tipo, p.alvo, p.onde, p.moedas, p.eco, p.conta, p.dados]))),
      H.prepare("INSERT OR IGNORE INTO tipos (tipo, visto_em, versao) SELECT value, ?2, ?3 FROM json_each(?1)")
        .bind(JSON.stringify([...new Set(passos.map((p) => p.tipo))]), agora, versao),
    );
  }
  if (estoque.size > 0) {
    gravar.push(
      H.prepare(
        `INSERT INTO estoque (jogo, recurso, tem, entrou, saiu, primeiro_em, ultimo_em)
         SELECT ?1, value ->> 0, (value ->> 1) - (value ->> 2), value ->> 1, value ->> 2, value ->> 3, value ->> 3 FROM json_each(?2) WHERE true
         ON CONFLICT (jogo, recurso) DO UPDATE SET tem = tem + excluded.tem, entrou = entrou + excluded.entrou,
           saiu = saiu + excluded.saiu, ultimo_em = excluded.ultimo_em`,
      ).bind(jogo, JSON.stringify([...estoque].map(([r, t]) => [r, t.entrou, t.saiu, t.em]))),
      H.prepare(
        `INSERT INTO economia_dia (dia, canal, versao, motivo, recurso, entrou, saiu, vezes)
         SELECT value ->> 0, ?2, ?3, value ->> 1, value ->> 2, value ->> 3, value ->> 4, value ->> 5 FROM json_each(?1) WHERE true
         ON CONFLICT (dia, canal, versao, motivo, recurso) DO UPDATE SET entrou = entrou + excluded.entrou,
           saiu = saiu + excluded.saiu, vezes = vezes + excluded.vezes`,
      ).bind(JSON.stringify([...economia.values()].map((e) => [e.d, e.m, e.r, e.e, e.s, e.v])), canal, versao),
    );
  }
  if (marcos.length > 0)
    gravar.push(
      H.prepare(
        `INSERT OR IGNORE INTO marcos (jogo, marco, em, ativo_s, sessao, canal, dados)
         SELECT ?2, value ->> 0, value ->> 1, value ->> 2, ${sessaoId}, ?4, value ->> 3 FROM json_each(?3)`,
      ).bind(sessaoUid, jogo, JSON.stringify(marcos.map((m) => [m.m, m.em, m.a, m.d])), canal),
    );
  if (partidas.length > 0)
    gravar.push(
      H.prepare(
        `INSERT INTO partidas (jogo, sessao, n, em, minijogo, alvo, capitulo, nivel, estrelas, pontos, segundos, desistiu, canal, versao)
         SELECT ?2, ${sessaoId}, value ->> 0, value ->> 1, value ->> 2, value ->> 3, value ->> 4, value ->> 5, value ->> 6, value ->> 7,
           value ->> 8, value ->> 9, ?4, ?5 FROM json_each(?3)`,
      ).bind(sessaoUid, jogo, JSON.stringify(partidas), canal, versao),
    );
  const linhas = 4 + passos.length + estoque.size + economia.size + marcos.length + partidas.length + 2;
  gravar.push(
    H.prepare("INSERT INTO uso (dia, pedidos, linhas) VALUES (?1, 1, ?2) ON CONFLICT (dia) DO UPDATE SET pedidos = pedidos + 1, linhas = linhas + ?2")
      .bind(hoje, linhas),
  );
  try {
    await H.batch(gravar);
  } catch (e) {
    if (String(e).includes("UNIQUE constraint failed: passos")) throw new Recusa(409, "repetido"); // manda de novo e acerta
    throw e;
  }
  return { ate_n: ateN };
}

/**
 * Sessão nova traz o que a pessoa tinha ao abrir. Se não bate com o livro, anota a diferença e acerta o saldo:
 * é assim que se descobre ganho fora do jogo, passo perdido ou um caminho do código que ninguém registrou.
 */
async function abrirSessao(H: D1Database, jogo: string, sessaoUid: string, inicio: unknown, comecou: number, agora: number): Promise<D1PreparedStatement[]> {
  if (inicio === undefined || inicio === null) return [];
  const veio = mudancasDoInicio(inicio);
  const { results } = await H.prepare("SELECT recurso, tem FROM estoque WHERE jogo = ?").bind(jogo).all<{ recurso: string; tem: number }>();
  const esperado = new Map(results.map((r) => [r.recurso, r.tem]));
  const difere: [string, number, number][] = [];
  for (const r of new Set([...esperado.keys(), ...Object.keys(veio)])) {
    const e = esperado.get(r) ?? 0;
    const v = veio[r] ?? 0;
    if (e !== v) difere.push([r, e, v]);
  }
  if (difere.length === 0) return [];
  const lista = JSON.stringify(difere);
  const acertar = H.prepare(
    `INSERT INTO estoque (jogo, recurso, tem, primeiro_em, ultimo_em)
     SELECT ?1, value ->> 0, value ->> 2, ?3, ?3 FROM json_each(?2) WHERE true
     ON CONFLICT (jogo, recurso) DO UPDATE SET tem = excluded.tem`,
  ).bind(jogo, lista, comecou);
  if (esperado.size === 0) return [acertar]; // primeiro contato: é só o saldo inicial
  return [acertar, H.prepare(
    `INSERT INTO divergencias (jogo, sessao, em, recurso, esperado, veio)
     SELECT ?2, (SELECT id FROM sessoes WHERE uid = ?1), ?4, value ->> 0, value ->> 1, value ->> 2 FROM json_each(?3) LIMIT 50`,
  ).bind(sessaoUid, jogo, lista, agora)];
}

function mudancasDoInicio(v: unknown): Mudancas {
  const sai: Mudancas = {};
  for (const [k, q] of Object.entries(objeto(v)).slice(0, 2_000)) {
    const n = inteiro(q, -1e12, 1e12);
    if (n !== 0) sai[k.slice(0, 80)] = n;
  }
  return sai;
}
