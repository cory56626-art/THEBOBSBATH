// Gato 4. Square 0 is a1. Each position owns its bitboards, mailbox,
// incremental piece-square score and repetition key. No runtime library.
typedef unsigned long long U;
typedef unsigned char Byte;
typedef unsigned int Word;
typedef short Short;
#define BIT(x) (1ULL << (x))
#define POP(x) __builtin_popcountll(x)
#define FIRST(x) __builtin_ctzll(x)
#define EACH(s, x) for (U s = (x); s; s &= s - 1)
#define FROM(m) ((m) & 63)
#define TO(m) (((m) >> 6) & 63)
#define PROMO(m) ((m) >> 12)
#define MOVE(a, b) ((a) | ((b) << 6))
#define NPLY 100
#define MATE 30000
#define MAXH 16384
#define AFILE 0x0101010101010101ULL
#define HFILE (AFILE << 7)
enum { P = 1, N, B, R, Q, K };
static inline int max(int a, int b) {
  return a > b ? a : b;
}
static inline int min(int a, int b) {
  return a < b ? a : b;
}
static inline int absval(int x) {
  return x < 0 ? -x : x;
}
static inline int distance(int a, int b) {
  return max(absval((a & 7) - (b & 7)), absval((a >> 3) - (b >> 3)));
}
static const int value[] = {0, 100, 325, 340, 510, 960, 20000};
static const int phase[] = {0, 0, 1, 1, 2, 4, 0};
typedef struct {
  U side[2], piece[7], key, pawns;
  Byte board[64];
  int score, phase, castle, ep, clock, turn;
} Position;
static Position root;
static U rays[8][65], horse[64], king[64], pawn[2][64], front[2][64], file[64], adjacent[64];
static U z[16][64], sideKey, rights[16], epKey[65], seed = 137182731;
static int weights[488], pst[16][64], castleMask[64], reductions[64][64];
static U history[1024 + NPLY];
static int base;
static U randomKey(void) {
  seed ^= seed << 13;
  seed ^= seed >> 7;
  seed ^= seed << 17;
  return seed;
}
static inline U pawnhits(U pawns, int c) {
  return c ? ((pawns & ~AFILE) >> 9) | ((pawns & ~HFILE) >> 7)
           : ((pawns & ~AFILE) << 7) | ((pawns & ~HFILE) << 9);
}
static inline U ray(int dir, int sq, U occ) {
  U path = rays[dir][sq], blockers = path & occ;
  if (!blockers)
    return path;
  int end = dir < 4 ? FIRST(blockers) : 63 - __builtin_clzll(blockers);
  return path ^ rays[dir][end];
}
static inline U straight(int sq, U occ) {
  return ray(0, sq, occ) | ray(1, sq, occ) | ray(4, sq, occ) | ray(5, sq, occ);
}
static inline U diagonal(int sq, U occ) {
  return ray(2, sq, occ) | ray(3, sq, occ) | ray(6, sq, occ) | ray(7, sq, occ);
}
static inline U attacks(int type, int sq, U occ) {
  if (type == N)
    return horse[sq];
  if (type == K)
    return king[sq];
  if (type == B)
    return diagonal(sq, occ);
  if (type == R)
    return straight(sq, occ);
  return diagonal(sq, occ) | straight(sq, occ);
}
static inline int attacked(Position *p, int s, int by) {
  U own = p->side[by], occ = p->side[0] | p->side[1];
  if (own & ((horse[s] & p->piece[N]) | (pawn[by ^ 1][s] & p->piece[P]) | (king[s] & p->piece[K])))
    return 1;
  U bishops = own & (p->piece[B] | p->piece[Q]), rooks = own & (p->piece[R] | p->piece[Q]);
  return (bishops && (diagonal(s, occ) & bishops)) || (rooks && (straight(s, occ) & rooks));
}
static inline int kingSq(Position *p, int c) {
  return FIRST(p->side[c] & p->piece[K]);
}
static inline int check(Position *p, int c) {
  return attacked(p, kingSq(p, c), c ^ 1);
}
static inline void toggle(Position *p, int pc, int sq, int sign) {
  int type = pc & 7;
  p->side[pc >> 3] ^= BIT(sq);
  p->piece[type] ^= BIT(sq);
  p->board[sq] = sign > 0 ? pc : 0;
  p->key ^= z[pc][sq];
  if (type == P)
    p->pawns ^= z[pc][sq];
  p->score += sign * pst[pc][sq];
  p->phase += sign * phase[type];
}
static inline void shift(Position *p, int a, int b) {
  int pc = p->board[a];
  toggle(p, pc, a, -1);
  toggle(p, pc, b, 1);
}
static inline void make(Position *parent, Position *p, int m) {
  *p = *parent;
  int a = FROM(m), b = TO(m), pc = p->board[a], type = pc & 7, c = p->turn, cap = p->board[b];
  p->clock = cap || type == P ? 0 : p->clock + 1;
  p->key ^= rights[p->castle] ^ epKey[p->ep] ^ sideKey;
  p->castle &= castleMask[a] & castleMask[b];
  if (cap)
    toggle(p, cap, b, -1);
  if (type == P && b == p->ep)
    toggle(p, P + 8 * (c ^ 1), b ^ 8, -1);
  p->ep = type == P && absval(a - b) == 16 ? (a + b) / 2 : 64;
  if (type == K && absval(a - b) == 2)
    shift(p, (a & 56) + (b > a ? 7 : 0), (a + b) / 2);
  toggle(p, pc, a, -1);
  toggle(p, PROMO(m) ? PROMO(m) + 8 * c : pc, b, 1);
  p->turn ^= 1;
  p->key ^= rights[p->castle] ^ epKey[p->ep];
}
int *parameters(void) {
  return weights;
}
int *lmr(void) {
  return reductions[0];
}
void init(void) {
  int delta[] = {1, 8, 7, 9, -1, -8, -7, -9};
  for (int s = 0; s < 64; s++) {
    int f = s & 7;
    file[s] = AFILE << f;
    adjacent[s] = (f ? file[s] >> 1 : 0) | (f < 7 ? file[s] << 1 : 0);
    for (int d = 0; d < 8; d++) {
      for (int a = s + delta[d]; a >= 0 && a < 64 && distance(a, a - delta[d]) == 1; a += delta[d])
        rays[d][s] |= BIT(a);
    }
    for (int b = 0; b < 64; b++) {
      if (distance(s, b) == 1)
        king[s] |= BIT(b);
      if (absval((s & 7) - (b & 7)) * absval((s >> 3) - (b >> 3)) == 2)
        horse[s] |= BIT(b);
      if (b / 8 != s / 8 && (BIT(b) & (file[s] | adjacent[s])))
        front[b < s][s] |= BIT(b);
    }
    for (int c = 0; c < 2; c++) {
      pawn[c][s] = pawnhits(BIT(s), c);
      for (int t = 1; t <= 6; t++) {
        int pc = t + c * 8;
        z[pc][s] = randomKey();
        pst[pc][s] = (1 - 2 * c) * weights[(t - 1) * 64 + (s ^ (c * 56))];
      }
    }
    castleMask[s] = 15;
  }
  castleMask[4] = 12;
  castleMask[0] = 13;
  castleMask[7] = 14;
  castleMask[60] = 3;
  castleMask[56] = 7;
  castleMask[63] = 11;
  for (int i = 0; i < 16; i++)
    rights[i] = randomKey();
  for (int i = 0; i < 64; i++)
    epKey[i] = randomKey();
  sideKey = randomKey();
}
void start(int turn, int castle, int ep, int clock) {
  root = (Position){0};
  root.turn = turn;
  root.castle = castle;
  root.ep = ep;
  root.clock = clock;
  root.key = rights[castle] ^ epKey[ep] ^ (turn ? sideKey : 0);
  base = 0;
}
void put(int pc, int sq) {
  toggle(&root, pc, sq, 1);
}
void play(int move) {
  Position child;
  make(&root, &child, move);
  if (!child.clock)
    base = 0;
  else if (base < 1024)
    history[base++] = root.key;
  root = child;
}

typedef struct {
  int m, rank;
} Choice;
static inline int add(Choice *moves, int n, int a, int b) {
  int m = MOVE(a, b);
  if (b < 8 || b >= 56) {
    for (int i = Q; i >= N; i--)
      moves[n++].m = m | (i << 12);
  } else
    moves[n++].m = m;
  return n;
}
static int generate(Position *p, Choice *moves, int noisy) {
  int c = p->turn, n = 0, step = c ? -8 : 8;
  U us = p->side[c], them = p->side[1 - c], all = us | them, targets = noisy ? them : ~us;
  EACH(bits, us & p->piece[P]) {
    int a = FIRST(bits), b = a + step;
    if (!p->board[b]) {
      if (!noisy || b < 8 || b >= 56)
        n = add(moves, n, a, b);
      if (!noisy && a / 8 == (c ? 6 : 1) && !p->board[b + step])
        moves[n++].m = MOVE(a, b + step);
    }
    EACH(caps, pawn[c][a] & (them | (p->ep == 64 ? 0 : BIT(p->ep)))) n = add(moves, n, a, FIRST(caps));
  }
  EACH(bits, us & ~p->piece[P]) {
    int a = FIRST(bits);
    EACH(dest, attacks(p->board[a] & 7, a, all) & targets) moves[n++].m = MOVE(a, FIRST(dest));
  }
  if (!noisy && p->castle) {
    int k = 4 + 56 * c, r = p->castle >> (2 * c);
    if ((r & 1) && !(all & (6ULL << (k))) && p->board[k + 3] == R + 8 * c && p->board[k] == K + 8 * c &&
        !attacked(p, k, 1 - c) && !attacked(p, k + 1, 1 - c))
      moves[n++].m = MOVE(k, k + 2);
    if ((r & 2) && !(all & (14ULL << (k - 4))) && p->board[k - 4] == R + 8 * c &&
        p->board[k] == K + 8 * c && !attacked(p, k, 1 - c) && !attacked(p, k - 1, 1 - c))
      moves[n++].m = MOVE(k, k - 2);
  }
  return n;
}
static int count(Position *p, int depth) {
  if (!depth)
    return 1;
  Choice list[256];
  Position next;
  int n = generate(p, list, 0), total = 0;
  for (int i = 0; i < n; i++) {
    make(p, &next, list[i].m);
    if (!check(&next, p->turn))
      total += count(&next, depth - 1);
  }
  return total;
}
int perft(int depth) {
  return count(&root, depth);
}

// Packed tapered scores: signed middle game in low half, end game high.
// The feature order is shared with src/gato-eval-params.js.
static inline int pair(int mg, int eg) {
  return mg + 65536 * eg;
}
static inline int evaluate(Position *p) {
  int score = p->score;
  U defended[2], twice[2];
  U occ = p->side[0] | p->side[1];
  int kings[] = {kingSq(p, 0), kingSq(p, 1)};
  U hits[] = {pawnhits(p->piece[P] & p->side[0], 0), pawnhits(p->piece[P] & p->side[1], 1)};
  for (int c = 0; c < 2; c++) {
    U us = p->side[c], them = p->side[1 - c], our = us & p->piece[P], their = them & p->piece[P];
    int k = kings[c], enemy = kings[1 - c], sign = 1 - 2 * c, step = c ? -8 : 8;
    U zone = king[enemy] | BIT(enemy);
    int s = POP(hits[c] & them & ~(p->piece[P] | p->piece[K])) * weights[484];
    if (POP(us & p->piece[B]) >= 2)
      s += weights[471];
    int units = 0, attackers = 0;
    U control = hits[c] | king[k], multiple = 0;
    EACH(bb, us & ~(p->piece[P] | p->piece[K])) {
      int a = FIRST(bb), type = p->board[a] & 7;
      U reach = attacks(type, a, occ);
      static const int mob[] = {0, 0, 384, 393, 407, 422}, power[] = {0, 0, 2, 2, 3, 5};
      multiple |= control & reach;
      control |= reach;
      int cnt = POP(reach & ~us & ~(type == N ? hits[1 - c] : 0));
      s += weights[mob[type] + cnt];
      if (type <= B)
        s += weights[485] * POP(reach & them & (p->piece[R] | p->piece[Q]));
      if (type == R) {
        if (reach & them & p->piece[Q])
          s += weights[486];
        if (!(file[a] & our))
          s += weights[465 + !!(file[a] & their)];
      }
      if (reach & zone) {
        units += POP(reach & zone) * power[type];
        attackers++;
      }
      if (type == N && !(reach & ~us & ~hits[1 - c]))
        s -= pair(10, 12);
    }
    if (attackers >= 2 && (us & p->piece[Q]))
      s += weights[472 + min(11, units / 3)];
    s += pair(3, 2) * POP(control & ~hits[1 - c] & 0x003c7e7e7e7e3c00ULL);
    s += pair(7, 4) * POP(multiple & zone);
    defended[c] = control;
    twice[c] = multiple;
    if (us & p->piece[Q]) {
      // Local pressure scales with the number of pieces joining the attack.
      int exposed = POP(zone & control & ~hits[1 - c]);
      s += pair(min(84, exposed * attackers * 3), 0);
    }
    EACH(bb, our) {
      int a = FIRST(bb), rank = (a >> 3) ^ (c * 7), b = a + step;
      if ((file[a] & our) != BIT(a))
        s += weights[450];
      if (!(adjacent[a] & our))
        s += weights[451];
      if (BIT(a) & hits[c])
        s += weights[452];
      if (our & adjacent[a] & (255ULL << (a & 56)))
        s += weights[453];
      if (!(front[c][a] & (their | (our & file[a])))) {
        s += weights[454 + rank];
        if (p->board[b])
          s += weights[464];
        if (rank >= 3) {
          if (!p->phase && !(occ & front[c][a] & file[a])) {
            int promotion = (a & 7) + (c ? 0 : 56);
            int turns = 7 - rank + (c != p->turn);
            if (distance(enemy, promotion) > turns)
              s += pair(0, 350);
          }
          s += distance(enemy, b) * weights[462] + distance(k, b) * weights[463];
          if (!(p->board[b]) && (control & BIT(b)) && !(hits[1 - c] & BIT(b)))
            s += pair(1, 4) * rank;
        }
      }
    }
    EACH(bb, king[k] & (file[k] | adjacent[k]) &
                 (c ? rays[4][k] | rays[6][k] | rays[7][k] : rays[0][k] | rays[2][k] | rays[3][k])) {
      int a = FIRST(bb);
      s += weights[(our & BIT(a))                                         ? 467
                   : ((unsigned)(a + step) < 64 && (our & BIT(a + step))) ? 468
                                                                          : 469];
      if (!(our & file[a]))
        s += weights[470];
    }
    score += sign * s;
  }
  // Loose pieces and weak squares in the opposing king ring.
  for (int c = 0; c < 2; c++) {
    int other = 1 - c;
    U weak = defended[c] & (~defended[other] | (twice[c] & ~twice[other] & ~hits[other]));
    U hanging = weak & p->side[other] & ~p->piece[K];
    int attack = POP(weak & king[kings[other]]);
    score += (1 - 2 * c) *
             (pair(15, 19) * POP(hanging & ~p->piece[P]) + pair(5, 9) * POP(hanging & p->piece[P]) +
              pair(6, 0) * attack * !!(p->piece[Q] & p->side[c]));
  }
  int mg = (Short)score, eg = (score - mg) >> 16, t = min(24, p->phase);
  if (t <= 6 && absval(eg) > 370) {
    int weak = kings[eg > 0];
    eg += (eg > 0 ? 1 : -1) * (10 * (absval(2 * (weak & 7) - 7) + absval(2 * (weak >> 3) - 7)) -
                               20 * distance(kings[0], kings[1]));
  }
  int result = (mg * t + eg * (24 - t)) / 24;
  return (p->turn ? -result : result) + 12;
}
int staticEval(void) {
  return evaluate(&root);
}

// Search memory. Move history is split into source/destination, response
// to the preceding move, and captures grouped by victim.
typedef struct {
  U key;
  Short score, eval;
  unsigned short move;
  Byte depth, bound;
} Entry;
enum { LOW = 1, HIGH = 2, EXACT = 3 };
static Entry table[1 << 20];
static Short quiet[2][4096], reply[1024][1024], captures[1024][7], residual[2][MAXH];
static int killer[NPLY], previous[NPLY], evals[NPLY], pv[NPLY][NPLY], length[NPLY];
static int nodes, qn, limit, stopped, iteration;
static int result[110];
__attribute__((import_module("env"), import_name("expired"))) int expired(void);
static inline void reward(Short *cell, int delta) {
  *cell += delta - *cell * absval(delta) / MAXH;
}
static inline int captured(Position *p, int move) {
  int b = TO(move);
  return (p->board[b] & 7) ? (p->board[b] & 7) : b == p->ep && (p->board[FROM(move)] & 7) == P;
}
static inline int pieceTo(Position *p, int m) {
  return p->board[FROM(m)] * 64 + TO(m);
}
static inline U defenders(Position *p, int b, U occ, int c) {
  U own = p->side[c] & occ;
  U pieces = (pawn[1 - c][b] & p->piece[P]) | (horse[b] & p->piece[N]) | (king[b] & p->piece[K]);
  U diag = own & (p->piece[B] | p->piece[Q]), straightLine = own & (p->piece[R] | p->piece[Q]);
  if (diag)
    pieces |= diagonal(b, occ) & diag;
  if (straightLine)
    pieces |= straight(b, occ) & straightLine;
  return pieces & own;
}
// Can we exchange on the destination without losing more than allowed?
static int safe(Position *p, int m, int target) {
  int a = FROM(m), b = TO(m), c = p->turn;
  if (PROMO(m) || b == p->ep)
    return 1;
  int balance = value[p->board[b] & 7] - target;
  if (balance < 0)
    return 0;
  balance -= value[p->board[a] & 7];
  if (balance >= 0)
    return 1;
  U occ = (p->side[0] | p->side[1]) & ~BIT(a) & ~BIT(b);
  for (;;) {
    c ^= 1;
    U hits = defenders(p, b, occ, c);
    if (!hits)
      break;
    int t = P;
    while (!(p->piece[t] & hits))
      t++;
    U attackers = p->piece[t] & hits;
    occ ^= attackers & -attackers;
    balance = -balance - 1 - value[t];
    if (balance >= 0) {
      if (t == K && defenders(p, b, occ, 1 - c))
        c ^= 1;
      c ^= 1;
      break;
    }
  }
  return c != p->turn;
}
static inline int rankMove(Position *p, int m, int hash, int ply) {
  if (m == hash)
    return 2000000;
  int v = captured(p, m), idx = pieceTo(p, m);
  if (PROMO(m))
    return 900000 + value[PROMO(m)];
  if (v)
    return (safe(p, m, -50) ? 500000 : -50000) + value[v] * 32 + captures[idx][v];
  if (killer[ply] == m)
    return 80000;
  return quiet[p->turn][m & 4095] + reply[previous[ply]][idx];
}
static inline void pick(Choice *list, int n, int i) {
  int j = i;
  for (int k = i + 1; k < n; k++)
    if (list[k].rank > list[j].rank)
      j = k;
  Choice swap = list[i];
  list[i] = list[j];
  list[j] = swap;
}
static int search(Position *p, int ply, int depth, int alpha, int beta, int canPass, int cut) {
  length[ply] = ply;
  if (stopped || nodes >= limit || (!(nodes & 511) && expired())) {
    stopped = 1;
    return 0;
  }
  nodes++;
  if (ply >= NPLY - 2)
    return evaluate(p);
  int c = p->turn, inCheck = check(p, c), pvNode = beta > alpha + 1;
  int index = base + ply;
  history[index] = p->key;
  if (ply) {
    if (p->clock >= 100 && !inCheck)
      return 0;
    if (p->phase <= 1 && !p->piece[P])
      return 0;
    int earlier = 0;
    for (int i = index - 4; i >= max(0, index - p->clock); i -= 2) {
      if (history[i] == p->key && (i >= base || ++earlier >= 2))
        return (ply & 1) ? 18 : -18;
    }
    alpha = max(alpha, ply - MATE);
    beta = min(beta, MATE - ply - 1);
    if (alpha >= beta)
      return alpha;
  }
  if (inCheck && ply < iteration * 2)
    depth++;
  int q = depth <= 0, need = max(0, depth), hash = 0;
  if (q)
    qn++;
  Entry *tt = &table[p->key & ((1 << 20) - 1)];
  int hit = tt->key == p->key && tt->bound;
  int old = 0;
  if (hit) {
    hash = tt->move;
    old = tt->score;
    if (old > 29000)
      old -= ply;
    if (old < -29000)
      old += ply;
    if (!pvNode && tt->depth >= need && (tt->bound & (old >= beta ? LOW : HIGH)) && p->clock < 90)
      return old;
  }
  Short *corr = &residual[c][p->pawns & (MAXH - 1)];
  int raw = hit ? tt->eval : evaluate(p);
  int estimate = raw + *corr / 96;
  evals[ply] = inCheck ? -31000 : estimate;
  int improving = ply >= 2 && estimate > evals[ply - 2];
  int best = -31000, bestMove = 0, original = alpha;
  if (!inCheck) {
    if (q) {
      best = estimate;
      if (best >= beta)
        return (best + beta) / 2;
      alpha = max(alpha, best);
    } else if (!pvNode && absval(beta) < 28000) {
      if (depth <= 7 && estimate - (76 * depth - 35 * improving) >= beta)
        return (estimate + beta) / 2;
      if (depth <= 2 && estimate + 260 * depth < alpha)
        return search(p, ply, 0, alpha, beta, 0, 0);
      if (canPass && depth >= 3 && estimate >= beta && (p->side[c] & ~(p->piece[P] | p->piece[K]))) {
        Position pass = *p;
        pass.turn ^= 1;
        pass.key ^= sideKey ^ epKey[p->ep];
        pass.ep = 64;
        pass.clock = 0;
        previous[ply + 1] = 0;
        int d = depth - 4 - depth / 4 - min(3, (estimate - beta) / 180);
        int score = -search(&pass, ply + 1, d, -beta, -beta + 1, 0, !cut);
        if (score >= beta)
          return score > 29000 ? beta : score;
      }
    }
    if (!hash && depth >= 4 && (pvNode || cut))
      depth--;
  }
  Choice moves[256];
  int n = generate(p, moves, q && !inCheck);
  for (int i = 0; i < n; i++)
    moves[i].rank = rankMove(p, moves[i].m, hash, ply);
  int legal = 0, tried[256], numQuiet = 0;
  Position next;
  killer[ply + 1] = 0;
  for (int i = 0; i < n; i++) {
    pick(moves, n, i);
    int m = moves[i].m, rank = moves[i].rank, v = captured(p, m), idx = pieceTo(p, m);
    int calm = !v && !PROMO(m);
    if (q && !inCheck && !PROMO(m)) {
      if (rank < 0 || estimate + value[v] + 150 < alpha || !safe(p, m, -30))
        continue;
    }
    if (!q && ply && legal && !pvNode && !inCheck && best > -28000) {
      if (calm && depth <= 6 && numQuiet >= (3 + depth * depth) / (2 - improving))
        continue;
      if (calm && depth <= 5 && rank < -3000 * depth)
        continue;
      if (depth <= 5 && rank < 80000 && !safe(p, m, calm ? -70 * depth : -110 * depth))
        continue;
    }
    make(p, &next, m);
    if (check(&next, c))
      continue;
    if (p->clock >= 100 && ply)
      return 0;
    int gives = check(&next, 1 - c);
    if (!q && !inCheck && !pvNode && legal && calm && !gives && depth <= 4 &&
        estimate + 85 + 90 * depth <= alpha && best > -28000)
      continue;
    legal++;
    previous[ply + 1] = idx;
    if (calm)
      tried[numQuiet++] = m;
    int d = depth - 1, score;
    if (legal == 1)
      score = -search(&next, ply + 1, d, -beta, -alpha, 1, !pvNode && !cut);
    else {
      int r = 0;
      if (depth >= 3 && legal > (pvNode ? 3 : 1) && !gives && (calm || rank < 0)) {
        r = reductions[min(63, depth)][min(63, legal)] + cut + !improving - pvNode - inCheck;
        if (calm)
          r -= max(-2, min(2, rank / 4400));
        r = min(d - 1, max(0, r));
      }
      score = -search(&next, ply + 1, d - r, -alpha - 1, -alpha, 1, 1);
      if (r && score > alpha)
        score = -search(&next, ply + 1, d, -alpha - 1, -alpha, 1, !cut);
      if (score > alpha && score < beta)
        score = -search(&next, ply + 1, d, -beta, -alpha, 1, 0);
    }
    if (stopped)
      return 0;
    if (score > best) {
      best = score;
      bestMove = m;
      if (score > alpha) {
        alpha = score;
        if (pvNode) {
          pv[ply][ply] = m;
          length[ply] = length[ply + 1];
          for (int j = ply + 1; j < length[ply]; j++)
            pv[ply][j] = pv[ply + 1][j];
        }
        if (score >= beta) {
          if (!q) {
            int amount = min(2000, 55 * depth * depth + 40 * depth);
            if (calm) {
              killer[ply] = m;
              for (int j = 0; j < numQuiet; j++) {
                int other = tried[j], bonus = other == m ? amount : -amount / 2;
                reward(&quiet[c][other & 4095], bonus);
                reward(&reply[previous[ply]][pieceTo(p, other)], bonus);
              }
            } else if (v)
              reward(&captures[idx][v], amount);
          }
          break;
        }
      }
    }
  }
  if (!legal && (!q || inCheck))
    return inCheck ? ply - MATE : 0;
  int bound = best >= beta ? LOW : best > original ? EXACT : HIGH;
  if (!inCheck && !q && absval(best) < 2500 && (!bestMove || !captured(p, bestMove)) &&
      (bound == EXACT || (bound == LOW ? best > estimate : best < estimate))) {
    reward(corr, min(450, max(-450, (best - estimate) * depth)));
  }
  if (!hit || tt->depth <= need + 2 || bound == EXACT) {
    int store = best + (best > 29000 ? ply : best < -29000 ? -ply : 0);
    *tt = (Entry){p->key, store, raw, bestMove ? bestMove : hash, need, bound};
  }
  return best;
}
int *think(int maxNodes) {
  nodes = qn = stopped = 0;
  limit = maxNodes;
  result[0] = result[1] = result[2] = 0;
  for (iteration = 1; iteration <= 60; iteration++) {
    int margin = iteration >= 5 ? 25 : 32000, center = result[1], score;
    for (;;) {
      score =
          search(&root, 0, iteration, max(-31000, center - margin), min(31000, center + margin), 0, 0);
      if (stopped || (score > center - margin && score < center + margin))
        break;
      margin *= 3;
    }
    if (stopped)
      break;
    result[0] = iteration;
    result[1] = score;
    result[2] = length[0];
    for (int j = 0; j < length[0]; j++)
      result[5 + j] = pv[0][j];
    if (absval(score) > 29000 || nodes >= limit || !length[0])
      break;
  }
  result[3] = nodes;
  result[4] = qn;
  return result;
}
