"""PSIM waveforms and Simscape / SPS / PSIM comparison plots.

PSIM (and SPS) do not give the magnetizing current directly. With n = 1 and
Nm = Np it is reconstructed exactly from the measured currents:
  on interval  (switch conducting): iLm = iT - iL   (iT = iL/n + iLm)
  off interval (switch blocking):   iLm = iDM       (reset current, Nm = Np)
"""
import os
import numpy as np
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

here = os.path.dirname(os.path.abspath(__file__))
T = 10e-6
CASES = [("Vgmin", 285, 0.421), ("Vgnom", 300, 0.400), ("Vgmax", 315, 0.381)]
STYLE = {"Simscape": dict(color="#1f5fa8", lw=3.0, ls="-"),
         "SPS": dict(color="#2a9d4b", lw=1.8, ls="-"),
         "PSIM": dict(color="#d9541a", lw=1.1, ls="--")}


def load_psim(tag):
    path = os.path.join(here, f"forward_{tag}.txt")
    with open(path) as f:
        names = f.readline().split()
    d = dict(zip(names, np.loadtxt(path, skiprows=1).T))
    t = d["Time"]
    w = t >= t[-1] - 4 * T + 1e-9          # skip the sample just before turn-on
    on = d["I(T)"][w] > 1e-3
    ilm = np.where(on, d["I(T)"][w] - d["I(Lo)"][w], d["I(DM)"][w])
    return {"t": (t[w] - t[-1] + 4 * T) * 1e6, "vT": d["V(T)"][w], "iLm": ilm,
            "iL": d["I(Lo)"][w], "vo": d["Vo"][w]}


def load_csv(prefix, tag):
    path = os.path.join(here, f"{prefix}_wave_{tag}.csv")
    if not os.path.exists(path) or os.path.getsize(path) == 0:
        return None
    m = np.loadtxt(path, delimiter=",")
    m = m[(m[:, 0] > 2e-8) & (m[:, 0] < 4 * T - 1e-9)]   # skip turn-on sampling instants
    return {"t": m[:, 0] * 1e6, "vT": m[:, 1], "iLm": m[:, 2], "iL": m[:, 3], "vo": m[:, 4]}


def load_all(tag):
    out = {"Simscape": load_csv("simulink", tag), "SPS": load_csv("sps", tag), "PSIM": load_psim(tag)}
    return {k: v for k, v in out.items() if v is not None}


ROWS = [("vT", r"$v_T$ (V)"), ("iLm", r"$i_{Lm}$ (A)"), ("iL", r"$i_{Lo}$ (A)"), ("vo", r"$v_o$ (V)")]

# 1) PSIM waveforms, same signals as the Simulink figure (Vg,max)
ps = load_psim("Vgmax")
fig, ax = plt.subplots(4, 1, figsize=(9, 7.2), sharex=True)
for a, (k, lab) in zip(ax, ROWS):
    a.plot(ps["t"], ps[k], lw=1.1, color=STYLE["PSIM"]["color"])
    a.set_ylabel(lab); a.grid(alpha=0.35)
ax[0].set_title(r"Altair PSIM: $V_g$ = 315 V, $\lambda$ = 0.381")
ax[-1].set_xlabel(r"t ($\mu$s)")
fig.tight_layout(); fig.savefig(os.path.join(here, "psim_waveforms.png"), dpi=200); plt.close(fig)

# 2) overlay of all simulators at Vg,max
data = load_all("Vgmax")
fig, ax = plt.subplots(4, 1, figsize=(9, 7.6), sharex=True)
for a, (k, lab) in zip(ax, ROWS):
    for name, d in data.items():
        a.plot(d["t"], d[k], label=name, **STYLE[name])
    a.set_ylabel(lab); a.grid(alpha=0.35)
fig.legend(*ax[0].get_legend_handles_labels(), loc="upper center", ncol=len(data), frameon=False,
           bbox_to_anchor=(0.5, 0.995))
ax[0].set_title(r"$V_g$ = 315 V, $\lambda$ = 0.381", pad=4)
ax[-1].set_xlabel(r"t ($\mu$s)")
fig.tight_layout(rect=(0, 0, 1, 0.965))
fig.savefig(os.path.join(here, "compare_vgmax.png"), dpi=200); plt.close(fig)

# 3) iL and vo at the three operating points, all simulators
fig, ax = plt.subplots(2, 3, figsize=(11, 5.6), sharex=True, sharey="row")
for j, (tag, vg, lam) in enumerate(CASES):
    data = load_all(tag)
    for i, (k, lab) in enumerate([("iL", r"$i_{Lo}$ (A)"), ("vo", r"$v_o$ (V)")]):
        a = ax[i, j]
        for name, d in data.items():
            a.plot(d["t"], d[k], label=name, **STYLE[name])
        a.grid(alpha=0.35)
        if j == 0:
            a.set_ylabel(lab)
        rng = data["PSIM"][k].max() - data["PSIM"][k].min()
        a.set_title((r"$\Delta i_{Lo}$ = %.3f A" if k == "iL" else r"$\Delta v_o$ = %.2f V") % rng,
                    fontsize=9, pad=3)
    ax[0, j].set_title(r"$V_g$ = %d V, $\lambda$ = %.3f" "\n" r"$\Delta i_{Lo}$ = %.3f A"
                       % (vg, lam, data["PSIM"]["iL"].max() - data["PSIM"]["iL"].min()), fontsize=10)
    ax[1, j].set_xlabel(r"t ($\mu$s)")
fig.legend(*ax[0, 0].get_legend_handles_labels(), loc="upper center", ncol=3, frameon=False,
           bbox_to_anchor=(0.5, 0.995))
fig.tight_layout(rect=(0, 0, 1, 0.94))
fig.savefig(os.path.join(here, "compare_three.png"), dpi=200); plt.close(fig)

# numerical agreement of the overlaid waveforms (resampled on the PSIM time base)
for tag, _, _ in CASES:
    data = load_all(tag); ref = data["PSIM"]
    for name in [n for n in data if n != "PSIM"]:
        d = data[name]
        msg = [f"{k}: max|{name}-PSIM| = {np.abs(np.interp(ref['t'], d['t'], d[k]) - ref[k]).max():.4f}"
               for k in ("iL", "vo", "iLm")]
        print(tag, "; ".join(msg))
print("saved")

# 4) single-simulator waveform figures with one colour per signal
#    (same colours as the SIMVIEW figure: vT blue, iLm green, iLo purple, vo red)
SIG_COLORS = {"vT": "#1f5fa8", "iLm": "#2a9d4b", "iL": "#803ca0", "vo": "#c81e3c"}
for prefix, label, fname in [("simulink", "Simulink / Simscape", "simulink_waveforms.png"),
                             ("sps", "Simulink / Specialized Power Systems", "sps_waveforms.png")]:
    d = load_csv(prefix, "Vgmax")
    if d is None:
        continue
    fig, ax = plt.subplots(4, 1, figsize=(9, 7.2), sharex=True)
    for a, (k, lab) in zip(ax, ROWS):
        a.plot(d["t"], d[k], lw=1.4, color=SIG_COLORS[k])
        a.set_ylabel(lab); a.grid(alpha=0.35)
    ax[0].set_title(label + r": $V_g$ = 315 V, $\lambda$ = 0.381")
    ax[-1].set_xlabel(r"t ($\mu$s)")
    fig.tight_layout(); fig.savefig(os.path.join(here, fname), dpi=200); plt.close(fig)
print("single figures saved")
