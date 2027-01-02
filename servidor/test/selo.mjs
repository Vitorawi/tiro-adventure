import { createHmac } from "node:crypto";
/** O mesmo selo do servidor (src/cripto.ts), para criar convites nos testes. */
export const selo = (tempero, texto) => createHmac("sha256", tempero).update(texto).digest("hex");
