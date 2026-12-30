"""Turns the game's own Luau into JavaScript, so the real map, the real Remainder and the real chase run in a web page (web/build.py).

Only what our files use.  A table is a JS array with an empty place 0, and its named things are called $name.  nil is undefined.
Several values at once come back as one Many; `loose` holds the names of functions that ever do that, so everything else stays plain and fast."""
import json, re
TOKEN = re.compile(r'''(?P<skip>\s+|--\[(?P<a>=*)\[.*?\](?P=a)\]|--[^\n]*)|(?P<long>\[(?P<b>=*)\[.*?\](?P=b)\])|(?P<num>0[xX][0-9a-fA-F_]+|(?:\d[\d_]*\.?[\d_]*|\.\d[\d_]*)(?:[eE][+-]?\d+)?)|(?P<name>[A-Za-z_]\w*)|(?P<str>"(?:\\.|[^"\\\n])*"|'(?:\\.|[^'\\\n])*')|(?P<op>\.\.\.|\.\.=|//=|\.\.|//|==|~=|<=|>=|::|->|\+=|-=|\*=|/=|%=|\^=|[-+*/%^#<>=(){}\[\];:,.?|&@])''', re.S)
WORDS = set('and break do else elseif end false for function if in local nil not or repeat return then true until while'.split())
PREC = {'or': (1, 1), 'and': (2, 2), '<': (3, 3), '>': (3, 3), '<=': (3, 3), '>=': (3, 3), '~=': (3, 3), '==': (3, 3), '..': (5, 4), '+': (6, 6), '-': (6, 6), '*': (7, 7), '/': (7, 7), '//': (7, 7), '%': (7, 7), '^': (10, 9)}
MATH = {k: 'Math.' + k for k in 'floor ceil sqrt abs sin cos tan exp max min acos asin atan2 log10'.split()}
MATH |= dict(clamp='R.clamp', rad='R.rad', deg='R.deg', round='R.round', sign='Math.sign', noise='R.noise', random='R.random', log='R.log', pow='Math.pow', atan='Math.atan')
NATIVE_MANY = {'ToOrientation', 'GetComponents', 'ToAxisAngle', 'pcall', 'unpack', 'byte', 'gsub', 'find', 'next', 'select', 'modf', 'match'}

def tokens(s):
    out, i = [], 0
    while i < len(s):
        m = TOKEN.match(s, i)
        if not m: raise SyntaxError('at %r' % s[i:i + 40])
        i = m.end()
        if m['skip']: continue
        k = m.lastgroup if m['long'] is None else 'str'
        for k in ('long', 'num', 'name', 'str', 'op'):
            if m[k] is not None: break
        v = m[k]
        if k == 'name' and v in WORDS: k = 'op'
        if k == 'long': n = len(m['b']) + 2; v = v[n:-n]; v = v[1:] if v[:1] == '\n' else v; k = 'str'
        elif k == 'str': v = re.sub(r'\\(\d{1,3}|x[0-9a-fA-F]{2}|.)', lambda q: chr(int(q[1])) if q[1].isdigit() else chr(int(q[1][1:], 16)) if q[1][0] == 'x' and len(q[1]) == 3 else {'n': '\n', 't': '\t', 'r': '\r', '0': '\0'}.get(q[1], q[1]), v[1:-1], flags=re.S)
        out.append((k, v, s.count('\n', 0, m.start()) + 1))
    return out + [('end', '', 0)] * 4

class Parse:
    def __init__(s, src, name): s.t, s.i, s.name = tokens(src), 0, name
    def at(s, v, n=0): return s.t[s.i + n][0] == 'op' and s.t[s.i + n][1] == v
    def take(s, v):
        if s.at(v): s.i += 1; return True
        return False
    def need(s, v):
        if not s.take(v): raise SyntaxError('%s:%d wanted %s, got %r' % (s.name, s.t[s.i][2], v, s.t[s.i][1]))
    def word(s):
        k, v, l = s.t[s.i]
        if k != 'name': raise SyntaxError('%s:%d wanted a name, got %r' % (s.name, l, v))
        s.i += 1; return v
    # types are only looked past.  says "number" for a plain number
    def type(s):
        k = s.simple()
        while s.at('|') or s.at('&') or s.at('?'):
            if s.take('?'): k = None
            else: s.i += 1; s.simple(); k = None
        return k
    def simple(s):
        k, v, _ = s.t[s.i]
        if s.at('{') or s.at('('):
            o, c = ('{', '}') if v == '{' else ('(', ')'); d = 0
            while True:
                if s.at(o): d += 1
                if s.at(c): d -= 1
                s.i += 1
                if d == 0: break
            if s.take('->'): s.type()
            return None
        s.i += 1
        if v == 'typeof' and s.at('('): return s.simple()
        while s.take('.'): s.i += 1
        if s.at('<'):
            d = 0
            while True:
                if s.at('<'): d += 1
                if s.at('>'): d -= 1
                s.i += 1
                if d == 0: break
            return None
        return v if k == 'name' else None
    def block(s, *ends):
        out = []
        while not any(s.at(e) for e in ends) and s.t[s.i][0] != 'end':
            if s.take(';'): continue
            q = s.stat()
            if q: out.append(q)
        return out
    def names(s):
        l = []
        while True:
            l.append((s.word(), s.type() if s.take(':') else None))
            if not s.take(','): return l
    def exprs(s):
        l = [s.expr()]
        while s.take(','): l.append(s.expr())
        return l
    def stat(s):
        k, v, line = s.t[s.i]
        if s.take('local'):
            if s.take('function'): n = s.word(); return ('localfn', n, s.func(n))
            n = s.names(); return ('local', n, s.exprs() if s.take('=') else [])
        if s.take('if'):
            arms = [(s.expr(), (s.need('then'), s.block('elseif', 'else', 'end'))[1])]; other = None
            while True:
                if s.take('elseif'): c = s.expr(); s.need('then'); arms.append((c, s.block('elseif', 'else', 'end')))
                elif s.take('else'): other = s.block('end'); s.need('end'); break
                else: s.need('end'); break
            return ('if', arms, other)
        if s.take('while'): c = s.expr(); s.need('do'); b = s.block('end'); s.need('end'); return ('while', c, b)
        if s.take('do'): b = s.block('end'); s.need('end'); return ('do', b)
        if s.take('for'):
            n = s.names()
            if s.take('='): e = s.exprs(); s.need('do'); b = s.block('end'); s.need('end'); return ('fornum', n[0][0], e, b)
            s.need('in'); e = s.exprs(); s.need('do'); b = s.block('end'); s.need('end'); return ('forin', [x[0] for x in n], e, b)
        if s.take('repeat'): b = s.block('until'); s.need('until'); return ('repeat', b, s.expr())
        if s.take('function'):
            t = ('name', s.word()); last = t[1]; me = False
            while s.at('.') or s.at(':'):
                me = s.at(':'); s.i += 1; last = s.word(); t = ('field', t, last)
            return ('assign', [t], [s.func(last, me)])
        if s.take('return'): return ('return', [] if any(s.at(e) for e in ('end', 'else', 'elseif', 'until', ';')) or s.t[s.i][0] == 'end' else s.exprs())
        if s.take('break'): return ('break',)
        if k == 'name' and v == 'continue' and not any(s.at(e, 1) for e in ('=', '.', '(', '[', ':', ',')): s.i += 1; return ('continue',)
        if k == 'name' and v in ('type', 'export') and s.t[s.i + 1][0] == 'name':
            s.i += 2 if v == 'export' else 1; s.word()
            if s.at('<'): s.i -= 1; s.simple()
            s.need('='); s.type(); return None
        e = s.suffixed()
        for op in ('+=', '-=', '*=', '/=', '//=', '%=', '^=', '..='):
            if s.take(op): return ('assign', [e], [('bin', op[:-1], e, s.expr())])
        if s.at('=') or s.at(','):
            l = [e]
            while s.take(','): l.append(s.suffixed())
            s.need('='); return ('assign', l, s.exprs())
        return ('call', e)
    def func(s, name=None, me=False):
        s.need('('); ps = [('self', None)] if me else []; rest = False
        while not s.at(')'):
            if s.take('...'):
                rest = True
                if s.take(':'): s.type()
            else: ps.append((s.word(), s.type() if s.take(':') else None))
            s.take(',')
        s.need(')'); r = s.type() if s.take(':') else None
        b = s.block('end'); s.need('end'); return ('func', name, ps, rest, b, r)
    def expr(s, low=0):
        if s.take('not'): l = ('not', s.expr(8))
        elif s.take('-'): l = ('neg', s.expr(8))
        elif s.take('#'): l = ('len', s.expr(8))
        else: l = s.cast()
        while s.t[s.i][0] == 'op' and s.t[s.i][1] in PREC and PREC[s.t[s.i][1]][0] > low:
            op = s.t[s.i][1]; s.i += 1; l = ('bin', op, l, s.expr(PREC[op][1]))
        return l
    def cast(s):
        e = s.atom()
        while s.take('::'): e = ('as', e, s.type())
        return e
    def atom(s):
        k, v, _ = s.t[s.i]
        if k == 'num': s.i += 1; v = v.replace('_', ''); return ('num', str(int(v, 16)) if v[:2].lower() == '0x' else v)
        if k == 'str': s.i += 1; return ('str', v)
        for w in ('nil', 'true', 'false', '...'):
            if s.take(w): return ('const', w)
        if s.at('{'): return s.table()
        if s.take('function'): return s.func()
        if s.take('if'):
            c = s.expr(); s.need('then'); a = s.expr()
            if s.at('elseif'): s.t[s.i] = ('op', 'if', 0); return ('ifx', c, a, s.expr())
            s.need('else'); return ('ifx', c, a, s.expr())
        return s.suffixed()
    def table(s):
        s.need('{'); l, h = [], []
        while not s.at('}'):
            if s.t[s.i][0] == 'name' and s.at('=', 1): k = ('str', s.word()); s.need('='); h.append((k, s.expr()))
            elif s.take('['): k = s.expr(); s.need(']'); s.need('='); h.append((k, s.expr()))
            else: l.append(s.expr())
            if not (s.take(',') or s.take(';')): break
        s.need('}'); return ('table', l, h)
    def suffixed(s):
        if s.take('('): e = s.expr(); s.need(')'); e = ('paren', e)
        else: e = ('name', s.word())
        while True:
            if s.take('.'): e = ('field', e, s.word())
            elif s.at('['): s.i += 1; k = s.expr(); s.need(']'); e = ('index', e, k)
            elif s.at(':') and s.t[s.i + 1][0] == 'name': s.i += 1; n = s.word(); e = ('method', e, n, s.args())
            elif s.at('(') or s.at('{') or s.t[s.i][0] == 'str': e = ('callx', e, s.args())
            else: return e
    def args(s):
        if s.t[s.i][0] == 'str': s.i += 1; return [('str', s.t[s.i - 1][1])]
        if s.at('{'): return [s.table()]
        s.need('('); l = [] if s.at(')') else s.exprs(); s.need(')'); return l

def called(e):  # the last word of what is called
    if e[0] == 'method': return e[2]
    f = e[1]
    while f[0] in ('paren', 'as'): f = f[1]
    return f[1] if f[0] == 'name' else f[2] if f[0] == 'field' else None
def loosen(trees):  # names of functions that can give more than one value
    many, back = set(NATIVE_MANY), {}
    def walk(n, fn):
        if isinstance(n, tuple):
            if n and n[0] == 'func': fn = n[1] or '?'; walk(n[4], fn); return
            if n and n[0] == 'local' and len(n[1]) == len(n[2]):
                for a, b in zip(n[1], n[2]):
                    b_ = b
                    if b_[0] == 'func': walk(b_[4], a[0])
                    else: walk(b_, fn)
                return
            if n and n[0] == 'table':
                for x in n[1]: walk(x, fn)
                for k, v in n[2]:
                    if v[0] == 'func' and k[0] == 'str': walk(v[4], k[1])
                    else: walk(k, fn); walk(v, fn)
                return
            if n and n[0] == 'assign':
                for a, b in zip(n[1], n[2]):
                    if b[0] == 'func' and a[0] in ('field', 'name'): walk(b[4], a[2] if a[0] == 'field' else a[1])
                    else: walk(b, fn)
                for a in n[1]: walk(a, fn)
                return
            if n and n[0] == 'return':
                if len(n[1]) > 1 or n[1] == [('const', '...')]: many.add(fn)
                elif len(n[1]) == 1 and n[1][0][0] in ('callx', 'method'): back.setdefault(fn, set()).add(called(n[1][0]))
            for x in n: walk(x, fn)
        elif isinstance(n, list):
            for x in n: walk(x, fn)
    for t in trees: walk(t, 'module')
    while True:
        new = {f for f, l in back.items() if f not in many and l & many}
        if not new: return many - {'?'}
        many |= new

class Write:
    def __init__(s, many): s.many, s.n, s.scope, s.temps, s.kinds = many, 0, [{}], [[]], {}
    def new(s, name, num=False, fn=None):
        s.n += 1; j = '%s_%d' % (name, s.n); s.scope[-1][name] = j; s.kinds[j] = ('num' if num else None, fn); return j
    def find(s, name):
        for d in reversed(s.scope):
            if name in d: return d[name]
    def temp(s): s.n += 1; t = 't%d' % s.n; s.temps[-1].append(t); return t
    def block(s, b):
        s.scope.append({}); o = ''.join(s.stat(x) for x in b); s.scope.pop(); return o
    # what is certainly a number, what is certainly true or false
    def num(s, e):
        k = e[0]
        if k in ('num', 'len'): return True
        if k == 'name': j = s.find(e[1]); return bool(j and s.kinds[j][0] == 'num')
        if k == 'paren': return s.num(e[1])
        if k == 'as': return e[2] == 'number' or s.num(e[1])
        if k == 'neg': return s.num(e[1])
        if k == 'field': return e[1] == ('name', 'math') and e[2] in ('pi', 'huge') or e[2] in ('X', 'Y', 'Z', 'Magnitude')
        if k == 'callx': f = e[1]; return f[0] == 'field' and f[1] == ('name', 'math') and f[2] in MATH or f[0] == 'field' and f[1] in (('name', 'bit32'), ('name', 'buffer')) and f[2] not in ('create',)
        if k == 'method': return e[2] in ('Dot', 'NextNumber', 'NextInteger')
        if k == 'bin':
            if e[1] in ('//', '%', '^'): return True
            if e[1] in ('+', '-'): return s.num(e[2]) or s.num(e[3])
            if e[1] in ('*', '/'): return s.num(e[2]) and s.num(e[3])
            if e[1] == 'or': return s.num(e[3]) and (s.num(e[2]) or e[2][0] == 'bin' and e[2][1] == 'and' and s.num(e[2][3]))
        if k == 'ifx': return s.num(e[2]) and s.num(e[3])
        return False
    def bool(s, e): return e[0] == 'not' or e[0] == 'const' and e[1] in ('true', 'false') or e[0] == 'bin' and (e[1] in ('==', '~=', '<', '>', '<=', '>=') or e[1] in ('and', 'or') and s.bool(e[2]) and s.bool(e[3])) or e[0] == 'paren' and s.bool(e[1]) or e[0] == 'method' and e[2] in ('IsA',)
    def yes(s, e):  # as a condition
        if e[0] == 'paren': return s.yes(e[1])
        if e[0] == 'not': return '!' + s.wrap(s.yes(e[1]))
        if e[0] == 'bin' and e[1] in ('and', 'or'): return '(%s %s %s)' % (s.yes(e[2]), '&&' if e[1] == 'and' else '||', s.yes(e[3]))
        return s.ex(e) if s.bool(e) else 'R.T(%s)' % s.ex(e)
    def wrap(s, x): return x if re.fullmatch(r'[\w.$]+(\([^()]*\))?', x) or x[0] == '(' and x[-1] == ')' and s.closed(x) else '(%s)' % x
    def closed(s, x):
        d = 0
        for i, c in enumerate(x):
            d += c == '('; d -= c == ')'
            if d == 0: return i == len(x) - 1
        return False
    def maybe(s, e):  # can this call give more than one value?
        while e[0] == 'as': return False
        if e[0] == 'const' and e[1] == '...': return True
        if e[0] not in ('callx', 'method'): return False
        n = called(e)
        if n is None: return True
        if e[0] == 'callx':
            f = e[1]
            if f[0] == 'name':
                j = s.find(n)
                if j and s.kinds[j][1] is None: return True  # handed in from somewhere: anything
            if f[0] == 'field' and f[1][0] == 'name' and f[1][1] in ('math', 'Vector3', 'CFrame', 'bit32', 'buffer', 'os', 'task', 'coroutine'): return n in ('modf',)
        return n in s.many
    def ex(s, e):  # one value
        if e[0] == 'const' and e[1] == '...': return 'rest[0]'
        x = s.raw(e); return 'R.one(%s)' % x if s.maybe(e) else x
    def list(s, l):  # several values, the last one opened up
        if not l: return ''
        o = [s.ex(x) for x in l[:-1]]; e = l[-1]
        if e == ('const', '...'): o.append('...rest')
        elif s.maybe(e): o.append('...R.all(%s)' % s.raw(e))
        else: o.append(s.ex(e))
        return ', '.join(o)
    def raw(s, e):
        k = e[0]
        if k == 'num': return e[1]
        if k == 'str': return json.dumps(e[1], ensure_ascii=False)
        if k == 'const': return {'nil': 'undefined'}.get(e[1], e[1])
        if k == 'as': return s.ex(e[1])
        if k == 'paren': return s.wrap(s.ex(e[1]))
        if k == 'name': return s.find(e[1]) or ('script' if e[1] == 'script' else 'G.$' + e[1])
        if k == 'field':
            if e[1] == ('name', 'math') and not s.find('math'):
                if e[2] == 'pi': return 'Math.PI'
                if e[2] == 'huge': return 'Infinity'
            return s.wrap(s.ex(e[1])) + '.$' + e[2]
        if k == 'index':
            if e[2][0] == 'str': return s.wrap(s.ex(e[1])) + ('.$' + e[2][1] if re.fullmatch(r'\w+', e[2][1]) else '["$" + %s]' % json.dumps(e[2][1]))
            if s.num(e[2]): return '%s[%s]' % (s.wrap(s.ex(e[1])), s.ex(e[2]))
            return 'R.get(%s, %s)' % (s.ex(e[1]), s.ex(e[2]))
        if k == 'callx':
            f = e[1]
            if f[0] == 'field' and f[1] == ('name', 'math') and f[2] in MATH: return '%s(%s)' % (MATH[f[2]], s.list(e[2]))
            if f[0] == 'field' and f[1] == ('name', 'table') and f[2] == 'insert' and len(e[2]) == 2: return 'R.push(%s, %s)' % (s.ex(e[2][0]), s.ex(e[2][1]))
            return '%s(%s)' % (s.wrap(s.ex(f)), s.list(e[2]))
        if k == 'method':
            o = e[1]
            if o[0] == 'name': x = s.raw(o); return '%s.$%s(%s)' % (x, e[2], ', '.join(q for q in (x, s.list(e[3])) if q))
            t = s.temp(); return '(%s = %s).$%s(%s)' % (t, s.ex(o), e[2], ', '.join(q for q in (t, s.list(e[3])) if q))
        if k == 'func': return s.func(e)
        if k == 'table':
            t = '[%s]' % ', '.join(q for q in ('undefined', s.list(e[1])) if q)
            if not e[2]: return t
            if all(a[0] == 'str' and re.fullmatch(r'\w+', a[1]) for a, _ in e[2]): return 'Object.assign(%s, { %s })' % (t, ', '.join('$%s: %s' % (a[1], s.ex(b)) for a, b in e[2]))
            return 'R.table(%s, [%s])' % (t, ', '.join('[%s, %s]' % (s.ex(a), s.ex(b)) for a, b in e[2]))
        if k == 'not': return '!' + s.wrap(s.yes(e[1]))
        if k == 'neg': return '(-%s)' % s.wrap(s.ex(e[1])) if s.num(e[1]) else 'R.neg(%s)' % s.ex(e[1])
        if k == 'len': return 'R.len(%s)' % s.ex(e[1])
        if k == 'ifx': return '(%s ? %s : %s)' % (s.yes(e[1]), s.ex(e[2]), s.ex(e[3]))
        op, a, b = e[1], e[2], e[3]
        if op in ('and', 'or'):
            if s.bool(e): return s.yes(e)
            if op == 'or' and a[0] == 'bin' and a[1] == 'and' and (s.num(a[3]) or a[3][0] in ('str', 'table', 'func')): return '(%s ? %s : %s)' % (s.yes(a[2]), s.ex(a[3]), s.ex(b))
            if s.bool(a): return '(%s %s %s)' % (s.yes(a), '&&' if op == 'and' else '||', s.ex(b))
            t = s.temp(); return '(R.T(%s = %s) ? %s : %s)' % ((t, s.ex(a)) + ((s.ex(b), t) if op == 'and' else (t, s.ex(b))))
        x, y = s.ex(a), s.ex(b)
        if op in ('==', '~='): return '(%s %s %s)' % (x, '===' if op == '==' else '!==', y)
        if op in ('<', '>', '<=', '>='): return '(%s %s %s)' % (x, op, y)
        if op == '..': return '(R.str(%s) + R.str(%s))' % (x, y)
        if op == '^': return '(%s ** %s)' % ('(%s)' % x if x[0] == '-' else s.wrap(x), s.wrap(y)) if y != '2' or not re.fullmatch(r'[\w.$]+', x) else '(%s * %s)' % (x, x)
        if op == '//': return 'Math.floor(%s / %s)' % (x, y)
        if op == '%': return 'R.mod(%s, %s)' % (x, y)
        if op in '+-' and (s.num(a) or s.num(b)) or s.num(a) and s.num(b): return '(%s %s %s)' % (x, op, y)
        return 'R.%s(%s, %s)' % ({'+': 'add', '-': 'sub', '*': 'mul', '/': 'div'}[op], x, y)
    def func(s, e, name=''):
        s.scope.append({}); s.temps.append([]); ps = [s.new(n, t == 'number') for n, t in e[2]]
        if e[3]: ps.append('...rest')
        b = s.block(e[4]); t = s.temps.pop(); s.scope.pop()
        return 'function %s(%s) {%s\n%s}' % (name, ', '.join(ps), ' let %s;' % ', '.join(t) if t else '', b)
    def put(s, t, v, sure=False):
        if t[0] == 'name': return '%s = %s;\n' % (s.find(t[1]) or 'G.$' + t[1], v)
        if t[0] == 'field': return '%s.$%s = %s;\n' % (s.wrap(s.ex(t[1])), t[2], v)
        if s.num(t[2]) and sure: return '%s[%s] = %s;\n' % (s.wrap(s.ex(t[1])), s.ex(t[2]), v)
        return 'R.set(%s, %s, %s);\n' % (s.ex(t[1]), s.ex(t[2]), v)
    def stat(s, q):
        k = q[0]
        if k == 'localfn': j = s.new(q[1], fn=q[1]); return 'const %s = %s;\n' % (j, s.func(q[2], j))
        if k == 'local':
            n, v = q[1], q[2]
            if len(v) and len(n) > len(v) and s.maybe(v[-1]):
                s.n += 1; r = 'r%d' % s.n; first = [s.ex(x) for x in v[:-1]]; o = 'const %s = R.all(%s);\n' % (r, s.raw(v[-1])) if v[-1] != ('const', '...') else 'const %s = rest;\n' % r
                got = first + ['%s[%d]' % (r, i) for i in range(len(n) - len(first))]; nums = [False] * len(n)
            else: o = ''; got = [s.func(x, '') if x[0] == 'func' else s.ex(x) for x in v]; nums = [s.num(x) for x in v]
            js = []
            for i, (a, t) in enumerate(n): js.append('%s = %s' % (s.new(a, t == 'number' or t is None and i < len(nums) and nums[i], fn=a if i < len(v) and v[i][0] == 'func' else None), got[i]) if i < len(got) else s.new(a, t == 'number'))
            return o + 'let %s;\n' % ', '.join(js) + ''.join(s.ex(x) + ';\n' for x in v[len(n):] if x[0] in ('callx', 'method'))
        if k == 'assign':
            t, v = q[1], q[2]
            if len(t) == 1: return s.put(t[0], s.ex(v[0]), s.num(v[0]) or v[0][0] in ('table', 'str', 'func'))
            s.n += 1; r = 'r%d' % s.n; return '{ const %s = [%s];\n' % (r, s.list(v)) + ''.join(s.put(x, '%s[%d]' % (r, i)) for i, x in enumerate(t)) + '}\n'
        if k == 'call': return s.raw(q[1]) + ';\n'
        if k == 'do': return '{\n%s}\n' % s.block(q[1])
        if k == 'if': return ' else '.join('if (%s) {\n%s}' % (s.yes(c), s.block(b)) for c, b in q[1]) + (' else {\n%s}' % s.block(q[2]) if q[2] is not None else '') + '\n'
        if k == 'while': return 'while (%s) {\n%s}\n' % (s.yes(q[1]), s.block(q[2]))
        if k == 'repeat':
            s.scope.append({}); b = ''.join(s.stat(x) for x in q[1]); c = s.yes(q[2]); s.scope.pop()
            if 'continue' in repr([x for x in q[1]]): raise SyntaxError('continue in repeat')
            return 'while (true) {\n%sif (%s) break;\n}\n' % (b, c)
        if k == 'fornum':
            e = [s.ex(x) for x in q[2]]; s.n += 1; i, m, d = 'i%d' % s.n, 'm%d' % s.n, 'd%d' % s.n; s.scope.append({}); v = s.new(q[1], True); b = s.block(q[3]); s.scope.pop(); step = e[2] if len(e) > 2 else '1'
            if re.fullmatch(r'\(?-?[\d.]+\)?', step): test = '%s %s %s' % (i, '>=' if '-' in step else '<=', m); return 'for (let %s = %s, %s = %s; %s; %s += %s) { let %s = %s;\n%s}\n' % (i, e[0], m, e[1], test, i, step, v, i, b)
            return 'for (let %s = %s, %s = %s, %s = %s; %s > 0 ? %s <= %s : %s >= %s; %s += %s) { let %s = %s;\n%s}\n' % (i, e[0], m, e[1], d, step, d, i, m, i, m, i, d, v, i, b)
        if k == 'forin':
            s.n += 1; it = 'it%d' % s.n; x = '...'
            src = q[2][0] if len(q[2]) == 1 else None
            if src is None: raise SyntaxError('for in with more than one thing')
            if src[0] == 'callx' and src[1][0] == 'name' and src[1][1] in ('pairs', 'ipairs'): src = src[2][0]
            x = s.ex(src); s.scope.append({}); v = [s.new(a) for a in q[1]]; b = s.block(q[3]); s.scope.pop()
            return 'for (const %s = R.iter(%s); %s.next();) { let %s;\n%s}\n' % (it, x, it, ', '.join('%s = %s.%s' % (a, it, 'kv'[i]) for i, a in enumerate(v)), b)
        if k == 'return': return 'return;\n' if not q[1] else 'return %s;\n' % (s.raw(q[1][0]) if len(q[1]) == 1 and q[1][0] != ('const', '...') else 'new R.Many([%s])' % s.list(q[1]))
        return k + ';\n'

def convert(files):
    """files: {path: source}.  Every one becomes a function of (script, require), as in Roblox"""
    trees = {}
    for p, src in files.items():
        q = Parse(src, p); trees[p] = q.block()
        if q.t[q.i][0] != 'end': raise SyntaxError('%s:%d %r' % (p, q.t[q.i][2], q.t[q.i][1]))
    many = loosen(trees.values()); out = []
    for p, t in trees.items():
        w = Write(many); w.temps = [[]]; b = w.block(t); tm = w.temps[0]
        out.append('// %s\nM[%s] = function (script) {%s\n%s};\n' % (p, json.dumps(p), ' let %s;' % ', '.join(tm) if tm else '', b))
    return ''.join(out), many
