/** O que o Worker recebe do Cloudflare (wrangler.jsonc). Os segredos só existem lá, nunca no repositório. */
export interface Ambiente {
  CONTAS: D1Database;
  HISTORICO: D1Database;
  /** Mandar e-mail. Ausente = recuperação de senha desligada (o resto funciona). */
  EMAIL?: SendEmail;
  EMAIL_DE?: string;
  /** Segredo misturado às senhas e aos códigos antes de guardar. */
  TEMPERO: string;
  CANAL: string;
  /** Máximo de linhas de histórico por dia. Protege a conta do Cloudflare, que é dividida com outros sites. */
  TETO_LINHAS_DIA: string;
  /** Dias que o histórico passo a passo fica guardado (os resumos ficam para sempre). */
  GUARDAR_DIAS: string;
}
