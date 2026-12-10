"""Summaries of the revision experiments (results/*.csv, BehaviorSpace table format)."""
import csv, statistics as st, sys
from collections import defaultdict
from pathlib import Path

RES = Path(__file__).resolve().parent.parent / "results"
ORIG = Path.home() / "Developer/Netlogo/Flock/Sim1/reports"   # published runs (spreadsheet format)
GEOMS = ["baseline", "straight", "straight-neck", "shallow", "shallow-neck", "steep", "steep-neck"]

def load(name):
    rows = list(csv.reader(open(RES / f"{name}.csv")))[6:]
    h = rows[0]
    return [{k: v for k, v in zip(h, r)} for r in rows[1:]]

def num(r, k): return float(r[k])

def q(xs):
    xs = sorted(xs); n = len(xs)
    return st.median(xs), xs[n // 4], xs[(3 * n) // 4]

def fmt(xs, p=0):
    m, a, b = q(xs); return f"{m:.{p}f} [{a:.{p}f}-{b:.{p}f}]"

def original_captures(geom):
    f = ORIG / f"{geom.replace('-', '_')}.csv"
    for row in csv.reader(open(f)):
        if row and row[0] == "[final]":
            return [float(x) for x in row[2::2]]   # columns alternate [step], killed-count

def configurations():
    d = load("configurations-diagnostics"); g = defaultdict(list)
    for r in d: g[r["geometry"]].append(r)
    print("\n== Configurations (100 runs each; median [IQR]) ==")
    print(f"{'geometry':14}{'captured':>16}{'published':>16}{'crossings':>14}{'cap-clean':>14}{'cap-crossed':>13}{'esc-clean':>14}{'esc-crossed':>14}{'%runs cross':>12}{'exc@cap':>9}{'maxocc':>8}")
    for k in GEOMS:
        v = g[k]; kc = sum(num(r, "killed-count") for r in v)
        orig = original_captures(k)
        print(f"{k:14}{fmt([num(r,'killed-count') for r in v]):>16}{fmt(orig):>16}"
              f"{fmt([num(r,'wall-crossings') for r in v]):>14}{fmt([num(r,'captured-clean') for r in v]):>14}"
              f"{fmt([num(r,'captured-crossed') for r in v]):>13}{fmt([num(r,'exited-clean') for r in v]):>14}"
              f"{fmt([num(r,'exited-crossed') for r in v]):>14}"
              f"{100*sum(num(r,'wall-crossings')>0 for r in v)/len(v):>11.0f}%"
              f"{sum(num(r,'capture-excitement-sum') for r in v)/kc if kc else float('nan'):>9.2f}"
              f"{max(num(r,'max-occupancy') for r in v):>8.0f}")
    # share of all losses that crossed a wall
    print("\nlosses via wall crossing (pooled):")
    for k in GEOMS[1:]:
        v = g[k]; ec = sum(num(r,'exited-crossed') for r in v); el = sum(num(r,'exited-clean') for r in v)
        cc = sum(num(r,'captured-crossed') for r in v); ct = sum(num(r,'killed-count') for r in v)
        print(f"  {k:14} escaped after crossing {100*ec/(ec+el):5.1f}% of escapes | captured after crossing {100*cc/ct:4.1f}% of captures")

def sweep():
    d = load("permeability-sweep"); g = defaultdict(list)
    for r in d: g[(r["geometry"], float(r["wall-turn"]), float(r["wall-radius-factor"]))].append(r)
    print("\n== Permeability sweep (25 runs each; median [IQR]) ==")
    for geom in ["straight", "shallow", "steep"]:
        print(f"\n{geom}:  rows = wall-turn, cols = sensing range (patches) -> captured | crossings")
        print(f"{'':8}" + "".join(f"{f*15:>32.2f}" for f in [0.15, 0.3, 0.5]))
        for wt in [10, 20, 35]:
            cells = []
            for f in [0.15, 0.3, 0.5]:
                v = g[(geom, float(wt), f)]
                cells.append(f"{fmt([num(r,'killed-count') for r in v])} | {fmt([num(r,'wall-crossings') for r in v])}")
            print(f"{wt:>6}° " + "".join(f"{c:>32}" for c in cells))


# --- rank tests without scipy (normal approximation with tie correction) ---
import math
from collections import Counter

def _ranks(xs):
    order = sorted(range(len(xs)), key=lambda i: xs[i]); r = [0.0] * len(xs); i = 0
    while i < len(xs):
        j = i
        while j + 1 < len(xs) and xs[order[j + 1]] == xs[order[i]]: j += 1
        for k in range(i, j + 1): r[order[k]] = (i + j) / 2 + 1
        i = j + 1
    return r

def mannwhitney(a, b):
    n1, n2 = len(a), len(b); r = _ranks(list(a) + list(b))
    u = sum(r[:n1]) - n1 * (n1 + 1) / 2; n = n1 + n2
    t = sum(c**3 - c for c in Counter(list(a) + list(b)).values())
    sd = math.sqrt(n1 * n2 / 12 * ((n + 1) - t / (n * (n - 1))))
    z = (abs(u - n1 * n2 / 2) - 0.5) / sd
    return u, min(1.0, math.erfc(max(z, 0) / math.sqrt(2)))

def kruskal(*groups):
    allx = [x for g in groups for x in g]; r = _ranks(allx); n = len(allx); i = 0; h = 0
    for g in groups:
        rs = sum(r[i:i + len(g)]); h += rs * rs / len(g); i += len(g)
    h = 12 / (n * (n + 1)) * h - 3 * (n + 1)
    t = sum(c**3 - c for c in Counter(allx).values()); h /= 1 - t / (n**3 - n)
    df = len(groups) - 1
    # chi-square survival via regularized gamma (series), adequate for reporting
    x, k = h / 2, df / 2; s = term = 1 / k; m = 1
    while term > 1e-15 * s and m < 10000: term *= x / (k + m); s += term; m += 1
    p = 1 - math.exp(-x + k * math.log(x) - math.lgamma(k)) * s
    return h, df, max(p, 0.0)

def reproduction():
    d = load("configurations-diagnostics"); g = defaultdict(list)
    for r in d: g[r["geometry"]].append(num(r, "killed-count"))
    print("\n== New runs vs published runs (captures, Mann-Whitney two-sided) ==")
    for k in GEOMS:
        o = original_captures(k); u, p = mannwhitney(g[k], o)
        print(f"  {k:14} median {st.median(g[k]):5.0f} vs {st.median(o):5.0f}   p = {p:.3f}")
    h, df, p = kruskal(*[g[k] for k in GEOMS])
    print(f"  Kruskal-Wallis on new runs: chi2 = {h:.1f}, df = {df}, p = {p:.2g}  (published: 299.5)")
    h, df, p = kruskal(*[original_captures(k) for k in GEOMS])
    print(f"  Kruskal-Wallis recomputed on published runs: chi2 = {h:.1f}  (check vs paper's 299.5)")

def population():
    """Herd-size sensitivity, pooling the original run (N=250/500/1000) with the rerun that added N=50."""
    rows = load("population-sensitivity_N250-1000") + load("population-sensitivity")
    g = defaultdict(list); t = defaultdict(list)
    for r in rows:
        k = (r["geometry"], int(float(r["population"])))
        g[k].append(num(r, "killed-count") / float(r["population"])); t[k].append(num(r, "ticks"))
    Ns = sorted({n for _, n in g})
    print("\n== Herd size (pooled; capture rate median [IQR]) ==")
    for geom in ["straight", "steep"]:
        h, df, p = kruskal(*[g[(geom, n)] for n in Ns])
        print(f"{geom}: Kruskal-Wallis chi2 = {h:.2f}, df = {df}, p = {p:.3g}")
        for n in Ns:
            print(f"   N={n:4} (n={len(g[(geom,n)])}): {fmt(g[(geom,n)],2)}  failures {sum(x < 0.05 for x in g[(geom,n)])}  ticks {fmt(t[(geom,n)])}")
    for n in Ns:
        print(f"   steep - straight at N={n}: {st.median(g[('steep',n)]) - st.median(g[('straight',n)]):+.2f}  p = {mannwhitney(g[('steep',n)], g[('straight',n)])[1]:.2g}")

if __name__ == "__main__":
    for part in (sys.argv[1:] or ["reproduction", "configurations", "sweep"]):
        globals()[part]()
