"""Build and simulate the forward converter design in Altair PSIM 2026.

Builds one schematic per operating point (Vg,min / Vg / Vg,max with the
calculated duty cycles), runs PSIM, and prints the steady-state results.
Transformer: TF1 carries the power secondary and the magnetizing inductance
Lm; TF2 (Lm = 1000 H, i.e. negligible) is the reset winding Nm with its
primary in parallel to TF1's primary. Switch on the high side as in Fig. 1.
"""
import sys, os, json
sys.path.insert(0, r"E:\Altair\Altair_PSIM_2026\Python\Source\psimapipy-sources")
from Psim_Class import PSIM

OUT = os.path.dirname(os.path.abspath(__file__))
Np = Ns = Nm = 48
Lm, Lo, Co, Ro = "6.91m", "2.8m", "0.33u", "43.636"
fs = 100e3
CASES = [("Vgmin", 285, 120 / 285), ("Vgnom", 300, 0.40), ("Vgmax", 315, 120 / 315)]
TSTOP, TPRINT = 3e-3, 2.5e-3          # last 0.5 ms (50 periods) is saved

p = PSIM(r"E:\Altair\Altair_PSIM_2026")
assert p.IsValid()


OFF = 100   # shift the whole drawing away from the sheet origin (PSIM opens the view there)


def _shift(spec):
    vals = [int(v) + OFF for v in spec.strip("{} ").split(",")]
    return "{" + ", ".join(str(v) for v in vals) + "}"


def W(sch, x1, y1, x2, y2):
    p.PsimCreateNewElement(sch, "WIRE", "", X1=str(x1 + OFF), Y1=str(y1 + OFF),
                           X2=str(x2 + OFF), Y2=str(y2 + OFF))


def build(path, vg, lam, tprint=TPRINT):
    s = p.PsimFileNew()

    def E(*a, **k):
        for key in ("PORTS", "POINT"):
            if key in k:
                k[key] = _shift(k[key])
        return p.PsimCreateNewElement(s, *a, **k)
    E("SIMCONTROL", "", POINT="{530, 300}", TIMESTEP="10n", TOTALTIME=f"{TSTOP}", PRINTTIME=f"{tprint}")
    # source and high-side switch
    E("VDC", "Vg", PORTS="{100, 100, 100, 200}", DIRECTION=0, Amplitude=str(vg))
    W(s, 100, 150, 100, 200); E("Ground", "G1", PORTS="{100, 200}", DIRECTION=0)
    E("MULTI_MOSFET", "T", SubType="Ideal", PORTS="{200, 50, 200, 100, 180, 80}", DIRECTION=0,
      Current_Flag="1", Voltage_Flag="1", On_Resistance="1m")
    E("GATING", "G0", PORTS="{150, 80}", DIRECTION=0, Frequency="100k", No__of_Points="2",
      Switching_Points=f"0 {lam * 360:.4f}")
    W(s, 150, 80, 180, 80)
    W(s, 100, 100, 100, 50); W(s, 100, 50, 200, 50)
    # TF1: power transformer with Lm
    E("TF_1F", "TF1", PORTS="{250, 100, 250, 150, 300, 100, 300, 150}", DIRECTION=0,
      Lm__magnetizing_=Lm, Lp__pri__leakage_="1n", Ls__sec__leakage_="1n",
      Np__primary_=str(Np), Ns__secondary_=str(Ns), Rp__primary_="1m", Rs__secondary_="1m")
    W(s, 200, 100, 230, 100); W(s, 230, 100, 250, 100)          # node X
    W(s, 250, 150, 250, 180); E("Ground", "G2", PORTS="{250, 180}", DIRECTION=0)
    # TF2: reset winding Nm (primary in parallel with TF1 primary)
    E("TF_1F", "TFm", PORTS="{250, 250, 250, 300, 300, 250, 300, 300}", DIRECTION=0,
      Lm__magnetizing_="1000", Lp__pri__leakage_="1n", Ls__sec__leakage_="1n",
      Np__primary_=str(Np), Ns__secondary_=str(Nm), Rp__primary_="1m", Rs__secondary_="1m")
    W(s, 230, 100, 230, 250); W(s, 230, 250, 250, 250)
    W(s, 250, 300, 250, 320); E("Ground", "G3", PORTS="{250, 320}", DIRECTION=0)
    W(s, 300, 250, 320, 250); E("Ground", "G4", PORTS="{320, 250}", DIRECTION=0)  # Nm dot to ground
    E("MULTI_DIODE", "DM", SubType="Ideal", PORTS="{200, 340, 150, 340}", DIRECTION=180,
      Current_Flag="1", Diode_Voltage_Drop="0", Rd="0")
    W(s, 300, 300, 300, 340); W(s, 300, 340, 200, 340)
    W(s, 150, 340, 60, 340); W(s, 60, 340, 60, 50); W(s, 60, 50, 100, 50)
    # secondary: DT, D, Lo, Co, Ro
    E("MULTI_DIODE", "DT", SubType="Ideal", PORTS="{340, 100, 390, 100}", DIRECTION=0,
      Current_Flag="0", Diode_Voltage_Drop="0", Rd="0")
    W(s, 300, 100, 340, 100)
    W(s, 390, 100, 400, 100); W(s, 400, 100, 410, 100); W(s, 400, 100, 400, 120)
    E("MULTI_DIODE", "D", SubType="Ideal", PORTS="{400, 170, 400, 120}", DIRECTION=270,
      Current_Flag="0", Diode_Voltage_Drop="0", Rd="0", Initial_Position="1")
    E("MULTI_INDUCTOR", "Lo", SubType="Level 1", PORTS="{410, 100, 460, 100}", DIRECTION=0,
      Inductance=Lo, Current_Flag="1", Initial_Current="2.75")
    W(s, 460, 100, 500, 100); W(s, 500, 100, 500, 130); W(s, 500, 100, 550, 100)
    E("MULTI_CAPACITOR", "Co", SubType="Level 1", PORTS="{500, 130, 500, 180}", DIRECTION=90,
      Capacitance=Co, Init__Cap__Voltage="120")
    E("MULTI_RESISTOR", "Ro", SubType="Level 1", PORTS="{550, 130, 550, 180}", DIRECTION=90,
      Resistance=Ro)
    W(s, 550, 100, 550, 130)
    W(s, 300, 150, 300, 190); W(s, 300, 190, 400, 190); W(s, 400, 190, 400, 170)
    W(s, 400, 190, 500, 190); W(s, 500, 190, 500, 180); W(s, 500, 190, 550, 190)
    W(s, 550, 190, 550, 180)
    E("Ground", "G5", PORTS="{550, 190}", DIRECTION=0)
    E("VP", "Vo", PORTS="{550, 100}", DIRECTION=0)
    p.PsimFileSave(s, path)


def load_txt(path):
    """Read a PSIM text graph file: header line with names, then numeric rows."""
    import numpy as np
    with open(path) as f:
        names = f.readline().split()
    data = np.loadtxt(path, skiprows=1)
    return {n: data[:, i] for i, n in enumerate(names)}


if __name__ == "__main__":
    import numpy as np
    results = {}
    for tag, vg, lam in CASES:
        sch = os.path.join(OUT, f"forward_{tag}.psimsch")
        txt = os.path.join(OUT, f"forward_{tag}.txt")
        build(sch, vg, lam)
        out = p.PsimSimulate(sch, txt, Simview=0)
        if out.Result == 0:
            raise RuntimeError(out.ErrorMessage)
        d = load_txt(txt)
        t, T = d["Time"], 1 / fs
        win = t >= TSTOP - 0.5e-3 + 1e-9
        r = {"Vg": vg, "lam": round(lam, 4)}
        for key, nm in [("vo", "Vo"), ("iL", "I(Lo)"), ("iDM", "I(DM)"), ("vT", "V(T)")]:
            x = d[nm][win]
            r[key] = {"min": float(x.min()), "max": float(x.max()), "mean": float(x.mean())}
        # DM current shortly before each period boundary (reset must be complete)
        k = np.floor(t / T + 1e-9)
        idx = np.where(np.diff(k) > 0)[0]
        idx = idx[t[idx] >= TSTOP - 0.5e-3]
        r["iDM_end_max"] = float(np.abs(d["I(DM)"][idx - 5]).max())
        results[tag] = r
        print(f"{tag}: Vo={r['vo']['mean']:.2f} dVo={r['vo']['max']-r['vo']['min']:.3f} "
              f"IL={r['iL']['mean']:.3f} dIL={r['iL']['max']-r['iL']['min']:.4f} "
              f"ILm,pk(=IDM,pk)={r['iDM']['max']:.4f} iDM(end)={r['iDM_end_max']:.2e} "
              f"VT,max={r['vT']['max']:.1f}", flush=True)
    json.dump(results, open(os.path.join(OUT, "psim_results.json"), "w"), indent=1)
