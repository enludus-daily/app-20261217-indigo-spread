"""ビーム探索で、少ない手数で染めきる手順を探す（濃くする手は入れない）"""
from rules import start, apply, options, finished, State

def remaining_colors(cl, s):
    return len({s.color[i] for i in range(cl.n) if not s.stain[i] and s.color[i] >= 0})

def solve(cl, width=250, max_depth=60):
    s0 = start(cl)
    beam = [(s0, "")]
    for _ in range(max_depth):
        cand = []
        seen = set()
        for s, path in beam:
            for a in options(cl, s):
                if a == 'm' and path.endswith('m'): continue
                t = s.copy(); apply(cl, t, a)
                key = (tuple(t.stain), t.cur, t.mordants_used, tuple(t.color) if a == 'm' or 'm' in path else None)
                if key in seen: continue
                seen.add(key)
                p = path + a
                if finished(cl, t):
                    return p
                cand.append((t, p))
        # 評価：染めたマスが多いほど・残りの色が少ないほど良い
        cand.sort(key=lambda x: (-(x[0].count - 3 * remaining_colors(cl, x[0])), x[0].moves))
        beam = cand[:width]
    return None

def dye_moves(path):
    return sum(1 for m in path if m != 'm')
