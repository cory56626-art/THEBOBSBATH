import { chooseMove as previous, ENGINE_VERSION as oldVersion, throwIfAborted } from './engine.js';
import { makeCore, prepare } from './gato4-core.js';

export const ENGINE_VERSION = 'gato4-bitboard-1';
let core;
export function newGame() {
  core = null;
}
export async function chooseMove(game, model, options = {}) {
  const start = performance.now();
  const { mode = 'direct', signal } = options;
  throwIfAborted(signal);
  const budgetMs = Math.max(1, Math.min(30000, Number(options.budgetMs) || 150));
  const maxNodes = Math.max(1, Math.min(1000000, Number(options.maxNodes) || 1000000));
  let gate = { reason: 'Always search', risk: null, triggered: true };
  let policy;
  if (mode !== 'search' || game.isGameOver()) {
    const trained = options.gate;
    const adapter =
      trained?.referenceEngineVersion === ENGINE_VERSION &&
      trained.referenceSettings?.budgetMs === budgetMs &&
      trained.referenceSettings?.maxNodes === maxNodes
        ? { ...trained, referenceEngineVersion: oldVersion, referenceSettings: { budgetMs, maxNodes: 1 } }
        : null;
    policy = await previous(game, model, { ...options, budgetMs, maxNodes: 1, gate: adapter });
    if (!policy.searched || policy.proven) return { ...policy, engineVersion: ENGINE_VERSION };
    gate = policy.gate;
  }
  const legal = game.moves({ verbose: true });
  const mate = legal.find((m) => m.san.endsWith('#'));
  let result;
  if (mate) result = { depth: 1, nodes: 1, qNodes: 0, scoreCp: 29999, pv: [mate.lan], move: mate.lan };
  else {
    core ??= makeCore(await prepare());
    throwIfAborted(signal);
    result = core.search(game, start + budgetMs - 1, maxNodes);
  }
  const chosen = result.move ? legal.find((m) => m.lan === result.move) : legal[0];
  if (!chosen) throw Error('Gato 4 generated an illegal move: ' + result.move);
  const { depth, scoreCp, nodes, qNodes } = result;
  return {
    mode,
    engineVersion: ENGINE_VERSION,
    move: chosen.lan,
    san: chosen.san,
    scoreCp,
    value: Math.tanh(scoreCp / 600),
    confidence: policy?.confidence ?? 0,
    entropy: policy?.entropy ?? 0,
    rootStats: policy?.rootStats ?? [],
    gate,
    searchKind: 'gato4-bitboard-pvs',
    nodeUnit: 'tactical-position',
    inferenceCalls: policy ? 1 : 0,
    budgetMs,
    maxNodes,
    nodes,
    qNodes,
    tacticalNodes: nodes,
    simulations: nodes,
    completedIterations: depth,
    depth,
    valueSource: 'tactical-search',
    searched: true,
    elapsedMs: performance.now() - start,
    pv: depth ? result.pv : [chosen.lan],
    stopReason: mate
      ? 'proven-mate'
      : nodes >= maxNodes
        ? 'node-limit'
        : Math.abs(scoreCp) > 29000
          ? 'mate-line'
          : 'time-limit',
    proven: !!mate,
    mateInPlies: mate ? 1 : null,
    tacticalProbes: 0,
  };
}
