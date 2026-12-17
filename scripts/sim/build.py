"""30 枚と日替わり 60 枚の布を作り、App/Sources/StageData.swift と scripts/sim/expected.json を書く。
python3 scripts/sim/build.py"""
import json, random, pathlib, sys
from rules import Cloth, play, start, apply, finished, stars, target, naive_moves, reader_moves, match, over
from solve import solve, dye_moves

root = pathlib.Path(__file__).resolve().parents[2]

# 段ごとの形：(cols, rows, 色の数, 絞りの割合, 媒染の回数, 濃くする回数)
def spec(i):
    if i == 1: return (8, 10, 4, 0.0, 0, 0)
    if i == 2: return (8, 10, 4, 0.0, 0, 1)
    if i <= 4: return (9, 11, 4, 0.05, 0, 1)
    if i <= 7: return (9, 11, 4, 0.06, 1, 1)
    if i <= 10: return (10, 12, 5, 0.06, 1, 1)
    if i <= 20: return (10, 12, 5, 0.07, 1, 2)
    return (11, 13, 5, 0.08, 2, 2)

def daily_spec(k):
    return (10, 12, 5, 0.06, 1, 1 + k % 2)

# 「いちばん多い色を選ぶだけの人」が手数を超える布（x）。3〜5 割。1・2 枚目は超えない
# X は「2 手先まで読む人」も超える布（1 割前後）
PATTERN = "..x.x.x..x.xx.x.X..x.xX.x.x.X."
DAILY_PATTERN = ("..x.x" * 5 + "..X.x") * 6

def connected(cols, rows, grid):
    n = cols * rows
    if grid[0] == 'x': return False
    seen = {0}; st = [0]
    while st:
        i = st.pop(); r, c = divmod(i, cols)
        for j in ([i - cols] if r > 0 else []) + ([i - 1] if c > 0 else []) + ([i + 1] if c < cols - 1 else []) + ([i + cols] if r < rows - 1 else []):
            if j not in seen and grid[j] != 'x':
                seen.add(j); st.append(j)
    return len(seen) == sum(1 for ch in grid if ch != 'x')

def make_grid(rng, cols, rows, ncolors, bound):
    n = cols * rows
    # 下染め：小さなかたまりができるよう、となりの色を少し引き継ぐ
    g = []
    for i in range(n):
        r, c = divmod(i, cols)
        if c > 0 and rng.random() < 0.22: g.append(g[i - 1])
        elif r > 0 and rng.random() < 0.22: g.append(g[i - cols])
        else: g.append(str(rng.randrange(ncolors)))
    # 絞り：糸で縛った小さな輪・線
    want = int(n * bound)
    tries = 0
    while want > 0 and tries < 400:
        tries += 1
        r, c = rng.randrange(1, rows - 1), rng.randrange(1, cols - 1)
        shape = rng.choice([[(0, 0), (0, 1)], [(0, 0), (1, 0)], [(0, 0)], [(0, 0), (1, 1)], [(0, 0), (0, 1), (0, 2)]])
        cells = [(r + dr, c + dc) for dr, dc in shape if r + dr < rows and c + dc < cols]
        old = g[:]
        for rr, cc in cells: g[rr * cols + cc] = 'x'
        if (r < 2 and c < 2) or not connected(cols, rows, g):
            g = old; continue
        want -= len(cells)
    return "".join(g)

def insert_deepens(cl, path, k):
    """濃くする手を、染みが布の 2〜5 割になったところに入れる"""
    if k == 0: return path
    s = start(cl); spots = []
    for idx, m in enumerate(path):
        apply(cl, s, m)
        frac = s.count / cl.dyeable
        spots.append((idx + 1, frac))
    goals = [0.38] if k == 1 else [0.18, 0.45]
    out = list(path); offs = 0
    for gl in goals:
        pos = min(spots, key=lambda x: abs(x[1] - gl))[0]
        while out[pos + offs - 1] == 'm' and pos > 1: pos -= 1
        prev = out[pos + offs - 1]
        out.insert(pos + offs, prev)  # 同じ色をもう一度＝濃くする
        offs += 1
    return "".join(out)

def make(i, seed, spec_, want_fail, first=False):
    cols, rows, nc, bound, mord, deep = spec_
    rng = random.Random(seed)
    grid = make_grid(rng, cols, rows, nc, bound)
    tmp = Cloth(cols, rows, grid, nc, 999, mord)
    sol = solve(tmp)
    if sol is None: return None
    if mord and 'm' not in sol: return None  # 媒染が役に立つ布だけ
    sol = insert_deepens(tmp, sol, deep)
    L = dye_moves(sol)
    for slack in ([2, 3] if first else [0, 1, 2]):
        cl = Cloth(cols, rows, grid, nc, L + 2 + slack, mord, sol)
        tg = target(cl)
        s = play(cl, sol)
        if stars(cl, s, tg) != 3: return None
        nv = naive_moves(cl); ns = stars(cl, play(cl, nv), tg)
        rd = reader_moves(cl); rs = stars(cl, play(cl, rd), tg)
        if (ns == 0) == (want_fail != '.') and (rs == 0) == (want_fail == 'X'):
            return dict(cols=cols, rows=rows, grid=grid, colors=nc, limit=cl.limit, mordants=mord, solution=sol,
                        naive=nv, naiveStars=ns, reader=rd, readerStars=rs)
    return None

def build(count, specf, pattern, base):
    out = []
    for i in range(1, count + 1):
        seed = base + i * 1000
        while True:
            st = make(i, seed, specf(i), pattern[i - 1], first=(base == 0 and i <= 2))
            if st: break
            seed += 1
        out.append(st)
        print(i, seed, st['limit'], len(st['solution']), st['naiveStars'], st['readerStars'], file=sys.stderr)
    return out

stages = build(30, spec, PATTERN, 0)
daily = build(60, daily_spec, DAILY_PATTERN, 777)
json.dump({"stages": stages, "daily": daily}, open(root / "scripts/sim/expected.json", "w"), ensure_ascii=False, indent=1)

def sw(st):
    return f'        Seed(cols: {st["cols"]}, rows: {st["rows"]}, colors: {st["colors"]}, limit: {st["limit"]}, mordants: {st["mordants"]}, grid: "{st["grid"]}", solution: "{st["solution"]}", naiveStars: {st["naiveStars"]}, readerStars: {st["readerStars"]}),'

lines = ["// scripts/sim/build.py が書いた。手で直さない。", "// 布の並び（'0'〜'4' は下染めの色、'x' は絞り）・手数・媒染の回数・解き手の手順・人のまねの星", "", "enum StageData {", "    static let stages: [Seed] = ["]
lines += [sw(s) for s in stages]
lines += ["    ]", "", "    static let daily: [Seed] = ["]
lines += [sw(s) for s in daily]
lines += ["    ]", "}", ""]
(root / "App/Sources/StageData.swift").write_text("\n".join(lines))
nf = sum(1 for s in stages if s['naiveStars'] == 0); rf = sum(1 for s in stages if s['readerStars'] == 0)
dn = sum(1 for s in daily if s['naiveStars'] == 0); dr = sum(1 for s in daily if s['readerStars'] == 0)
print(f"30 枚：まねの人 {nf}/30 が超える・読む人 {rf}/30。日替わり：{dn}/60・{dr}/60", file=sys.stderr)
