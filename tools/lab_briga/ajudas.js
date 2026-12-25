'use strict';
// As ajudas da pescaria. A pessoa leva UMA por vez e cada uma facilita UMA parte, dita numa frase curta.
// lake = números da lagoa (lago.js) · duel = números da briga (motor.js) · fixes = o erro que ela resolve (para sugerir depois de perder).
{
const HELPS = {
  float: { name: 'Boinha', text: 'Pode errar mais o caminho', art: 'ajuda_float', where: 'lagoa', fixes: ['far'], lake: { tolerance: 1.5, assist: 0.25, lost: 1.5 } },
  sinker: { name: 'Chumbada', text: 'O peixe dança mais devagar', art: 'ajuda_sinker', where: 'lagoa', fixes: ['far'], lake: { pace: 0.7 } },
  tiny_hook: { name: 'Anzol', text: 'Mais tempo no azul', art: 'ajuda_tiny_hook', where: 'azul', fixes: ['spit', 'time'], lake: { bite: 1.7, perfect: 1.5 }, duel: { blue: 0.9 } },
  glow: { name: 'Vaga-lume', text: 'O vermelho avisa antes', art: 'ajuda_glow', where: 'vermelho', fixes: ['scare', 'red'], lake: { warn: 1.6 }, duel: { warn: 1.45 } },
  swivel: { name: 'Girador', text: 'Argola maior na briga', art: 'ajuda_swivel', where: 'briga', fixes: ['off', 'edge', 'idle'], duel: { radius: 1.25 } },
  steel_line: { name: 'Linha de aço', text: 'Aguenta mais erros', art: 'ajuda_steel_line', where: 'briga', fixes: ['free'], duel: { knots: 1, heat: 0.72 } },
};
if (typeof module !== 'undefined' && module.exports) module.exports = HELPS; else self.Ajudas = HELPS;
}
