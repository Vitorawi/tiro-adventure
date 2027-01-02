/** Erro com motivo curto que o jogo entende (`erro`) e frase pronta para mostrar (`fala`). */
export class Recusa extends Error {
  constructor(readonly status: number, readonly erro: string, readonly fala = "") {
    super(erro);
  }
}

const CORS = {
  // O acesso vai no cabeçalho Authorization, nunca em cookie: outro site não consegue usar a conta da pessoa.
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "GET, POST, DELETE, OPTIONS",
  "Access-Control-Allow-Headers": "Authorization, Content-Type",
  "Access-Control-Max-Age": "86400",
  "Access-Control-Expose-Headers": "X-Rev, X-Versao-Save, X-Marca",
};

export function json(dados: unknown, status = 200): Response {
  return new Response(JSON.stringify(dados), {
    status,
    headers: { ...CORS, "Content-Type": "application/json; charset=utf-8", "Cache-Control": "no-store" },
  });
}

export function bytes(corpo: BodyInit, cabecalhos: Record<string, string>): Response {
  return new Response(corpo, {
    headers: { ...CORS, "Content-Type": "application/octet-stream", "Cache-Control": "no-store", ...cabecalhos },
  });
}

export const preflight = () => new Response(null, { status: 204, headers: CORS });

/** Lê um corpo ou fluxo até `max` bytes; passou disso, recusa sem guardar o resto na memória. */
export async function lerAte(fluxo: ReadableStream<Uint8Array> | null, max: number): Promise<Uint8Array> {
  if (!fluxo) return new Uint8Array();
  const pedacos: Uint8Array[] = [];
  let total = 0;
  const leitor = fluxo.getReader();
  for (;;) {
    const { done, value } = await leitor.read();
    if (done) break;
    total += value.byteLength;
    if (total > max) {
      await leitor.cancel();
      throw new Recusa(413, "grande_demais");
    }
    pedacos.push(value);
  }
  const tudo = new Uint8Array(total);
  let em = 0;
  for (const p of pedacos) {
    tudo.set(p, em);
    em += p.byteLength;
  }
  return tudo;
}

export type Objeto = Record<string, unknown>;

export function objeto(v: unknown): Objeto {
  return v !== null && typeof v === "object" && !Array.isArray(v) ? (v as Objeto) : {};
}

export async function lerJson(pedido: Request): Promise<Objeto> {
  const corpo = await lerAte(pedido.body, 16_384);
  try {
    return objeto(JSON.parse(new TextDecoder().decode(corpo)));
  } catch {
    throw new Recusa(400, "json_invalido");
  }
}

export function texto(v: unknown, max: number): string {
  return typeof v === "string" ? v.slice(0, max) : "";
}

export function inteiro(v: unknown, min = -9e15, max = 9e15): number {
  const n = typeof v === "number" && Number.isFinite(v) ? Math.trunc(v) : 0;
  return Math.min(max, Math.max(min, n));
}

const UID = /^[0-9a-f]{32}$/;
export function uid(v: unknown, nome: string): string {
  if (typeof v !== "string" || !UID.test(v)) throw new Recusa(400, `${nome}_invalido`);
  return v;
}

/** AAAAMMDD no horário de São Paulo (UTC−3 fixo), para os resumos por dia. */
export function dia(ms: number): number {
  const d = new Date(ms - 3 * 3_600_000);
  return d.getUTCFullYear() * 10_000 + (d.getUTCMonth() + 1) * 100 + d.getUTCDate();
}
