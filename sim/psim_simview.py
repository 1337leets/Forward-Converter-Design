"""Run a short PSIM simulation that saves only the last 4 periods and open it in
SIMVIEW with the given curves (screenshots are taken by capture_window.ps1)."""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import psim_forward as pf      # reuses the schematic builder (module guard keeps it from re-running)

here = os.path.dirname(os.path.abspath(__file__))
tag, vg, lam = "Vgmax", 315, 120 / 315
sch = os.path.join(here, f"forward_{tag}_plot.psimsch")
smv = os.path.join(here, f"forward_{tag}_plot.smv")
pf.build(sch, vg, lam, tprint=pf.TSTOP - 40e-6)
out = pf.p.PsimSimulate(sch, smv, Simview=0)
print("sim result", out.Result, out.ErrorMessage)
curves = sys.argv[1:] or ["V(T)", "I(T)", "I(DM)", "I(Lo)", "Vo"]
pf.p.RunSimview(smv, *curves)
print("simview started with", curves)
