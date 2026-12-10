<img src="assets/icon.svg" width="64" height="64" alt="">

# FEA Project: Truss Stiffness Method

A finite element analysis of plane trusses using the direct stiffness method, written for the
Tutorial 5 mini project. The handout's truss is the starting point: node A hangs from the ceiling
on three pin-jointed rods that go to the supports B, C and D, and a force P acts on A. The code
finds the displacements, the support reactions, and the force and stress in each rod. The truss
editor and the second report extend the same method to any 2D truss: any number of nodes, rods,
supports and loads.

By ZIKRY Fred and CHEN Fangxin.

The solver and the truss editor come in a Python version and a MATLAB version.
[Install and run](#install-and-run) has the steps for both.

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

The `matlab/` folder holds the same solver and the same editor written in MATLAB, with no
toolboxes needed. The MATLAB editor works like `truss_gui.py`, with the same tools and keys, and
both apps read and write the same truss files. To open it, make `matlab/` MATLAB's current folder
and type `TrussEditor`; [MATLAB on any system](#matlab-on-any-system) shows how to get there from
scratch.

| Path | What it is |
|---|---|
| `matlab/TrussEditor.m` | The editor |
| `matlab/+truss/` | The truss model and the stiffness-method solver, for example `s = truss.solve(truss.handout())` |
| `matlab/+trussui/` | The drawing code of the editor |
| `matlab/tests/` | The tests, run with `matlab/run_tests.sh` |

The MATLAB solver is tested against numbers from `truss_solver.py`, which
`matlab/tests/make_reference.py` writes to `matlab/tests/reference.json`.

## Install and run

Both versions are in the same download, so you can install either one or both. Every block below
puts the project in a folder called `fea-project` in your home folder, and if you install both
versions they share that one copy.

### Python on Windows

Open **PowerShell** (Start menu → type "PowerShell"), paste the whole block below and press Enter.
It installs [uv](https://docs.astral.sh/uv/) if needed, downloads the project to
`%USERPROFILE%\fea-project`, installs Python and the dependencies, and opens the editor.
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

# 3. Install Python 3.13 and the dependencies, then start the editor
Set-Location $project
uv sync
uv run python truss_gui.py
```

To open the editor again later:

```powershell
cd $env:USERPROFILE\fea-project
uv run python truss_gui.py
```

If you have Git, you can replace step 2 with `git clone https://github.com/fzizzle/fea-project.git $env:USERPROFILE\fea-project`.

### Python on macOS and Linux

Open **Terminal**, paste the whole block below and press Enter. The first two lines install
[uv](https://docs.astral.sh/uv/) if needed, the next two download the project to `~/fea-project`,
and the last three install Python 3.13 and the dependencies and open the editor. You don't need
Python or Git installed beforehand.

```bash
command -v uv >/dev/null || curl -LsSf https://astral.sh/uv/install.sh | sh
export PATH="$HOME/.local/bin:$PATH"
mkdir -p ~/fea-project
curl -L https://github.com/fzizzle/fea-project/archive/refs/heads/main.tar.gz | tar -xz -C ~/fea-project --strip-components=1
cd ~/fea-project
uv sync
uv run python truss_gui.py
```

To open the editor again later, run `cd ~/fea-project && uv run python truss_gui.py`.

On Linux, if the editor stops with `No module named 'tkinter'`, install your distribution's Tk
package for Python, such as `python3-tk` on Debian and Ubuntu.

If you have Git, you can replace the `mkdir` and `curl` lines with
`git clone https://github.com/fzizzle/fea-project.git ~/fea-project`.

### MATLAB on any system

The MATLAB version needs MATLAB and no extra toolboxes. It was written and tested on R2026b. It
cannot run on releases before R2025a, because the editor sets the window's `Theme` property, which
R2025a introduced; the releases from R2025a to R2026a are untested.

Open MATLAB, paste the whole block below into the Command Window and press Enter. It downloads the
project to `fea-project` in your home folder, unless that folder already exists, and opens the
editor. It works the same on Windows, macOS and Linux, and you don't need Git.

```matlab
% 1. Download the project (skipped if the folder already exists)
if ispc, homeFolder = getenv('USERPROFILE'); else, homeFolder = getenv('HOME'); end
project = fullfile(homeFolder, 'fea-project');
if ~isfolder(project)
    archive = websave(fullfile(tempdir, 'fea-project.zip'), ...
        'https://github.com/fzizzle/fea-project/archive/refs/heads/main.zip');
    unzip(archive, tempdir);
    movefile(fullfile(tempdir, 'fea-project-main'), project);
    delete(archive);
end

% 2. Start the editor
cd(fullfile(project, 'matlab'))
TrussEditor
```

To open the editor again later, paste:

```matlab
if ispc, homeFolder = getenv('USERPROFILE'); else, homeFolder = getenv('HOME'); end
cd(fullfile(homeFolder, 'fea-project', 'matlab'))
TrussEditor
```

You can also open `fea-project/matlab` in MATLAB's Current Folder browser and type `TrussEditor`.

### Update to the latest version

Running the Windows or MATLAB install block again keeps your old copy, because both skip the
download when the folder already exists. To get the latest version, use the blocks below instead.
They download `main` again and copy it over your folder: the project's own files are replaced,
and files you added (such as saved trusses) are kept. Each one refreshes the whole folder, so it updates both versions at once.

**Python on Windows.** Paste this into PowerShell:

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

**Python on macOS and Linux.** Paste the install block again: its `curl` line copies `main` over
your folder in the same way.

**MATLAB.** Close the editor window, so that MATLAB can load the new version of it, then paste this
into the Command Window:

```matlab
if ispc, homeFolder = getenv('USERPROFILE'); else, homeFolder = getenv('HOME'); end
project = fullfile(homeFolder, 'fea-project');
unpacked = fullfile(tempdir, 'fea-project-main');
if isfolder(unpacked), rmdir(unpacked, 's'); end
archive = websave(fullfile(tempdir, 'fea-project.zip'), ...
    'https://github.com/fzizzle/fea-project/archive/refs/heads/main.zip');
unzip(archive, tempdir);
copyfile(unpacked, project, 'f');
rmdir(unpacked, 's');
delete(archive);
cd(fullfile(project, 'matlab'))
TrussEditor
```

If you installed with Git, run `git pull` in the folder instead, then `uv sync` for the Python
version.

### Notebooks, checks and reports

Run these commands in the `fea-project` folder.

| Command | What it does |
|---|---|
| `uv run python report/check_truss.py` | Checks the handout truss against the force method |
| `uv run python report/general_figures.py` | Remakes the second report's figures and numbers, with checks |
| `latexmk -pdf -cd report/truss_report.tex report/truss_report_general.tex report/defence_brief.tex` | Rebuilds the two reports and the defence brief; needs a LaTeX installation |
| `matlab/run_tests.sh` | Runs the MATLAB tests on macOS or Linux; if MATLAB is not at `/Applications/MATLAB_R2026b.app`, set `MATLAB` to your `matlab` program first |

Open the notebooks in Jupyter or VS Code with the project's `.venv` as the kernel.
