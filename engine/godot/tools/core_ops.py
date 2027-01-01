#!/usr/bin/env python3
"""Which lines that run on several cores at once can crash the game (1 Jan 2027, small fish thread).

Godot 4.7 keeps, for every operator whose two sides it does not know when it reads the script, the first answer to "which function does this?" in the script itself. Two cores that come to such a line for the
very first time together: one reads the half-written answer and jumps to nowhere (signal 11; godotengine/godot issue 124010). A school crashed so once in some 700 first pictures. An operator with both sides
known is bound when the script is read and has no such gap. Known = a built-in type on both sides: not Variant (an untyped var, dictionary.get, a field of an untyped object), not an object (x != null: write
`if x:`), and not a whole number divided by or modulo a whole number (Godot leaves that one open too: write posmod, or divide by a float).

python3 tools/core_ops.py [NAME ...]     checks the jobs in tools/core_ops.json (all, or those named); --list = also what it could not read; --fault = plants one such line in each job. Exit 1 = such a line.
core_ops.json: {"NAME": {"start": ["res file:function", ...], "files": [where it goes on], "skip": ["function", ...], "many": why such lines may stay (only for
jobs that do not start side by side; they are counted, and more than that number fails)}}: every function of those files whose name the job's functions call belongs to it."""
import ast, json, os, re, subprocess, sys, tempfile
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(HERE)
KNOWN = {'bool', 'int', 'float', 'String', 'StringName', 'NodePath', 'Vector2', 'Vector2i', 'Vector3', 'Vector3i', 'Vector4', 'Vector4i', 'Rect2', 'Rect2i', 'Plane', 'AABB', 'Basis', 'Transform2D', 'Transform3D',
         'Quaternion', 'Projection', 'Color', 'RID', 'Callable', 'Signal', 'Dictionary', 'Array', 'null'} | {'Packed%sArray' % k for k in ('Byte', 'Int32', 'Int64', 'Float32', 'Float64', 'String', 'Vector2', 'Vector3', 'Vector4', 'Color')}


def scan(s):
    """(index, char, depth) of everything outside strings; stops at a comment"""
    d = 0; i = 0
    while i < len(s):
        c = s[i]
        if c in '"\'':
            q = s[i:i + 3] if s[i:i + 3] == c * 3 else c; j = i + len(q)
            while j < len(s) and s[j:j + len(q)] != q: j += 2 if s[j] == '\\' else 1
            i = j + len(q); continue
        if c == '#': return
        if c in '([{': d += 1
        if c in ')]}': d -= 1
        yield i, c, d; i += 1


def bare(s):
    for i, c, d in scan(s): last = i
    e = 0; i = 0
    while i < len(s):      # cut the comment
        c = s[i]
        if c in '"\'':
            q = s[i:i + 3] if s[i:i + 3] == c * 3 else c; i += len(q)
            while i < len(s) and s[i:i + len(q)] != q: i += 2 if s[i] == '\\' else 1
            i += len(q); continue
        if c == '#': return s[:i]
        i += 1
    return s


def functions(text):
    """[(name, first line, indent, [(line, indent, statement text)])], a statement over several lines joined"""
    out = []; lines = text.split('\n'); i = 0
    while i < len(lines):
        m = re.match(r'(\t*)(?:static )?func (\w+)\(', lines[i])
        if not m: i += 1; continue
        ind = len(m[1]); body = []; first = i; cur = bare(lines[i]); i += 1
        while depth(cur) > 0: cur += ' ' + bare(lines[i]).strip(); i += 1
        head = cur; k = colon(head[head.index('('):], after_arrow=True); rest = head[head.index('('):][k + 1:].strip()
        if rest: body.append((first, ind + 1, rest))
        while i < len(lines):
            l = lines[i]
            if not bare(l).strip(): i += 1; continue
            t = len(l) - len(l.lstrip('\t'))
            if t <= ind: break
            at = i; cur = bare(l).strip(); i += 1
            while (depth(cur) > 0 or cur.endswith('\\')) and i < len(lines): cur = cur.rstrip('\\') + ' ' + bare(lines[i]).strip(); i += 1
            body.append((at, t, cur))
        out.append((m[2], first, ind, head, body, i))
    return out


def depth(s):
    d = 0
    for _, c, k in scan(s): d = k
    return d


def colon(s, after_arrow=False):
    """the colon that ends a header"""
    for i, c, d in scan(s):
        if c == ':' and d == 0 and s[i + 1:i + 2] != '=': return i
    return len(s)


def parts(s):
    out = []; a = 0
    for i, c, d in scan(s):
        if c == ';' and d == 0: out.append(s[a:i].strip()); a = i + 1
    out.append(s[a:].strip()); return [p for p in out if p]


class Probe:
    def __init__(self): self.at = []; self.ops = []; self.odd = []
    def of(self, src, line, fn):
        self.at.append((src, line, fn)); return len(self.at) - 1


def python(e):
    e = e.replace('&&', ' and ').replace('||', ' or '); e = re.sub(r'!(?!=)', ' not ', e); e = re.sub(r'(?<![\w&])[&^](?=")', '', e)
    return re.sub(r'\bnull\b', 'None', re.sub(r'\btrue\b', 'True', re.sub(r'\bfalse\b', 'False', e)))


def back(e): return re.sub(r'\bNone\b', 'null', re.sub(r'\bTrue\b', 'true', re.sub(r'\bFalse\b', 'false', e)))


OPS = {ast.Add: '+', ast.Sub: '-', ast.Mult: '*', ast.Div: '/', ast.Mod: '%', ast.Pow: '**', ast.LShift: '<<', ast.RShift: '>>', ast.BitOr: '|', ast.BitXor: '^', ast.BitAnd: '&', ast.Eq: '==', ast.NotEq: '!=',
       ast.Lt: '<', ast.LtE: '<=', ast.Gt: '>', ast.GtE: '>=', ast.In: 'in', ast.NotIn: 'not in', ast.USub: '-', ast.UAdd: '+', ast.Not: 'not', ast.Invert: '~'}


def look(expr, line, fn, pr, extra=None):
    """probes for both sides of every operator in an expression; returns the lines to put before it"""
    if not expr: return []
    if re.search(r'\bas\b', re.sub(r'"[^"]*"', '""', expr)) or re.search(r'\bfunc\s*\(', expr): pr.odd.append((fn, line, expr)); return []
    src = python(expr)
    try: tree = ast.parse('(' + src + ')', mode='eval')
    except SyntaxError: pr.odd.append((fn, line, expr)); return []
    whole = '(' + src + ')'; out = []
    def one(node):
        if isinstance(node, str): text = node
        else: text = back(ast.get_source_segment(whole, node) or ast.unparse(node))
        k = pr.of(text, line, fn); out.append('var __p%d: Signal = (%s)' % (k, text)); return k
    def still(n): return all(isinstance(x, (ast.Constant, ast.UnaryOp, ast.BinOp, ast.operator, ast.unaryop)) for x in ast.walk(n))
    for n in ast.walk(tree):
        if isinstance(n, ast.BinOp) and not still(n): pr.ops.append((line, fn, OPS.get(type(n.op), '?'), one(n.left), one(n.right)))
        elif isinstance(n, ast.Compare):
            a = n.left
            for o, b in zip(n.ops, n.comparators):
                if not isinstance(o, (ast.Is, ast.IsNot)): pr.ops.append((line, fn, OPS[type(o)], one(a), one(b)))
                a = b
        elif isinstance(n, ast.UnaryOp) and not still(n): pr.ops.append((line, fn, OPS[type(n.op)], one(n.operand), None))
    if extra: pr.ops.append((line, fn, extra[0], one(python(extra[1])) if False else one(extra[1]), one('(' + expr + ')')))
    return out


def rewrite(stmts, pr, fn):
    """one statement a line, with the probes before each"""
    out = []; chain = {}; cases = []      # where an if / elif chain began: probes of an elif go before the if
    def put(ind, text, line):
        segs = parts(text); i = 0
        while i < len(segs):
            s = segs[i]; m = re.match(r'(if|elif|while|for|match|else)\b', s)
            if m:
                w = m[1]; k = colon(s)
                if w == 'for':
                    j = re.search(r'\sin\s', s).start(); k = j + colon(s[j:]); cond = s[j + 4:k]
                elif w == 'else': k = s.index(':'); cond = ''
                else: cond = s[len(w):k].strip()
                pro = look(cond.strip(), line, fn, pr)
                if w in ('elif', 'else') and ind in chain: out[chain[ind]:chain[ind]] = [(ind, p) for p in pro]
                else: chain[ind] = len(out); out.extend((ind, p) for p in pro)
                if w == 'match': pr.odd.append((fn, line, s)); cases.append(ind)
                out.append((ind, s[:k + 1])); rest = '; '.join([s[k + 1:].strip()] + segs[i + 1:]).strip('; ')
                if rest: put(ind + 1, rest, line)
                return
            expr = None; extra = None
            m = re.match(r'(?:static )?(?:var|const)\s+\w+\s*(?::\s*[\w.\[\], ]+?)?\s*:?=\s*(.*)$', s, re.S)
            if m: expr = m[1]
            elif re.match(r'(var|pass|break|continue|assert|await)\b', s): expr = s[5:] if s.startswith('await') else None
            elif s.startswith('return'): expr = s[6:].strip()
            else:
                for q, c, d in scan(s):
                    if c == '=' and d == 0 and s[q - 1] not in '=!<>' and s[q + 1:q + 2] != '=' or c == '=' and d == 0 and s[q - 2:q] in ('<<', '>>'):
                        a = q - 1; op = s[q - 1]
                        if op in '+-*/%&|^': extra = (op, s[:q - 1].strip())
                        elif s[q - 2:q] in ('<<', '>>'): extra = (s[q - 2:q], s[:q - 2].strip())
                        expr = s[q + 1:].strip(); left = extra[1] if extra else s[:q].strip()
                        out.extend((ind, p) for p in look(left, line, fn, pr)); break
                else: expr = s
            chain.pop(ind, None); out.extend((ind, p) for p in look(expr or '', line, fn, pr, extra)); out.append((ind, s)); i += 1
    for line, ind, text in stmts:
        for k in [k for k in chain if k > ind]: del chain[k]
        while cases and cases[-1] >= ind: cases.pop()
        if cases and ind == cases[-1] + 1:
            k = colon(text); out.append((ind, text[:k + 1]))
            if text[k + 1:].strip(): put(ind + 1, text[k + 1:].strip(), line)
            continue
        put(ind, text, line)
    return out


def main():
    names = [a for a in sys.argv[1:] if not a.startswith('-')]; jobs = json.load(open(os.path.join(HERE, 'core_ops.json'))); bad = 0; godot = os.environ.get('GODOT', 'godot')
    for name in names or jobs:
        job = jobs[name]; files = list(dict.fromkeys([s.split(':')[0] for s in job['start']] + job.get('files', []))); F = {}; text = {}
        for f in files: text[f] = open(os.path.join(ROOT, f)).read(); F[f] = functions(text[f])
        have = {}
        for f in files:
            for fn in F[f]: have.setdefault(fn[0], []).append(f)
        todo = [s.split(':')[1] for s in job['start']]; mine = set()
        while todo:
            n = todo.pop()
            if n in mine or n in job.get('skip', []) or n not in have: continue
            mine.add(n)
            for f in have[n]:
                for fn in F[f]:
                    if fn[0] == n: todo += [c for _, _, s in fn[4] for c in re.findall(r'\b(\w+)\b(?=\s*\(|\.bind)|(?<![\w.])(_\w+)\b', s) for c in c if c and c in have]
        pr = {}; tmp = tempfile.mkdtemp(); plan = []
        for f in files:
            p = pr[f] = Probe(); lines = text[f].split('\n'); new = []; i = 0; used = {fn[1]: fn for fn in F[f] if fn[0] in mine}
            if '--fault' in sys.argv and used and not plan: fn = next(iter(used.values())); fn[4][:0] = [(fn[1], fn[2] + 1, 'var fault_ = null'), (fn[1], fn[2] + 1, 'if fault_ != null: pass')]
            if not used: continue
            while i < len(lines):
                if i in used:
                    fn = used[i]; h = fn[3]; k = h.index('(') + colon(h[h.index('('):]); new.append(h[:k + 1]); new += ['\t' * ind + s for ind, s in rewrite(fn[4], p, fn[0])]; i = fn[5]
                else: new.append('' if re.match(r'class_name\b', lines[i]) else lines[i]); i += 1
            src = os.path.join(tmp, os.path.basename(f) + '.txt'); open(src, 'w').write('\n'.join(new)); plan.append([f, src])
        json.dump(plan, open(tmp + '/plan.json', 'w'))
        r = subprocess.run([godot, '--headless', '--path', ROOT, '--script', 'res://tools/core_ops.gd', '--', tmp + '/plan.json'], capture_output=True, text=True, cwd=ROOT, timeout=300)
        types = {f: {} for f in files}; f = None; other = []
        for l in r.stdout.split('\n'):
            if l.startswith('FILE '): f = l[5:].strip()
            m = re.search(r'Cannot assign a value of type "?(.+?)"? (?:to variable "__p(\d+)"|as "Signal")', l)
            if m and m[2] and l.startswith('LOG'): types[f][int(m[2])] = m[1]
            elif l.startswith('LOG') and not m: other.append((f, l))
        n = 0; looked = 0
        for f in files:
            p = pr[f]; seen = set()
            for line, fn, op, a, b in p.ops:
                looked += 1; ta = types[f].get(a, 'Variant'); tb = types[f].get(b, 'Variant') if b is not None else None
                known = lambda t: t is None or t.split('[')[0] in KNOWN
                why = None
                if not known(ta) or not known(tb): why = '%s %s %s' % ((op, ta, '') if b is None else (ta, op, tb))
                elif op in '/%' and ta == 'int' and tb == 'int' and op: why = 'int %s int' % op
                if why and (line, a, b) not in seen:
                    seen.add((line, a, b)); n += 1
                    if 'many' not in job or '--list' in sys.argv: print('%s  %s:%d %s()  %s      %s' % (name, f, line + 1, fn, why, (p.at[a][0] + (' %s %s' % (op, p.at[b][0]) if b is not None else ''))[:110]))
            if '--list' in sys.argv:
                for fn, line, s in p.odd: print('   not read: %s:%d %s()  %s' % (f, line + 1, fn, s[:120]))
        for f, l in other: print('   ! %s %s' % (f, l[:260]))
        print('%s: %d functions, %d operators, %d that two cores can trip over%s' % (name, len(mine), looked, n, '' if r.returncode == 0 else '  (Godot ended with %d)' % r.returncode)); most = int(re.match(r'\d+', job['many'])[0]) if 'many' in job else 0; bad += max(n - most, 0) + len(other) + (looked == 0)
    sys.exit(1 if bad else 0)


main()
