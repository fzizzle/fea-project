# MATLAB port of the truss editor

Date: 2026-12-08 · Status: design approved; not yet implemented

## Goal

The truss editor and its solver get a MATLAB version in a new `matlab/` folder. The MATLAB editor
behaves like `truss_gui.py` and reads and writes the same truss files, so a truss saved in one
app opens in the other. The Python solver stays the reference: the MATLAB solver is tested
against numbers that the Python solver produces.

## Scope

| Ported | Not ported |
|---|---|
| The solver and the truss model (`truss_solver.py`) | The notebooks |
| The four presets | The LaTeX reports and `report/*.py` |
| Open and save (JSON) | `truss_model.py` and `tests/test_truss_model.py` |
| The whole editor (`truss_gui.py`) | Octave support |

The port starts from `truss_solver.py`. `truss_model.py` is a second solver that is not committed
and that the editor does not import, so it is left out. Octave support is left out too. Octave
was considered while no MATLAB licence was available, but MATLAB R2026b is now installed on the
development Mac, and the editor uses components that Octave does not have.

The port adds no feature that the Python editor does not have, so E and S stay the same for all
rods. It produces no packaged app and no standalone executable. The Python app, the notebooks and
the reports are not changed, and `README.md` gets a new section.

## Target

The port targets MATLAB R2026b with no toolboxes. The editor is built from `uifigure` components
written by hand in a class file, not in an App Designer `.mlapp` file, because a class file is
plain text that can be reviewed and diffed.

## Files

| Path | Contents |
|---|---|
| `matlab/+truss/` | The model and the solver: one plain function per file, no graphics |
| `matlab/+trussui/` | Drawing, hit testing and the slider row, including `drawTruss`, `drawSweep`, `pick`, `palette` and `SliderRow` |
| `matlab/TrussEditor.m` | The app class: window, widgets, callbacks, undo. Started with `TrussEditor` |
| `matlab/run_tests.sh` | Runs the tests from the terminal |
| `matlab/tests/` | `RunnerTest.m`, `ModelTest.m`, `SolverTest.m`, `FileTest.m`, `HelperTest.m`, `DrawTest.m`, `SliderRowTest.m`, `EditorTest.m` |
| `matlab/tests/reference.json` | Presets and their solutions, written by the Python solver |
| `matlab/tests/python_warren_bridge.json` | A truss file saved by the Python app |
| `matlab/tests/make_reference.py` | Writes the two JSON files above |

The split follows what each part depends on. `+truss` needs only numbers, so it is tested without
a window. `+trussui` needs an axes or a layout to put things in, but no app. `TrussEditor` holds the state and
connects the widgets to the other two parts.

## Model

A truss is a struct, with the same units and axes as the Python app: X points down, Y points
right, and a load angle is measured from X towards Y.

| Field | Contents |
|---|---|
| `nodes` | N×1 struct array with `name`, `X`, `Y` (m), `support`, `load` (kN), `load_angle` (deg) |
| `rods` | M×2 matrix of node numbers, counted from 1 |
| `E` | Young's modulus in GPa, shared by all rods |
| `S` | Cross-section in cm², shared by all rods |

`support` is one of `free`, `pinned`, `slide_y` (X fixed) and `slide_x` (Y fixed).

MATLAB copies a struct when it is assigned, so the editing functions take a truss and return the
changed truss, and an undo step is a stored copy.

The functions in `+truss` mirror the Python ones:

| MATLAB | Python |
|---|---|
| `truss.empty(E, S)` | `Truss(E=, S=)` |
| `truss.addNode`, `addRod`, `removeNode`, `removeRod`, `nodeAt`, `nextName` | the `Truss` methods |
| `truss.supports(kind)` | `SUPPORTS[kind]` |
| `truss.solve`, `rodForces`, `loadVector`, `forcesAgainstLoadAngle` | `solve_truss`, `rod_forces`, `load_vector`, `forces_against_load_angle` |
| `truss.handout`, `twoRodBracket`, `warrenBridge`, `cantilever`, `presets` | the preset functions and `PRESETS` |
| `truss.toData`, `fromData`, `save`, `load` | `to_dict`, `from_dict`, `save`, `load` |

Two functions return 0 where the Python methods return `None`. `truss.addRod` gives 0 as the rod
number when the rod is refused (a rod from a node to itself, or a rod that already exists), and
`truss.nodeAt` gives 0 when no node is at the point.

## Solver

`truss.solve(t)` follows the steps of `solve_truss` and returns a struct with `coordinates`,
`lengths`, `angles`, `K`, `freeDofs`, `q`, `R`, `forces`, `stresses`, `ok`, `message` and `notes`.
Values are in SI units. The four cases that stop a solution give the same messages as the Python
solver: no rods, two joined nodes at the same point, no supports, and a mechanism. A node joined
to no rod is left out of the solution and reported in `notes`.

The mechanism check uses `eig` on the symmetrised reduced stiffness matrix. `eig` returns the
eigenvalues of a symmetric matrix in ascending order, so in a mechanism the first eigenvector is
the shape with no stiffness, and its largest entry in absolute value names the loose node. When a
truss has more than one such shape, MATLAB and NumPy can name different nodes, so the tests
compare the node name only for trusses with a single mechanism.

## Truss files

The JSON format is the Python app's: `E_GPa`, `S_cm2`, `nodes` (a list of objects) and `rods` (a
list of pairs of node names).

The result of `jsondecode` and `jsonencode` depends on the number of items in a list and on the
fields of the items, so `truss.fromData` and `truss.toData` handle the cases below. Each was
observed in R2026b.

| Input or output | What MATLAB does | Handling |
|---|---|---|
| One node | Decodes to a 1×1 struct | Read as a struct array with one item |
| Nodes with different fields | Decodes to a cell array of structs | Fill in the defaults node by node |
| Rods | Decodes to a cell array of cell arrays of names | Look each name up |
| An empty list | Decodes to `[]` | Treat as no items |
| A 1×1 struct array | Encodes as an object, not a list | Encode `num2cell(nodes)` |

`truss.fromData` raises an error with the Python wording when two nodes have the same name, when
a support is unknown, and when a rod names a missing node.

## Editor

### Window

The window is one `uifigure` with a grid layout. The left column is 340 px wide and scrolls. It
holds five titled panels, which the Python app calls cards: Truss, Selection, Material, View and
Results. The right column holds the toolbar, the plot area and the status line. The plot area
holds two plots: the truss, and the load-direction plot, which shows the force in each rod as the
load on one node turns through 360° (the load sweep).

The figure's `Theme` is set to `light`, because a `uifigure` otherwise follows the system's dark
mode and the palette is designed for a light ground.

Each widget of the Python app has a MATLAB counterpart:

| Python widget | MATLAB component |
|---|---|
| `ScrollableFrame` | `uigridlayout` with `Scrollable = 'on'` |
| Card | `uipanel` with a title |
| `Slider` and `Track` | `uislider` without ticks, plus a numeric `uieditfield` |
| Tool and support buttons | State buttons (`uibutton(parent, 'state')`), kept exclusive by the app and filled with the accent colour when chosen |
| Preset `Combobox` | `uidropdown` |
| `Checkbutton` | `uicheckbox` |
| `Treeview` tables | `uitable`, with `uistyle` for the row colours |
| File dialogs, error boxes | `uigetfile`, `uiputfile`, `uialert` |
| Matplotlib axes | `uiaxes`, with the toolbar and default interactions turned off |

The numbers of the Python app carry over. The sliders keep their starting values and their
ranges: L 0.2 to 3 m, θ 5 to 80°, E 10 to 400 GPa, S 0.1 to 10 cm², P 0 to 50 kN, α 0 to 360°,
deformation scale 1 to 2000 (it starts at 300 for the handout truss). The palette and the grid
steps keep their values too, and so do the distance within which a click picks a node (13 px) or
a rod (7 px) and the ratio that decides how the two plots are arranged (1.25).

### Behaviour

The editor keeps the Python app's behaviour. The list below is what the tests check, with two exceptions that no test reaches: the limit of
200 undo steps, and the file dialogs behind Ctrl or Cmd with S and O (the tests save and open
through the methods the dialogs call).

- Tools Select, Add node, Add rod and Delete, with keys V, N, R and X. Esc returns to Select.
  Delete or Backspace removes the selection. A right click cancels a rod that has been started.
- Ctrl or Cmd with Z, Y, S and O for undo, redo, save and open.
- Dragging a node with Select moves it. The position snaps to the grid when "Snap to grid" is
  on, and two nodes cannot share a point. The view is held still during a drag.
- With Add rod, a click on an empty spot puts a node there. The nodes that can be clicked are
  ringed, and a dashed line follows the mouse from the starting node.
- The Selection card shows a node (position, support, load, displacement, reaction) or a rod
  (length, force, stress), and a typed position moves the node.
- The L and θ sliders reshape the handout truss until its geometry is edited by hand. They are
  then hidden and the preset reads "Custom truss".
- One slider drag is one undo step. The undo stack keeps 200 steps.
- The Results card lists the force and stress of each rod, coloured by state (tension,
  compression or no force), and the support reactions. Clicking a rod row selects the rod.
- The two plots sit side by side when the plot area is wider than 1.25 times its height, and one
  above the other otherwise. The load-direction plot can be hidden.
- A truss that cannot be solved shows its message in the status line and is drawn undeformed.

### How it works

Mouse input comes from the figure's `WindowButtonDownFcn`, `WindowButtonMotionFcn` and
`WindowButtonUpFcn`, with the pointer read from the axes' `CurrentPoint`. The figure's
`SelectionType` is `alt` for a right click.

Keyboard input comes from `WindowKeyPressFcn`. That callback also fires while a value is typed in
a box, so the keys without Ctrl or Cmd are ignored when the figure's `CurrentObject` is an edit
field or a dropdown. In R2026b `CurrentObject` is the edit field while its value is typed, and
the axes after a click on the plot. Every key is ignored while a node is being dragged, so no
key can change the truss under the node.

Each update solves the truss, clears both axes and draws them again, as the Python app does. A
redraw of a truss with 15 rods and their labels took about 70 ms in R2026b, and the legend added
about 35 ms, so callbacks can arrive while an update is still running. Such a callback only
records the change, and the running update draws once more when it finishes. This keeps a drag
from building a queue of redraws. It also keeps the mouse-up event, which the alternative,
`BusyAction = 'cancel'`, could drop. To keep each update short while a node is dragged, the
legend is not drawn and the Results tables are not refilled. Both come back on release.

Support symbols, node-name offsets and load arrowheads have a fixed size on screen, but the plot
is drawn in metres, so each of these sizes is converted to metres. The limits of the truss axes
are fitted to the pixel shape of the axes, so one metre is the same number of pixels in both
directions and one factor converts a size on screen to metres.

The plot arrangement changes in the figure's `SizeChangedFcn`, which fires only when
`AutoResizeChildren` is `off`. The grid layouts still follow the window with that setting.

### What looks different

The sliders, buttons and tables are MATLAB's stock components, so the thin slider track and the
flat tool buttons of the Python app are not reproduced. In the plot, the labels have square
corners and the lines have square ends, because MATLAB's `text` and `line` offer no rounded
variants.

## Testing

Tests are written before the code they cover. They run from the terminal with
`matlab/run_tests.sh`, which takes an optional name pattern such as `'SolverTest*'`. The script
sends MATLAB's output to a file and then prints the file: MATLAB starts a licence service that
keeps a pipe open, so a command that pipes MATLAB's output does not return. The script also adds
`matlab/` to the path, because `runtests` changes into the tests folder, where the `+truss`
package is not visible.

| Test file | What it covers |
|---|---|
| `RunnerTest` | The test runner finds the packages, and the two reference files can be read. |
| `ModelTest` | The editing functions and the presets, compared with `reference.json`. |
| `SolverTest` | For each preset: `q`, `R`, `forces`, `stresses` and the load sweep against `reference.json`. The four failure messages. A node joined to no rod. |
| `FileTest` | Save then load for trusses with 0, 1 and several nodes and rods. A file written by the Python app. The three errors of `fromData`. |
| `HelperTest` | `pick` finds a node, a rod and nothing. The palette, the tool list and the nodes the rod tool can use. |
| `DrawTest` | `drawTruss` and `drawSweep` draw each preset and an unsolved truss, in a window that is not shown. |
| `SliderRowTest` | A drag asks for one undo step. A typed value is clamped to the range. Assigning a value reports no change. |
| `EditorTest` | The real window, driven by `matlab.uitest.TestCase`: each item of the Behaviour list. |

`matlab.uitest.TestCase` presses, hovers and drags on the axes at data coordinates, right-clicks
with `'SelectionType','alt'`, drags sliders and types into edit fields. It cannot type on the
figure itself, so the key handler is a public method that the tests call with a key name.
`exportapp` saves a screenshot of the window, which is used for the visual checks.
