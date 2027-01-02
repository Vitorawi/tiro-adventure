const cod = new TextEncoder();

export const hex = (b: ArrayBuffer | Uint8Array): string =>
  Array.from(b instanceof Uint8Array ? b : new Uint8Array(b), (x) => x.toString(16).padStart(2, "0")).join("");

const deHex = (s: string): Uint8Array<ArrayBuffer> =>
  Uint8Array.from(s.match(/../g) ?? [], (x) => parseInt(x, 16));

export const sorteado = (bytes: number): string => hex(crypto.getRandomValues(new Uint8Array(bytes)));

export const resumoDe = async (s: string): Promise<string> => hex(await crypto.subtle.digest("SHA-256", cod.encode(s)));

export async function selo(tempero: string, s: string): Promise<string> {
  const chave = await crypto.subtle.importKey("raw", cod.encode(tempero), { name: "HMAC", hash: "SHA-256" }, false, ["sign"]);
  return hex(await crypto.subtle.sign("HMAC", chave, cod.encode(s)));
}

/** Compara sem deixar o tempo de resposta contar quanto acertou (os dois lados já são resumos do mesmo tamanho). */
export function iguais(a: string, b: string): boolean {
  const x = cod.encode(a);
  const y = cod.encode(b);
  return x.byteLength === y.byteLength && crypto.subtle.timingSafeEqual(x, y);
}

/** O Workers aceita até 100 mil voltas por chamada. Subir o número aqui refaz cada senha na próxima entrada. */
const VOLTAS = 100_000;

async function esticar(tempero: string, senha: string, sal: Uint8Array<ArrayBuffer>, voltas: number): Promise<string> {
  // A senha passa antes pelo tempero: só com o banco, sem o segredo do Worker, não dá para testar senhas.
  const base = await crypto.subtle.importKey("raw", cod.encode(await selo(tempero, senha)), "PBKDF2", false, ["deriveBits"]);
  return hex(await crypto.subtle.deriveBits({ name: "PBKDF2", hash: "SHA-256", salt: sal, iterations: voltas }, base, 256));
}

export async function guardarSenha(tempero: string, senha: string): Promise<string> {
  const sal = crypto.getRandomValues(new Uint8Array(16));
  return `pbkdf2-sha256$${VOLTAS}$${hex(sal)}$${await esticar(tempero, senha, sal, VOLTAS)}`;
}

export async function conferirSenha(tempero: string, senha: string, guardada: string): Promise<{ certa: boolean; antiga: boolean }> {
  const [metodo, voltas, sal, alvo] = guardada.split("$");
  if (metodo !== "pbkdf2-sha256") return { certa: false, antiga: false };
  const certa = iguais(await esticar(tempero, senha, deHex(sal), Number(voltas)), alvo);
  return { certa, antiga: Number(voltas) < VOLTAS };
}

/** Seis números, sem preferência por nenhum (descarta a sobra da divisão). */
export function seisNumeros(): string {
  const v = new Uint32Array(1);
  do crypto.getRandomValues(v);
  while (v[0] >= 4_294_000_000);
  return String(v[0] % 1_000_000).padStart(6, "0");
}
