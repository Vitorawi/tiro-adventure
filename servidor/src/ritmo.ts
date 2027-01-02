import { inteiro } from "./http";

/** O ritmo do jogo: quanto dura cada capítulo e o que se faz nele, o tempo de cada missão e como vai cada minijogo. */
export interface Capitulo {
  capitulo: number;
  jogos: number;
  jogado: number; // segundos jogando naquele capítulo (o jogo do meio)
  passou: number; // segundos de relógio, com as pausas (o jogo do meio)
  moedas: number; // em caixa ao terminar
  missoes: number;
  partidas: number;
  estrelas: number;
  feito: Record<string, number>; // média por jogo
}

interface Marco { jogo: string; marco: string; em: number; dados: string }

const meio = (v: number[]) => {
  const o = [...v].sort((a, b) => a - b);
  return o.length ? (o[(o.length - 1) >> 1] + o[o.length >> 1]) / 2 : 0;
};
const media = (v: number[]) => (v.length ? v.reduce((a, b) => a + b, 0) / v.length : 0);

/** Cada fim de capítulo traz o total de tudo até ali; a diferença para o anterior é o que se fez nele. */
export function capitulos(marcos: Marco[], comecos: Map<string, number>, partidas: Map<string, { q: number; e: number }>): Capitulo[] {
  const jogos = new Map<string, Map<number, { em: number; d: Record<string, any> }>>();
  const missoes = new Map<string, number>();
  for (const m of marcos) {
    const d = JSON.parse(m.dados);
    if (m.marco.startsWith("missao:")) {
      const c = `${m.jogo}:${d.cap ?? 0}`;
      missoes.set(c, (missoes.get(c) ?? 0) + 1);
      continue;
    }
    if (!jogos.has(m.jogo)) jogos.set(m.jogo, new Map());
    jogos.get(m.jogo)!.set(inteiro(Number(m.marco.slice(9))), { em: m.em, d });
  }
  const soma = new Map<number, { jogado: number[]; passou: number[]; moedas: number[]; missoes: number[]; partidas: number[]; estrelas: number[]; feito: Map<string, number> }>();
  for (const [jogo, caps] of jogos)
    for (const [n, c] of caps) {
      const antes = caps.get(n - 1);
      if (n > 1 && !antes) continue; // começou a gravar no meio: sem o anterior não dá para saber o que foi deste
      if (!soma.has(n)) soma.set(n, { jogado: [], passou: [], moedas: [], missoes: [], partidas: [], estrelas: [], feito: new Map() });
      const s = soma.get(n)!;
      s.jogado.push((c.d.t ?? 0) - (antes?.d.t ?? 0));
      s.passou.push(Math.max(0, c.em - (antes?.em ?? comecos.get(jogo) ?? c.em)) / 1000);
      s.moedas.push(c.d.moedas ?? 0);
      s.missoes.push(missoes.get(`${jogo}:${n}`) ?? 0);
      const p = partidas.get(`${jogo}:${n}`);
      s.partidas.push(p?.q ?? 0);
      s.estrelas.push(p?.e ?? 0);
      for (const [k, v] of Object.entries((c.d.feito ?? {}) as Record<string, number>)) {
        const q = v - (antes?.d.feito?.[k] ?? 0);
        if (q > 0) s.feito.set(k, (s.feito.get(k) ?? 0) + q);
      }
    }
  return [...soma].sort(([a], [b]) => a - b).map(([capitulo, s]) => ({
    capitulo, jogos: s.jogado.length, jogado: meio(s.jogado), passou: meio(s.passou), moedas: media(s.moedas),
    missoes: media(s.missoes), partidas: media(s.partidas), estrelas: media(s.estrelas),
    feito: Object.fromEntries([...s.feito].map(([k, q]) => [k, q / s.jogado.length])),
  }));
}

/** `jogo` vazio = os 300 jogos vistos por último no período. */
export async function ritmo(H: D1Database, jogo: string, visto: number) {
  const quais = `WITH quais AS (SELECT jogo, criado_em FROM jogadores WHERE CASE WHEN ?1 = '' THEN visto_em >= ?2 ELSE jogo = ?1 END ORDER BY visto_em DESC LIMIT 300) `;
  const [comecos, marcos, missoes, minijogos, partidas, tentativas] = await H.batch([
    H.prepare(quais + "SELECT jogo, criado_em FROM quais").bind(jogo, visto),
    H.prepare(quais + `SELECT jogo, marco, em, CASE WHEN marco LIKE 'missao:%' THEN json_object('cap', dados ->> 'cap') ELSE dados END AS dados
      FROM marcos WHERE jogo IN (SELECT jogo FROM quais) AND (marco LIKE 'capitulo:%' OR marco LIKE 'missao:%') ORDER BY em`).bind(jogo, visto),
    H.prepare(quais + `SELECT substr(marco, 8) AS missao, max(total) AS jogos, max(cap) AS cap, max(quem) AS quem, max(tipo) AS tipo, min(primeiro) AS em,
        avg(CASE WHEN ij IN ((total + 1) / 2, (total + 2) / 2) THEN jogando END) AS jogando,
        avg(CASE WHEN ia IN ((total + 1) / 2, (total + 2) / 2) THEN aberta END) AS aberta
      FROM (SELECT marco, dados ->> 'cap' AS cap, dados ->> 'quem' AS quem, dados ->> 'tipo' AS tipo, em AS primeiro,
          coalesce(dados ->> 'jogo', 0) AS jogando, coalesce(dados ->> 'aberta', 0) AS aberta,
          row_number() OVER (PARTITION BY marco ORDER BY coalesce(dados ->> 'jogo', 0)) AS ij,
          row_number() OVER (PARTITION BY marco ORDER BY coalesce(dados ->> 'aberta', 0)) AS ia,
          count(*) OVER (PARTITION BY marco) AS total
        FROM marcos WHERE jogo IN (SELECT jogo FROM quais) AND marco LIKE 'missao:%')
      GROUP BY marco ORDER BY cap, em`).bind(jogo, visto),
    H.prepare(quais + `SELECT minijogo, nivel, count(*) AS partidas, count(DISTINCT jogo) AS jogos, avg(CASE WHEN desistiu = 0 THEN estrelas END) AS estrelas,
        avg(desistiu) AS desistiu, avg(CASE WHEN desistiu = 0 THEN segundos END) AS segundos, avg(CASE WHEN desistiu = 0 THEN pontos END) AS pontos
      FROM partidas WHERE jogo IN (SELECT jogo FROM quais) GROUP BY minijogo, nivel ORDER BY minijogo, nivel`).bind(jogo, visto),
    H.prepare(quais + "SELECT jogo, capitulo, count(*) AS q, coalesce(sum(estrelas), 0) AS e FROM partidas WHERE jogo IN (SELECT jogo FROM quais) GROUP BY jogo, capitulo").bind(jogo, visto),
    // Em que tentativa cada jogo fez 3 estrelas pela primeira vez em cada nível.
    H.prepare(quais + `SELECT minijogo, nivel, avg(i) AS tentativas, count(*) AS jogos FROM (
        SELECT minijogo, nivel, jogo, min(i) AS i FROM (SELECT minijogo, nivel, jogo, estrelas, desistiu,
          row_number() OVER (PARTITION BY jogo, minijogo, nivel ORDER BY em, n) AS i FROM partidas WHERE jogo IN (SELECT jogo FROM quais))
        WHERE estrelas >= 3 AND desistiu = 0 GROUP BY minijogo, nivel, jogo) GROUP BY minijogo, nivel`).bind(jogo, visto),
  ]);
  type L = Record<string, any>;
  const tres = new Map((tentativas.results as L[]).map((l) => [`${l.minijogo}:${l.nivel}`, l]));
  return {
    jogos: comecos.results.length,
    capitulos: capitulos(marcos.results as unknown as Marco[], new Map((comecos.results as L[]).map((l) => [l.jogo, l.criado_em])),
      new Map((partidas.results as L[]).map((l) => [`${l.jogo}:${l.capitulo}`, { q: l.q, e: l.e }]))),
    missoes: missoes.results,
    minijogos: (minijogos.results as L[]).map((l) => ({ ...l, tres: tres.get(`${l.minijogo}:${l.nivel}`)?.tentativas ?? null, fizeram_tres: tres.get(`${l.minijogo}:${l.nivel}`)?.jogos ?? 0 })),
  };
}
