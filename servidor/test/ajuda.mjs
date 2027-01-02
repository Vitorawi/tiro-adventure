import { createHash, randomBytes } from "node:crypto";
import { readFileSync, readdirSync } from "node:fs";
import { gzipSync } from "node:zlib";
import { Miniflare } from "miniflare";

const raiz = new URL("..", import.meta.url);
export const novo = () => randomBytes(16).toString("hex");

/** O mesmo motor do Cloudflare (workerd) com os dois bancos de verdade, criados pelas migrações. */
export async function servidor(vars = {}) {
  const cartas = [];
  const mf = new Miniflare({
    workers: [
      {
        name: "tiro", modules: true, script: readFileSync(new URL("montado/index.js", raiz), "utf8"),
        compatibilityDate: "2026-08-06",
        bindings: { CANAL: "dev", TETO_LINHAS_DIA: "30000", GUARDAR_DIAS: "90", TEMPERO: "tempero-de-teste", EMAIL_DE: "tiro@exemplo.test", ...vars },
        d1Databases: { CONTAS: "contas", HISTORICO: "historico" },
        serviceBindings: { EMAIL: { name: "correio", entrypoint: "Correio" } },
      },
      {
        name: "correio", modules: true, compatibilityDate: "2026-08-06",
        script: `import { WorkerEntrypoint } from "cloudflare:workers";
          export class Correio extends WorkerEntrypoint { async send(c) { await this.env.CAIXA.fetch("http://x/", { method: "POST", body: JSON.stringify(c) }); return { messageId: "1" }; } }
          export default { fetch() { return new Response("") } }`,
        serviceBindings: { CAIXA: async (r) => { cartas.push(await r.json()); return new Response(""); } },
      },
    ],
  });
  const bancos = { contas: await mf.getD1Database("CONTAS", "tiro"), historico: await mf.getD1Database("HISTORICO", "tiro") };
  for (const nome of ["contas", "historico"]) await migrar(bancos[nome], nome);
  const url = String(await mf.ready).replace(/\/$/, "");
  const chamar = async (metodo, rota, corpo, acesso) => {
    const r = await fetch(url + rota, {
      method: metodo,
      headers: { ...(acesso ? { Authorization: `Bearer ${acesso}` } : {}) },
      body: corpo === undefined ? undefined : corpo instanceof Uint8Array ? corpo : JSON.stringify(corpo),
    });
    return { status: r.status, cab: r.headers, ...(r.headers.get("Content-Type")?.includes("json") ? await r.json() : { bytes: Buffer.from(await r.arrayBuffer()) }) };
  };
  const aparelho = (u = novo()) => ({ uid: u, plataforma: "ios", modelo: "iPhone", sistema: "26.5", idioma: "pt_BR" });
  return { mf, url, cartas, ...bancos, chamar, aparelho, fechar: () => mf.dispose() };
}

export async function migrar(banco, nome) {
  const pasta = new URL(`migrations/${nome}/`, raiz);
  for (const arq of readdirSync(pasta).sort()) {
    const sql = readFileSync(new URL(arq, pasta), "utf8").replace(/--.*$/gm, "");
    await banco.batch(sql.split(";").map((x) => x.trim()).filter(Boolean).map((x) => banco.prepare(x)));
  }
}

export function pacote(carta, save = null) {
  const gz = gzipSync(JSON.stringify({ esq: 1, agora: Date.now(), ...carta }));
  const tam = Buffer.alloc(4);
  tam.writeUInt32LE(gz.length);
  return new Uint8Array(Buffer.concat([tam, gz, ...(save ? [gzipSync(save)] : [])]));
}

export const marca = (t) => createHash("sha256").update(t).digest("hex");
