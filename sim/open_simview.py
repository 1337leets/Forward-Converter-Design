"""Open an existing PSIM graph file in SIMVIEW with the given curves."""
import sys
sys.path.insert(0, r"E:\Altair\Altair_PSIM_2026\Python\Source\psimapipy-sources")
from Psim_Class import PSIM
p = PSIM(r"E:\Altair\Altair_PSIM_2026")
p.RunSimview(sys.argv[1], *sys.argv[2:])
