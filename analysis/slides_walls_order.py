"""Slides in the style of the paper figures (Fig 2 / steep_neck E): thin black trajectories on white, dotted grey
walls, light-grey capture zone. Data: 12 runs per geometry (random seeds and start positions, published parameters),
positions every 2 ticks, from a model copy with an injected BehaviorSpace experiment (paper model not modified).
Wide = straight-neck, intermediate = shallow-neck, narrow = steep-neck.
Usage: python slides_walls_order.py traj_multi.csv -> analysis/slides/walls_order_*.png + walls_order.pptx
"""
import csv, os, sys, numpy as np, matplotlib
matplotlib.use("Agg"); import matplotlib.pyplot as plt
from matplotlib.collections import LineCollection
from pptx import Presentation
from pptx.util import Inches

TRAJ = sys.argv[1]; O = os.path.join(os.path.dirname(__file__), "slides"); os.makedirs(O, exist_ok=True)
DEPTH = {"straight-neck": 0, "shallow-neck": 75, "steep-neck": 125}; NECK = 25
LAB = {"straight-neck": "wide trap", "shallow-neck": "intermediate", "steep-neck": "narrow trap"}
KILL = (0.0, -50 - NECK - 11.5)
runs = {}; killed = {}
for r in list(csv.reader(open(TRAJ)))[7:]:
    run, g = int(r[0]), r[9]; killed[(g, run)] = int(r[17])
    T = runs.setdefault(g, {}).setdefault(run, {})
    for tok in r[18].strip("[]").split():
        w, x, y = tok.split(":"); T.setdefault(int(w), []).append((float(x), float(y)))

def central(g):                                                           # the run whose herd starts closest to the centre
    return min(runs[g], key=lambda r: abs(np.mean([p[0][0] for p in runs[g][r].values()])))
def walls(ax, g):
    d = DEPTH[g]
    for s in (-1, 1):
        for (x1, y1, x2, y2) in ((s * 10, -50, s * 100, -50 + d), (s * 10, -50, s * 10, -50 - NECK)):
            n = int(np.hypot(x2 - x1, y2 - y1) / 1.2); ax.scatter(np.linspace(x1, x2, n), np.linspace(y1, y2, n), s=1.6, c="#555555", marker="s", lw=0, zorder=4)
def panel(ax, g, nruns, lw, alpha):
    ax.set_xlim(-100, 100); ax.set_ylim(-100, 100); ax.set_aspect("equal"); ax.set_xticks([]); ax.set_yticks([])
    for s in ax.spines.values(): s.set_color("#999999"); s.set_linewidth(0.6)
    ax.add_patch(plt.Circle(KILL, 10, color="#EEEEEE", zorder=2))
    rs = sorted(runs[g])[:nruns] if nruns > 1 else [central(g)]
    segs = []
    for r in rs:
        for p in runs[g][r].values():
            a = np.array(p)
            if len(a) < 2: continue
            cut = np.where(np.hypot(*np.diff(a, axis=0).T) > 8)[0] + 1          # split at wrap-around / respawn jumps
            segs += [b for b in np.split(a, cut) if len(b) > 1]
    ax.add_collection(LineCollection(segs, colors="black", linewidths=lw, alpha=alpha, zorder=3)); walls(ax, g)
    k = sum(killed[(g, r)] for r in rs); n = 500 * len(rs)
    ax.set_title(f"{LAB[g]}   ({100 * k / n:.0f} % caught)", fontsize=12, loc="left")
def slide(geoms, nruns, name, title, lw=0.35, alpha=0.35):
    fig, axs = plt.subplots(1, len(geoms), figsize=(10, 7.5), facecolor="white")
    plt.subplots_adjust(left=0.02, right=0.98, top=0.82 if len(geoms) == 2 else 0.70, bottom=0.08 if len(geoms) == 2 else 0.25, wspace=0.05)
    for ax, g in zip(axs, geoms): panel(ax, g, nruns, lw, alpha)
    fig.text(0.02, 0.95, title, fontsize=17, weight="bold", va="top")
    p = os.path.join(O, f"walls_order_{name}.png"); fig.savefig(p, dpi=300); plt.close(fig); return p
files = [slide(["straight-neck", "steep-neck"], 1, "1run", "Walls order the movement of the herd (one drive)", lw=0.45, alpha=0.7),
         slide(["straight-neck", "steep-neck"], 12, "12runs", "Wide and narrow traps: 12 drives", lw=0.2, alpha=0.12),
         slide(["straight-neck", "shallow-neck", "steep-neck"], 12, "3geoms", "From wide to narrow", lw=0.15, alpha=0.1)]
prs = Presentation(); prs.slide_width, prs.slide_height = Inches(10), Inches(7.5)
for f in files: prs.slides.add_slide(prs.slide_layouts[6]).shapes.add_picture(f, 0, 0, width=prs.slide_width, height=prs.slide_height)
prs.save(os.path.join(O, "walls_order.pptx")); print({g: [killed[(g, r)] for r in sorted(runs[g])] for g in runs})
