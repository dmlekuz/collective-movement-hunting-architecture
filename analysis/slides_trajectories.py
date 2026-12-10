"""Presentation slides (4:3) for the JCAA trap model: how walls order the movement of the herd.
Runs: model copy with an injected BehaviorSpace experiment logging every deer's position every tick (seed 12345,
published parameters; geometries baseline / straight / shallow / steep). Paper model NOT modified.
Input: TRAJ (BehaviorSpace table). Output: analysis/slides/*.png (300 dpi) + slides/trap_trajectories.pptx
"""
import csv, os, sys, numpy as np, matplotlib
matplotlib.use("Agg"); import matplotlib.pyplot as plt
from matplotlib.collections import LineCollection
from matplotlib.lines import Line2D
from scipy.ndimage import gaussian_filter
from pptx import Presentation
from pptx.util import Inches

TRAJ = sys.argv[1]; O = os.path.join(os.path.dirname(__file__), "slides"); os.makedirs(O, exist_ok=True)
from matplotlib.colors import LinearSegmentedColormap
ORDER = LinearSegmentedColormap.from_list("order", ["#B5651D", "#9A8F72", "#2E7D7A"])   # left ochre -> right teal, no white middle
PAPER, INK, RUST, GREY, GOLD = "#F6F0E2", "#1a1a1a", "#A8441F", "#9C9282", "#E3B341"
NAMES = {"baseline": "no walls", "straight": "wide trap (straight walls)", "shallow": "shallow funnel", "steep": "narrow trap (steep funnel)"}
DEPTH = {"straight": 0, "shallow": 75, "steep": 125}; KILL = (0.0, -61.5); KR = 10

rows = list(csv.reader(open(TRAJ)))[7:]
runs = {}; KILLED = {}
for r in rows:
    KILLED[r[9]] = int(r[17])
    g = r[9]; pos = {}
    for tok in r[18].strip("[]").split():
        w, x, y = tok.split(":"); pos[int(w)] = (float(x), float(y))
    runs.setdefault(g, []).append((int(r[16]), pos))
def tracks(g):
    T = {}
    for t, pos in runs[g]:
        for w, p in pos.items(): T.setdefault(w, []).append(p)
    out = {}
    for w, pts in T.items():
        a = np.array(pts); end = a[-1]
        caught = np.hypot(end[0] - KILL[0], end[1] - KILL[1]) <= KR + 2.5
        out[w] = (a, caught)
    return out
TR = {g: tracks(g) for g in runs}

def walls(ax, g, lw=2.6):
    if g == "baseline": return
    d = DEPTH[g]
    for s in (-1, 1): ax.plot([s * 10, s * 100], [-50, -50 + d], color=INK, lw=lw, solid_capstyle="round", zorder=6)
def capture(ax):
    ax.add_patch(plt.Circle(KILL, KR, color=RUST, alpha=0.35, lw=0, zorder=5))
def panel(ax, g, mode):
    ax.set_facecolor(PAPER); ax.set_xlim(-100, 100); ax.set_ylim(-100, 100); ax.set_aspect("equal"); ax.set_xticks([]); ax.set_yticks([])
    for s in ax.spines.values(): s.set_visible(False)
    tr = TR[g]; segs, cols = [], []
    if mode == "fate":
        for w, (a, c) in sorted(tr.items(), key=lambda kv: kv[1][1]):
            segs.append(a); cols.append(RUST if c else GREY)
        ax.add_collection(LineCollection(segs, colors=cols, linewidths=0.45, alpha=0.5, zorder=3))
    elif mode == "order":                                                     # colour = starting left-right position
        xs = np.array([a[0, 0] for a, _ in tr.values()]); lo, hi = np.percentile(xs, [2, 98])
        for (a, c) in tr.values():
            segs.append(a); cols.append(ORDER(np.clip((a[0, 0] - lo) / (hi - lo), 0, 1)))
        ax.add_collection(LineCollection(segs, colors=cols, linewidths=0.5, alpha=0.65, zorder=3))
    elif mode == "density":
        H = np.zeros((200, 200))
        for a, _ in tr.values():
            i = np.clip(((a[:, 1] + 100)).astype(int), 0, 199); j = np.clip(((a[:, 0] + 100)).astype(int), 0, 199); H[i, j] += 1
        H = gaussian_filter(H, 1.2); L = np.log1p(H); L /= L.max()
        rgba = np.zeros((200, 200, 4)); rgba[..., :3] = matplotlib.colors.to_rgb("#6B3F22"); rgba[..., 3] = L ** 0.8
        ax.imshow(rgba, extent=[-100, 100, -100, 100], origin="lower", zorder=3)
    capture(ax); walls(ax, g)
    n = len(tr); k = KILLED[g]
    ax.set_title(NAMES[g], fontsize=12, color="#3b2a1d", loc="left", pad=6)
    ax.text(-96, -96, f"caught {k} / {n}", fontsize=9, color=INK, va="bottom")

def slide(geoms, mode, name, title, legend):
    fig, axs = plt.subplots(1, len(geoms), figsize=(10, 7.5), facecolor=PAPER)
    if len(geoms) == 2: plt.subplots_adjust(left=0.02, right=0.98, top=0.86, bottom=0.10, wspace=0.04)
    else: plt.subplots_adjust(left=0.01, right=0.99, top=0.80, bottom=0.22, wspace=0.03)
    for ax, g in zip(np.atleast_1d(axs), geoms): panel(ax, g, mode)
    fig.text(0.02, 0.93, title, fontsize=17, weight="bold", color="#3b2a1d", va="top")
    fig.legend(handles=legend, loc="lower center", ncol=len(legend), frameon=False, fontsize=9.5, bbox_to_anchor=(0.5, 0.03 if len(geoms) == 2 else 0.12))
    p = os.path.join(O, f"{name}.png"); fig.savefig(p, dpi=300, facecolor=PAPER); plt.close(fig); return p

drv = [Line2D([], [], color=INK, lw=2.6, label="walls"), Line2D([], [], marker="o", ls="", mfc=RUST, alpha=0.5, mec="none", ms=10, label="capture zone")]
files = [
    slide(["baseline", "straight", "steep"], "fate", "01_fate", "Walls order the movement of the herd",
          [Line2D([], [], color=RUST, lw=2, label="caught"), Line2D([], [], color=GREY, lw=2, label="escaped")] + drv),
    slide(["straight", "steep"], "fate", "02_wide_vs_narrow", "Wide and narrow traps: trajectories",
          [Line2D([], [], color=RUST, lw=2, label="caught"), Line2D([], [], color=GREY, lw=2, label="escaped")] + drv),
    slide(["straight", "steep"], "order", "03_order", "Animals keep their place in the herd",
          [Line2D([], [], color=ORDER(0.0), lw=2, label="started on the left"), Line2D([], [], color=ORDER(1.0), lw=2, label="started on the right")] + drv),
    slide(["baseline", "straight", "steep"], "density", "04_density", "Where the herd moves",
          [matplotlib.patches.Patch(color="#6B3F22", alpha=0.8, label="more animal passages")] + drv),
]
prs = Presentation(); prs.slide_width, prs.slide_height = Inches(10), Inches(7.5)
for f in files: prs.slides.add_slide(prs.slide_layouts[6]).shapes.add_picture(f, 0, 0, width=prs.slide_width, height=prs.slide_height)
prs.save(os.path.join(O, "trap_trajectories.pptx"))
print({g: (len(TR[g]), sum(c for _, c in TR[g].values())) for g in TR})
