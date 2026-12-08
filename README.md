<img src="assets/icon.svg" width="64" height="64" alt="">

# FEA Project: Three-Rod Truss

A finite element analysis of a three-rod truss using the direct stiffness method, written for
the Tutorial 5 mini project. Node A hangs from the ceiling on three pin-jointed rods that go to
the supports B, C and D, and a force P acts on A. The code finds the displacement of A, the
support reactions, and the force and stress in each rod.

By Fred Zikry and Chen Fangxin.

## Contents

| File | What it is |
|---|---|
| `truss_fea_simple.ipynb` | Main notebook: the stiffness method step by step, from geometry to rod stresses, with plots |
| `truss_gui.py` | Interactive app: sliders for L, θ, E, S, P and α, with the solution and plots updating live |
| `truss_fea.ipynb` | Earlier, longer version of the notebook |
| `report/truss_report.pdf` | Teaching report: how each step models the calculation, every matrix in full, diagrams and checks |
| `report/truss_report.tex` | LaTeX source of the report (figures in `report/figures/`) |
| `report/check_truss.py` | Independent check: stiffness method against the force method |

## Method

1. Build node coordinates and rod connectivity; compute each rod's length and angle.
2. Form each rod's 4×4 stiffness matrix and assemble the 8×8 global matrix K.
3. Apply the pinned supports and the load, then solve the reduced system for the displacement of A.
4. Recover the support reactions, rod elongations, axial forces and stresses.
5. Sweep the load direction through 360° to find the peak force in each rod.

With the example data (L = 1 m, θ = 45°, E = 210 GPa, S = 1 cm², P = 10 kN, α = 30°):

| Rod | Axial force | Stress | State |
|---|---|---|---|
| 1 (AB) | +6.07 kN | +60.7 MPa | tension |
| 2 (AC) | +5.07 kN | +50.7 MPa | tension |
| 3 (AD) | −0.999 kN | −9.99 MPa | compression |

## Running it

The project uses [uv](https://docs.astral.sh/uv/) and Python 3.13 or later.

```bash
uv sync                       # install numpy, matplotlib, sympy and ipykernel
uv run python truss_gui.py    # launch the GUI (needs Tk, included with most Python installs)
uv run python report/check_truss.py
```

Open the notebooks in Jupyter or VS Code using the project's `.venv` as the kernel.

To rebuild the report: `cd report && latexmk -pdf truss_report.tex`.
