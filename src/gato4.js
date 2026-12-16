import * as gato3 from './engine.js';

export const ENGINE_VERSION = 'gato4-hybrid-1';

// One serial UCI conversation per worker. The node arena supplies a pipe
// with the same interface as the browser worker.
export function uci(port) {
  const send = (line) => port.postMessage(line);
  function until(command, prefix) {
    return new Promise((resolve, reject) => {
      const lines = [];
      port.onerror = reject;
      port.onmessage = ({ data }) => {
        lines.push(data);
        if (data.startsWith(prefix)) resolve(lines);
      };
      send(command);
    });
  }
  return {
    async init(options) {
      const identity = await until('uci', 'uciok');
      for (const [name, value] of Object.entries(options)) send('setoption name ' + name + ' value ' + value);
      send('ucinewgame');
      await until('isready', 'readyok');
      return identity.find((line) => line.startsWith('id name'));
    },
    async search(game, ms, nodes) {
      const history = game.history({ verbose: true });
      send(
        'position fen ' +
          (history[0]?.before || game.fen()) +
          (history.length ? ' moves ' + history.map((m) => m.lan).join(' ') : ''),
      );
      const lines = await until('go movetime ' + ms + ' nodes ' + nodes, 'bestmove ');
      const variations = new Map();
      let work = 0;
      for (const line of lines) {
        const match = line.match(/depth (\d+).* multipv (\d+) score (cp|mate) (-?\d+) .*nodes (\d+) .* pv (.+)/);
        if (!match) continue;
        const [, depth, rank, type, score, count, moves] = match;
        work = +count;
        variations.set(+rank, {
          depth: +depth,
          cp: type === 'cp' ? +score : Math.sign(+score) * 30000,
          pv: moves.trim().split(' '),
        });
      }
      return { best: lines.at(-1).split(' ')[1], variations, work };
    },
  };
}

let browser;
export async function verifier() {
  if (!browser) {
    const engine = uci(new Worker(import.meta.env.BASE_URL + 'stockfish-19-lite-single.js'));
    browser = engine.init({ MultiPV: 2 }).then(() => engine);
  }
  return browser;
}

export async function chooseMove(game, model, options = {}) {
  const start = performance.now();
  const budget = options.budgetMs || 150;
  const cap = options.maxNodes || 1000000;
  const verify = ['search', 'selective'].includes(options.mode) && cap >= 4096 && budget >= 20;
  const limits = verify ? { budgetMs: Math.floor(budget / 10), maxNodes: Math.floor(cap / 10) } : {};
  // Gato 3 evaluates the gate inside the proposal stage. Validate against
  // the full hybrid settings first, then adapt to that stage's limits.
  let gate = options.gate;
  if (options.mode === 'selective') {
    gate =
      gate?.referenceEngineVersion === ENGINE_VERSION &&
      gate.referenceSettings?.budgetMs === budget &&
      gate.referenceSettings?.maxNodes === cap
        ? {
            ...gate,
            referenceEngineVersion: gato3.ENGINE_VERSION,
            referenceSettings: { ...gate.referenceSettings, ...limits },
          }
        : null;
  }
  const proposal = await gato3.chooseMove(game, model, { ...options, ...limits, gate });
  const result = {
    ...proposal,
    engineVersion: ENGINE_VERSION,
    ...(verify ? { budgetMs: budget, maxNodes: cap } : {}),
  };
  if (!verify || !proposal.searched || proposal.move == null || proposal.san?.endsWith('#')) return result;
  const engine = options.verifier || (await verifier());
  const { best, variations, work } = await engine.search(
    game,
    Math.max(1, Math.floor(budget - (performance.now() - start))),
    // UCI polls its stop condition periodically. Leave a polling allowance
    // on the smaller node presets where the node limit usually binds.
    cap - proposal.nodes - (cap < 1000000 ? 1024 : 0),
  );
  options.signal?.throwIfAborted();
  const move = selectMove(proposal.move, best, variations);
  const line = [...variations.values()].find((v) => v.pv[0] === move);
  const san = game.moves({ verbose: true }).find((m) => m.lan === move)?.san;
  if (!san) throw new Error('Invalid verifier move ' + move);
  const nodes = work + proposal.nodes;
  return {
    ...result,
    searchKind: 'gato4-multipv',
    proposal: proposal.move,
    verifierNodes: work,
    move,
    san,
    nodes,
    simulations: nodes,
    tacticalNodes: nodes,
    depth: line?.depth || 0,
    completedIterations: line?.depth || 0,
    pv: line?.pv || [move],
    valueSource: 'stockfish-19-lite',
    scoreCp: line?.cp ?? null,
    value: Math.tanh((line?.cp || 0) / 600),
    proven: false,
    mateInPlies: null,
    stopReason: 'Hybrid verification',
    elapsedMs: performance.now() - start,
  };
}

export function selectMove(proposed, best, variations) {
  const top = variations.get(1),
    second = variations.get(2);
  // Trust the local preference only when both lines finished the same
  // iteration and the second move gives up at most 12 centipawns.
  const keep =
    top &&
    second &&
    top.pv[0] === best &&
    second.pv[0] === proposed &&
    top.depth === second.depth &&
    Math.abs(top.cp) < 30000 &&
    Math.abs(top.cp - second.cp) <= 12;
  return keep ? proposed : best;
}
