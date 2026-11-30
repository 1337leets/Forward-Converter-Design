# Forward Converter Design

Design of a single-switch forward DC-DC converter with a reset winding, done as Design Assignment 1 of the Power Electronics Laboratory II course (Yildiz Technical University, Fall 2026). All component values were calculated by hand from the textbook equations and then checked with three independent simulation models: Simulink with Simscape, Simulink with Specialized Power Systems (SPS), and Altair PSIM.

The full report with every equation, assumption and result is in [`report/Forward_Converter_Design_Report.pdf`](report/Forward_Converter_Design_Report.pdf).

![PSIM schematic](figures/psim_schematic.png)

## Specification

| Parameter | Value |
|---|---|
| Input voltage Vg | 285 / 300 / 315 V (min / nominal / max) |
| Output | 120 V, 330 W |
| Output voltage ripple ΔVo | 1 % of Vo, peak to peak |
| Output current ripple ΔIo | 10 % of Io, peak to peak |
| Switching frequency | 100 kHz |
| Efficiency | 90 % |
| Current density | 4 A/mm² |

## Design choices

The given data do not fix the turns ratio, the turns or the magnetizing inductance, so these follow from stated assumptions.

- **Reset winding.** Nm = Np, so the duty cycle limit is λ < 0.5.
- **Duty cycle.** λnom = 0.40 at 300 V. This keeps the maximum duty cycle at 0.421, leaving margin below 0.5 for losses, leakage and transients. It gives a = Np/Ns = 1.
- **Core.** Ferroxcube ETD39/20/13 in 3C90 ferrite, no air gap, ΔB = 0.2 T. With the remanence of about 0.13 T at 100 °C the steady state peak flux density is about 0.33 T, below the 0.38 T of the material.
- **Magnetizing current.** Limited to 10 % of the load current reflected to the primary.

With a = 1 the transformer does not change the voltage level. It provides galvanic isolation and the reset path for the magnetizing energy, which is the reason the forward converter exists as the isolated version of the buck converter.

## Results

| Quantity | Result |
|---|---|
| Minimum duty cycle λmin | 0.381 (at 315 V) |
| Maximum duty cycle λmax | 0.421 (at 285 V) |
| Turns ratio a = Np/Ns | 1 (reset ratio Np/Nm = 1) |
| Magnetizing inductance Lm | 6.91 mH (at least 4.36 mH required) |
| Output inductance Lo | 2.8 mH (at least 2.70 mH required) |
| Output capacitance Co | 0.33 µF (at least 0.286 µF required) |
| Turns Np / Ns / Nm | 48 / 48 / 48 |

## Simulation check

All three models run open loop with the calculated duty cycles at the three input voltages. Values at Vg = 315 V, the worst case for ripple:

| Quantity | Calculated | Simscape | SPS | PSIM |
|---|---|---|---|---|
| vo min / max | 119.50 / 120.50 V | 119.45 / 120.46 V | 119.47 / 120.47 V | 119.46 / 120.46 V |
| iL min / max | 2.617 / 2.883 A | 2.617 / 2.883 A | 2.618 / 2.883 A | 2.617 / 2.883 A |
| ILm,max | 0.1737 A | 0.1737 A | 0.1747 A | 0.1735 A |
| VT,max | 630 V | 630.0 V | 630.0 V | 630.1 V |

The waveforms of the three simulators differ by at most 1 mA in iL, 1.2 mA in iLm and 19 mV in vo.

![Three simulators on the same axes](figures/compare_vgmax.png)

The SPS model needs a 1 MΩ resistive snubber across the switch and diodes. Without it the SPS solver does not commutate the magnetizing current correctly. The snubber current is at most 0.3 mA, which is the small reset diode current left at the end of each period in the SPS results.

## Files

| Path | Content |
|---|---|
| `report/` | Assignment report (student number removed) |
| `figures/` | Schematics and waveform figures used in the report |
| `sim/forward_converter.slx` | Simulink / Simscape model |
| `sim/forward_sps.slx` | Simulink / SPS model |
| `sim/forward_Vg*.psimsch` | PSIM schematics for 285, 300 and 315 V |
| `sim/*.csv`, `sim/*.json` | Simulation results and waveform windows |

## Running the simulations

MATLAB R2025a with Simulink, Simscape and Simscape Electrical, Altair PSIM 2026 and Python 3 with NumPy, Matplotlib and Pillow were used.

1. `run_forward_sim.m` builds the Simscape model with `build_forward_model.m` and runs the three operating points.
2. `run_forward_sps.m` builds and runs the SPS model.
3. `psim_forward.py` builds the PSIM schematics through the PSIM Python API and runs them. It expects PSIM in `E:\Altair\Altair_PSIM_2026`.
4. `psim_plot.py` draws the comparison figures from the saved waveforms.
5. `layout_models.m` arranges both Simulink models for printing.

The SIMVIEW figure was made with `psim_simview.py`, `open_simview.py`, `capture_window.ps1` and `simview_stack.py`, and the PSIM schematic image with `capture_psim.ps1` and `psim_screen_clean.py`.

## Reference

H. Bodur, Güç Elektroniği, Chapter 5 (DC-DC converters), Section 5.4.1 for the forward converter equations.
