<img src="assets/icon.svg" width="64" height="64" alt="">

# FEA Project: Truss Stiffness Method

A finite element analysis of plane trusses using the direct stiffness method, written for the
Tutorial 5 mini project. The handout's truss is the starting point: node A hangs from the ceiling
on three pin-jointed rods that go to the supports B, C and D, and a force P acts on A. The code
finds the displacements, the support reactions, and the force and stress in each rod. The truss
editor and the second report extend the same method to any 2D truss: any number of nodes, rods,
supports and loads.

By ZIKRY Fred and CHEN Fangxin.

## Contents

| File | What it is |
|---|---|
| `truss_fea_simple.ipynb` | Main notebook: the stiffness method step by step, from geometry to rod stresses, with plots |
| `truss_gui.py` | Truss editor: build or change a truss with the mouse, with the solution and plots updating live |
| `truss_solver.py` | The stiffness-method solver the editor uses, for any 2D truss |
| `truss_fea.ipynb` | Earlier, longer version of the notebook |
| `report/truss_report.pdf` | Teaching report: how each step models the calculation, every matrix in full, diagrams and checks |
| `report/truss_report.tex` | LaTeX source of the report (figures in `report/figures/`) |
| `report/check_truss.py` | Independent check: stiffness method against the force method |
| `report/truss_report_general.pdf` | Second report: the same method for a truss with any number of nodes, rods, supports and loads |
| `report/general_figures.py` | Makes the numbers and figures of the second report with `truss_solver.py`, and checks them |
| `report/defence_brief.pdf` | Defence brief: how each part of the stiffness method works, in bullet points |

## Method

1. Build node coordinates and rod connectivity; compute each rod's length and angle.
2. Form each rod's 4×4 stiffness matrix and assemble the global matrix K (2 rows per node: 8×8
   for the handout truss).
3. Apply the supports and the loads, then solve the reduced system for the free displacements.
4. Recover the support reactions, rod elongations, axial forces and stresses.
5. Sweep the load direction through 360° to find the peak force in each rod.

For the handout truss with the example data (L = 1 m, θ = 45°, E = 210 GPa, S = 1 cm², P = 10 kN, α = 30°):

| Rod | Axial force | Stress | State |
|---|---|---|---|
| 1 (AB) | +6.07 kN | +60.7 MPa | tension |
| 2 (AC) | +5.07 kN | +50.7 MPa | tension |
| 3 (AD) | −0.999 kN | −9.99 MPa | compression |

## The truss editor

`truss_gui.py` opens on the handout's three-rod truss, with its sliders for L, θ, E, S, P and α.
From there you can change anything, and the solution updates after every change.

| To do this | Do this |
|---|---|
| Move a node | Drag it with the **Select** tool (key V) |
| Add a node | **Add node** (N), then click |
| Add a rod | **Add rod** (R), then click two nodes; clicking an empty spot puts a node there |
| Remove a node or rod | **Delete** (X) and click it, or select it and press Delete |
| Set a support or a load | Select the node, then use the Selection card: Free, Pinned or a roller, load size P and direction α |
| Undo, redo | Ctrl+Z, Ctrl+Y |
| Save or open a truss | Ctrl+S, Ctrl+O (a small JSON file you can also edit by hand) |

Rods in tension are blue and rods in compression are pink, in the drawing, the table and the plot.
The right-hand plot shows how every rod force changes as the load on one node turns through 360°.
If the truss cannot carry load, the status line under the drawing says which node is loose.
The list at the top of the sidebar has three more trusses to start from: a two-rod bracket, a Warren
bridge and a cantilever. To add your own, write a function like `warren_bridge` in `truss_solver.py`
and add it to `PRESETS`.

## MATLAB version

The `matlab/` folder holds the same solver and the same editor written in MATLAB (R2026b, no
toolboxes needed). The MATLAB editor works like `truss_gui.py`, with the same tools and keys, and
both apps read and write the same truss files.

To run it, open MATLAB in the `matlab/` folder and type:

```matlab
TrussEditor
```

| Path | What it is |
|---|---|
| `matlab/TrussEditor.m` | The editor |
| `matlab/+truss/` | The truss model and the stiffness-method solver, for example `s = truss.solve(truss.handout())` |
| `matlab/+trussui/` | The drawing code of the editor |
| `matlab/tests/` | The tests, run with `matlab/run_tests.sh` |

The MATLAB solver is tested against numbers from `truss_solver.py`, which
`matlab/tests/make_reference.py` writes to `matlab/tests/reference.json`.

## Install on Windows

Open **PowerShell** (Start menu → type "PowerShell"), paste the whole block below and press Enter.
It installs [uv](https://docs.astral.sh/uv/) if needed, downloads the project to
`%USERPROFILE%\fea-project`, installs Python and the dependencies, and opens the GUI.
You don't need Python or Git installed beforehand.

```powershell
# 1. Install uv (it manages Python and the packages) if it is not already installed
if (-not (Get-Command uv -ErrorAction SilentlyContinue)) {
    powershell -ExecutionPolicy ByPass -c "irm https://astral.sh/uv/install.ps1 | iex"
    $env:Path = "$env:USERPROFILE\.local\bin;$env:Path"    # use uv in this window straight away
}

# 2. Download the project (skipped if the folder already exists)
$project = "$env:USERPROFILE\fea-project"
if (-not (Test-Path $project)) {
    $zip = "$env:TEMP\fea-project.zip"
    Invoke-WebRequest "https://github.com/fzizzle/fea-project/archive/refs/heads/main.zip" -OutFile $zip
    Expand-Archive $zip -DestinationPath $env:TEMP -Force
    Move-Item "$env:TEMP\fea-project-main" $project
    Remove-Item $zip
}

# 3. Install Python 3.13 and the dependencies, then start the GUI
Set-Location $project
uv sync
uv run python truss_gui.py
```

To open the GUI again later:

```powershell
cd $env:USERPROFILE\fea-project
uv run python truss_gui.py
```

If you have Git, you can replace step 2 with `git clone https://github.com/fzizzle/fea-project.git $env:USERPROFILE\fea-project`.

### Update to the latest version

Step 2 above skips the download when the folder already exists, so running the install block again
keeps your old copy. To get the latest version, paste this block instead. It downloads `main` again
and copies it over your folder: the project's own files are replaced, and files you added
(such as saved trusses) are kept.

```powershell
$project = "$env:USERPROFILE\fea-project"
$zip = "$env:TEMP\fea-project.zip"
Invoke-WebRequest "https://github.com/fzizzle/fea-project/archive/refs/heads/main.zip" -OutFile $zip
Remove-Item "$env:TEMP\fea-project-main" -Recurse -Force -ErrorAction SilentlyContinue
Expand-Archive $zip -DestinationPath $env:TEMP -Force
Copy-Item "$env:TEMP\fea-project-main\*" $project -Recurse -Force
Remove-Item $zip, "$env:TEMP\fea-project-main" -Recurse -Force
Set-Location $project
uv sync
uv run python truss_gui.py
```

If you installed with Git, run `git pull` in the folder instead, then `uv sync`.

## Running it (macOS / Linux)

The project uses [uv](https://docs.astral.sh/uv/) and Python 3.13 or later.

```bash
uv sync                                 # install numpy, matplotlib, sympy and ipykernel
uv run python truss_gui.py              # launch the truss editor (needs Tk, included with most Python installs)
uv run python report/check_truss.py     # check the handout truss against the force method
uv run python report/general_figures.py # remake the second report's figures and numbers, with checks
```

To update, run `git pull` and then `uv sync`.

Open the notebooks in Jupyter or VS Code using the project's `.venv` as the kernel.

To rebuild the reports: `cd report && latexmk -pdf truss_report.tex truss_report_general.tex`.
