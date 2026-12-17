"""あいぞめ広げの決まり（App/Sources/Rules.swift と同じ）。
布はマスの並び。'0'〜'4' は下染めの色、'x' は絞り（縛った所。染まらない）。
左上（0 番）から染みが始まり、壺を選ぶと染み全体がその色になり、となりの同じ色のマスへ広がる。
同じ色を続けて選ぶと、染みが 1 段濃くなる（3 段まで）。媒染は、染みの外の色を 1 つずつずらす（手数は使わない）。"""

MAX_DEPTH = 3

class Cloth:
    def __init__(self, cols, rows, grid, ncolors, limit, mordants, solution=""):
        self.cols, self.rows, self.grid = cols, rows, grid
        self.ncolors, self.limit, self.mordants, self.solution = ncolors, limit, mordants, solution
        self.n = cols * rows
        self.nbr = []
        for i in range(self.n):
            r, c = divmod(i, cols)
            l = []
            if r > 0: l.append(i - cols)
            if c > 0: l.append(i - 1)
            if c < cols - 1: l.append(i + 1)
            if r < rows - 1: l.append(i + cols)
            self.nbr.append(l)
        self.bound = [ch == 'x' for ch in grid]
        self.dyeable = sum(1 for b in self.bound if not b)

class State:
    __slots__ = ("color", "stain", "depth", "cur", "moves", "mordants_used", "count")
    def copy(self):
        s = State()
        s.color = self.color[:]; s.stain = self.stain[:]; s.depth = self.depth[:]
        s.cur = self.cur; s.moves = self.moves; s.mordants_used = self.mordants_used; s.count = self.count
        return s

def start(cl):
    s = State()
    s.color = [(-1 if ch == 'x' else int(ch)) for ch in cl.grid]
    s.stain = [False] * cl.n
    s.depth = [0] * cl.n
    s.cur = s.color[0]
    s.moves = 0
    s.mordants_used = 0
    s.stain[0] = True; s.depth[0] = 1; s.count = 1
    absorb(cl, s)
    return s

def absorb(cl, s):
    """染みのとなりで、いまの色と同じマスを広げる（つながる限り）。新しく染まったマスを広がった順に返す"""
    frontier = [i for i in range(cl.n) if s.stain[i]]
    new = []
    while frontier:
        nxt = []
        for i in frontier:
            for j in cl.nbr[i]:
                if not s.stain[j] and s.color[j] == s.cur:
                    s.stain[j] = True; s.depth[j] = 1; s.count += 1
                    new.append(j); nxt.append(j)
        frontier = nxt
    return new

def finished(cl, s):
    return s.count == cl.dyeable

def over(cl, s):
    return finished(cl, s) or s.moves >= cl.limit

def dye(cl, s, d):
    """壺 d を選ぶ（1 手）"""
    s.moves += 1
    if d == s.cur:
        for i in range(cl.n):
            if s.stain[i]: s.depth[i] = min(MAX_DEPTH, s.depth[i] + 1)
        return []
    s.cur = d
    for i in range(cl.n):
        if s.stain[i]: s.color[i] = d
    return absorb(cl, s)

def mordant(cl, s):
    """媒染（手数は使わない。1 枚に mordants 回まで）"""
    s.mordants_used += 1
    for i in range(cl.n):
        if not s.stain[i] and s.color[i] >= 0:
            s.color[i] = (s.color[i] + 1) % cl.ncolors
    return absorb(cl, s)

def apply(cl, s, m):
    if m == 'm': return mordant(cl, s)
    return dye(cl, s, int(m))

def can_mordant(cl, s):
    return s.mordants_used < cl.mordants and not over(cl, s)

def match(cl, s, target):
    ok = sum(1 for i in range(cl.n) if not cl.bound[i] and s.depth[i] == target[i])
    return ok / cl.dyeable

def stars(cl, s, target):
    if not finished(cl, s) or s.moves > cl.limit: return 0
    st = 1
    if match(cl, s, target) >= 0.8: st += 1
    if cl.limit - s.moves >= 2: st += 1
    return st

def play(cl, moves):
    s = start(cl)
    for m in moves:
        if over(cl, s): break
        if m == 'm' and not can_mordant(cl, s): continue
        apply(cl, s, m)
    return s

def target(cl):
    """お手本の濃さ＝解き手の手順で染めたときの濃さ"""
    return play(cl, cl.solution).depth

# 人のまね
def naive_moves(cl):
    """いま隣にいちばん多い色を選ぶだけの人（同じなら小さい番号）。濃くしない・媒染しない"""
    s = start(cl); out = ""
    while not over(cl, s):
        best, bd = -1, None
        for d in range(cl.ncolors):
            if d == s.cur: continue
            t = s.copy(); dye(cl, t, d)
            if t.count > best: best, bd = t.count, d
        dye(cl, s, bd); out += str(bd)
    return out

def options(cl, s):
    o = [str(d) for d in range(cl.ncolors) if d != s.cur]
    if can_mordant(cl, s): o.append('m')
    return o

def reader_moves(cl):
    """2 手先まで読む人（媒染も考える）。濃くしない"""
    s = start(cl); out = ""
    while not over(cl, s):
        best = None
        for a in options(cl, s):
            t = s.copy(); apply(cl, t, a)
            imm = t.count
            two = imm
            if not finished(cl, t) and not over(cl, t):
                for b in options(cl, t):
                    u = t.copy(); apply(cl, u, b)
                    two = max(two, u.count)
            key = (two, imm, 0 if a != 'm' else -1)
            if best is None or key > best[0]: best = (key, a)
        a = best[1]
        apply(cl, s, a); out += a
    return out
