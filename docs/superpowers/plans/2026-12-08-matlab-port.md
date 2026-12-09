# MATLAB Port of the Truss Editor: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a MATLAB version of the truss solver and the truss editor in `matlab/` that behaves like `truss_gui.py` and reads and writes the same truss files.

**Architecture:** The code has three layers. The `+truss` package holds the model and the solver as plain functions on a struct, with no graphics. The `+trussui` package draws into an axes, finds what is under the mouse and holds the slider row. `TrussEditor.m` is a handle class that builds one `uifigure`, keeps the state and connects the widgets to the other two layers.

**Tech Stack:** MATLAB R2026b, base product only. `matlab.unittest` and `matlab.uitest` for tests. Python (the existing `truss_solver.py`) produces the reference numbers.

**Spec:** `docs/superpowers/specs/2026-12-08-matlab-port-design.md`

## Global Constraints

- MATLAB R2026b with no toolboxes. The binary is `/Applications/MATLAB_R2026b.app/bin/matlab`.
- All new code goes in `matlab/`. No Python file changes. `README.md` gets one new section (Task 14).
- Never pipe MATLAB's output (`matlab ... | tail` hangs: the licence service keeps the pipe open). Always run tests with `matlab/run_tests.sh`, which writes to a file first.
- Never name a variable `truss` or `trussui`: a variable with a package's name hides the package, and `truss.solve(...)` then fails. Use `t` for a truss.
- Units and axes are the Python app's: X points down, Y points right, lengths in m, `E` in GPa, `S` in cm², loads in kN, load angles in degrees from X towards Y. `truss.solve` returns SI units. A positive rod force is tension.
- Node and rod numbers count from 1. `0` means "none" (`truss.nodeAt`, `truss.addRod`, `RodStart`, `Hover`).
- Support kinds are exactly `free`, `pinned`, `slide_y` (X fixed) and `slide_x` (Y fixed).
- The truss file format is the Python app's: keys `E_GPa`, `S_cm2`, `nodes`, `rods`; node keys `name`, `X`, `Y`, `support`, `load`, `load_angle`; a rod is a pair of node names.
- User-facing text (messages, labels, hints) is copied from the Python app word for word.
- The working tree has uncommitted changes that are not part of this work (`README.md`, `pyproject.toml`, `tests/`, `truss_model.py`). Commit only the paths a task names, with `git add <paths>`. Never `git add -A` or `git add .`.
- Commit messages are one plain sentence in the style of the existing history ("Add ...", "Draw ..."), and end with the line `Co-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>`.

## File Map

| Path | Responsibility | Task |
|---|---|---|
| `matlab/run_tests.sh` | Runs the tests from the terminal | 1 |
| `matlab/tests/RunnerTest.m` | Checks that the test runner and the reference files work | 1 |
| `.gitignore` | Gains one line for MATLAB's `*.asv` autosave files | 1 |
| `matlab/tests/make_reference.py` | Writes the two reference files from the Python solver | 1 |
| `matlab/tests/reference.json`, `python_warren_bridge.json` | Reference data (generated, committed) | 1 |
| `matlab/+truss/empty.m`, `node.m`, `supports.m`, `supportKinds.m`, `nextName.m`, `nodeAt.m`, `addNode.m`, `addRod.m`, `removeRod.m`, `removeNode.m` | The model | 2 |
| `matlab/+truss/handout.m`, `twoRodBracket.m`, `warrenBridge.m`, `cantilever.m`, `presets.m` | The presets | 2 |
| `matlab/+truss/loadVector.m`, `rodStiffnessMatrix.m`, `rodForces.m`, `solve.m` | The solver | 3 |
| `matlab/+truss/forcesAgainstLoadAngle.m` | The load sweep | 4 |
| `matlab/+truss/toData.m`, `fromData.m`, `save.m`, `load.m` | Truss files | 5 |
| `matlab/+trussui/palette.m`, `blend.m`, `stateOf.m`, `gridSteps.m`, `tools.m`, `pick.m`, `rodTargets.m`, `sweptNode.m` | Small UI helpers and hit testing | 6 |
| `matlab/+trussui/styleAxes.m`, `drawTruss.m` | The truss drawing | 7 |
| `matlab/+trussui/drawSweep.m` | The load-direction plot | 8 |
| `matlab/+trussui/SliderRow.m` | A labelled slider with a value box | 9 |
| `matlab/TrussEditor.m` | The app | 10 to 13 |
| `matlab/tests/ModelTest.m`, `SolverTest.m`, `FileTest.m`, `HelperTest.m`, `DrawTest.m`, `SliderRowTest.m`, `EditorTest.m` | Tests | 2 to 14 |

## How to run tests

```bash
matlab/run_tests.sh                  # everything
matlab/run_tests.sh 'SolverTest*'    # one test class
matlab/run_tests.sh 'EditorTest/draggingANodeMovesItAndSnaps'   # one test
```

A run starts MATLAB, which takes about 10 seconds. The script prints MATLAB's output and exits with status 0 only if every selected test passed. The `EditorTest` and `SliderRowTest` tests open a real window and move the mouse inside it, so do not use the mouse while they run.

A test that is expected to fail because its code does not exist yet reports `Unable to resolve the name 'truss.<function>'` (or `trussui.<function>`, or `Unrecognized function or variable 'TrussEditor'`).

## What has been checked already

The code of Tasks 1 to 8 was run once in a scratch copy while this plan was written: the 76 tests of `RunnerTest`, `ModelTest`, `SolverTest`, `FileTest`, `HelperTest` and `DrawTest` passed against the Python reference numbers. Those tests open no visible window: `DrawTest` draws in a figure that is not shown.

The code of Tasks 9 to 14 (`SliderRow`, `TrussEditor` and their tests) has not been run. It passes MATLAB's static check (`checkcode`) with every step applied, so the syntax is valid and `TrussEditor` uses no property or method that it does not define. Its tests open a real window, and the behaviour they check is verified for the first time when the tasks are carried out. Expect to adjust pixel sizes after the screenshot checks. If a test of these tasks fails for a reason other than a size, find the cause before changing the test: the expected values come from the Python app.

The behaviour of MATLAB that the editor relies on was observed in R2026b with small probes:

- Simulated presses, hovers and drags on a `uiaxes` reach the figure's `WindowButtonDownFcn`, `WindowButtonMotionFcn` and `WindowButtonUpFcn` with the right `CurrentPoint`, also when the Y axis is reversed.
- A drag fires about ten motion events before the release.
- A grid row of height `'fit'` follows the height of a `uipanel` whose content is held in a grid.
- `dismissAlertDialog` raises an error when no alert is showing.

---

### Task 1: Branch, test runner and reference data

**Files:**
- Create: `matlab/run_tests.sh`
- Create: `matlab/tests/make_reference.py`
- Create (generated): `matlab/tests/reference.json`, `matlab/tests/python_warren_bridge.json`
- Create: `matlab/tests/RunnerTest.m`
- Modify: `.gitignore`

**Interfaces:**
- Consumes: `truss_solver.py` (`PRESETS`, `solve_truss`, `forces_against_load_angle`, `Truss.save`).
- Produces: `matlab/run_tests.sh [pattern]`. `reference.json` with one entry per preset in `cases`: `name`, `truss` (file format), `q`, `R`, `forces`, `stresses`, `lengths`, `angles`, `sweep_node` (counted from 1), `sweep_degrees`, `sweep_forces` (rods × angles, N).

- [ ] **Step 1: Make the branch and commit the spec and this plan**

```bash
git switch -c matlab-port
git add docs/superpowers/specs/2026-12-08-matlab-port-design.md docs/superpowers/plans/2026-12-08-matlab-port.md
git commit -m "Add design and plan for the MATLAB port of the truss editor

Co-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>"
```

- [ ] **Step 2: Write the test runner**

`matlab/run_tests.sh`:

```sh
#!/bin/sh
# Runs the MATLAB tests:  matlab/run_tests.sh [name pattern, for example 'SolverTest*']
# MATLAB's output goes to a file first: its licence service keeps a pipe open, so piping it hangs.
cd "$(dirname "$0")" || exit 1
matlab="${MATLAB:-/Applications/MATLAB_R2026b.app/bin/matlab}"
out=$(mktemp)
"$matlab" -batch "addpath(pwd); results = runtests('tests', 'Name', '${1:-*}'); disp(table(results)); assertSuccess(results);" > "$out" 2>&1 < /dev/null
status=$?
cat "$out"
rm -f "$out"
exit $status
```

Then make it executable:

```bash
chmod +x matlab/run_tests.sh
```

- [ ] **Step 3: Write a test that proves the runner works**

`matlab/tests/RunnerTest.m`:

```matlab
classdef RunnerTest < matlab.unittest.TestCase
    % Checks the test setup itself: the reference files exist and can be read.
    methods (Test)
        function theReferenceHoldsTheFourPresets(tc)
            folder = fileparts(mfilename('fullpath'));
            reference = jsondecode(fileread(fullfile(folder, 'reference.json')));
            tc.verifyEqual({reference.cases.name}, ...
                {'Three-rod truss (handout)', 'Two-rod bracket', 'Warren bridge', 'Cantilever'});
            tc.verifySize(reference.cases(1).q, [8 1]);
            tc.verifySize(reference.cases(3).sweep_forces, [15 6]);
        end

        function thePythonTrussFileExists(tc)
            folder = fileparts(mfilename('fullpath'));
            tc.verifyTrue(isfile(fullfile(folder, 'python_warren_bridge.json')));
        end
    end
end
```

- [ ] **Step 4: Run it to verify it fails**

Run: `matlab/run_tests.sh 'RunnerTest*'`
Expected: neither test passes, because the reference files do not exist yet. `theReferenceHoldsTheFourPresets` errors when `fileread` cannot open `reference.json`, and `thePythonTrussFileExists` fails. Exit status 1.

- [ ] **Step 5: Write the reference generator**

`matlab/tests/make_reference.py`:

```python
"""Writes reference.json and python_warren_bridge.json for the MATLAB tests.

reference.json holds each preset of truss_solver.py with its solution. The MATLAB solver is
tested against these numbers. python_warren_bridge.json is a truss file saved by the Python app.

Run from the project folder:  uv run python matlab/tests/make_reference.py
"""
import json
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
from truss_solver import PRESETS, forces_against_load_angle, solve_truss  # noqa: E402

SWEEP_DEGREES = [0, 30, 90, 135, 210, 300]
HERE = Path(__file__).parent

cases = []
for name, make in PRESETS.items():
    truss = make()
    solution = solve_truss(truss)
    loaded = next(index for index, node in enumerate(truss.nodes) if node.load > 0)
    sweep = forces_against_load_angle(truss, solution, loaded, np.radians(SWEEP_DEGREES))
    cases.append(dict(
        name=name,
        truss=truss.to_dict(),
        q=solution.q.tolist(),
        R=solution.R.tolist(),
        forces=solution.forces.tolist(),
        stresses=solution.stresses.tolist(),
        lengths=solution.lengths.tolist(),
        angles=solution.angles.tolist(),
        sweep_node=loaded + 1,              # MATLAB counts from 1
        sweep_degrees=SWEEP_DEGREES,
        sweep_forces=sweep.tolist(),        # rods x angles, in N
    ))

(HERE / "reference.json").write_text(json.dumps(dict(cases=cases), indent=1), encoding="utf-8")
PRESETS["Warren bridge"]().save(HERE / "python_warren_bridge.json")
print(f"wrote reference.json ({len(cases)} presets) and python_warren_bridge.json in {HERE}")
```

- [ ] **Step 6: Generate the reference files**

Run: `uv run python matlab/tests/make_reference.py`
Expected: `wrote reference.json (4 presets) and python_warren_bridge.json in .../matlab/tests`

- [ ] **Step 7: Run the test to verify it passes**

Run: `matlab/run_tests.sh 'RunnerTest*'`
Expected: 2 tests passed, exit status 0.

- [ ] **Step 8: Ignore MATLAB's autosave files and commit**

Add this at the end of `.gitignore`:

```
# MATLAB editor autosave files
*.asv
```

Then commit:

```bash
git add .gitignore matlab/run_tests.sh matlab/tests/make_reference.py matlab/tests/reference.json matlab/tests/python_warren_bridge.json matlab/tests/RunnerTest.m
git commit -m "Add the MATLAB test runner and reference numbers from the Python solver

Co-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>"
```

---

### Task 2: The truss model and the presets

**Files:**
- Create: `matlab/+truss/node.m`, `empty.m`, `supportKinds.m`, `supports.m`, `nextName.m`, `nodeAt.m`, `addNode.m`, `addRod.m`, `removeRod.m`, `removeNode.m`
- Create: `matlab/+truss/handout.m`, `twoRodBracket.m`, `warrenBridge.m`, `cantilever.m`, `presets.m`
- Test: `matlab/tests/ModelTest.m`

**Interfaces:**
- Consumes: `matlab/tests/reference.json` (Task 1).
- Produces:
  - A truss `t`: struct with `nodes` (N×1 struct array: `name`, `X`, `Y`, `support`, `load`, `load_angle`), `rods` (M×2 node numbers), `E`, `S`.
  - `n = truss.node(name, X, Y, support, P, loadAngle)`; the last three default to `'free'`, `0`, `0`.
  - `t = truss.empty(E, S)`; defaults 210 and 1.
  - `kinds = truss.supportKinds()` returns `{'free','pinned','slide_y','slide_x'}`.
  - `fixed = truss.supports(kind)` returns 1×2 logical `[X fixed, Y fixed]`; error `truss:unknownSupport` otherwise.
  - `name = truss.nextName(t)`; `index = truss.nodeAt(t, X, Y, tolerance)` (0 if none; tolerance defaults to 1e-9).
  - `[t, index] = truss.addNode(t, X, Y, 'support', kind, 'load', P, 'load_angle', a)` (the name-value pairs are optional).
  - `[t, rod] = truss.addRod(t, a, b)` (`rod` is 0 when refused); `t = truss.removeRod(t, rod)`; `t = truss.removeNode(t, node)`.
  - `t = truss.handout(L, theta, E, S, P, alpha)` (defaults 1, 45, 210, 1, 10, 30), `truss.twoRodBracket()`, `truss.warrenBridge()`, `truss.cantilever()`.
  - `[names, makers] = truss.presets()`: 1×4 cell of names and 1×4 cell of function handles, in the Python order.

- [ ] **Step 1: Write the failing tests**

`matlab/tests/ModelTest.m`:

```matlab
classdef ModelTest < matlab.unittest.TestCase
    methods (Test)
        function anEmptyTrussHasNoNodesOrRods(tc)
            t = truss.empty();
            tc.verifySize(t.nodes, [0 1]);
            tc.verifySize(t.rods, [0 2]);
            tc.verifyEqual([t.E t.S], [210 1]);
            tc.verifyEqual(fieldnames(t.nodes)', {'name', 'X', 'Y', 'support', 'load', 'load_angle'});
        end

        function nodesAreNamedInOrder(tc)
            t = truss.empty();
            [t, first] = truss.addNode(t, 1, 0);
            [t, second] = truss.addNode(t, 0, 0, 'support', 'pinned', 'load', 5);
            tc.verifyEqual([first second], [1 2]);
            tc.verifyEqual({t.nodes.name}, {'A', 'B'});
            tc.verifyEqual(t.nodes(2).support, 'pinned');
            tc.verifyEqual(t.nodes(2).load, 5);
            tc.verifyEqual(t.nodes(1).support, 'free');
            tc.verifySize(t.nodes, [2 1]);
        end

        function namesGoOnAfterZ(tc)
            t = truss.empty();
            for k = 1:27
                t = truss.addNode(t, k, 0);
            end
            tc.verifyEqual(t.nodes(26).name, 'Z');
            tc.verifyEqual(t.nodes(27).name, 'N27');
        end

        function aFreedLetterIsUsedAgain(tc)
            t = truss.removeNode(truss.handout(), 2);       % B goes
            tc.verifyEqual(truss.nextName(t), 'B');
        end

        function nodeAtFindsANodeOrGivesZero(tc)
            t = truss.handout();
            tc.verifyEqual(truss.nodeAt(t, 1, 0), 1);
            tc.verifyEqual(truss.nodeAt(t, 0.5, 0.5), 0);
            tc.verifyEqual(truss.nodeAt(truss.empty(), 0, 0), 0);
        end

        function aRodIsRefusedWhenItRepeatsOrJoinsANodeToItself(tc)
            t = truss.handout();
            [~, again] = truss.addRod(t, 1, 2);
            [~, reversed] = truss.addRod(t, 2, 1);
            [~, same] = truss.addRod(t, 3, 3);
            tc.verifyEqual([again reversed same], [0 0 0]);
            [t, added] = truss.addRod(t, 2, 3);
            tc.verifyEqual(added, 4);
            tc.verifyEqual(t.rods(4, :), [2 3]);
        end

        function removingARodKeepsTheOthers(tc)
            t = truss.removeRod(truss.handout(), 2);
            tc.verifyEqual(t.rods, [1 2; 1 4]);
        end

        function removingANodeRemovesItsRodsAndRenumbers(tc)
            t = truss.addRod(truss.handout(), 3, 4);        % rods: A-B, A-C, A-D, C-D
            t = truss.removeNode(t, 2);                     % B goes: C and D become nodes 2 and 3
            tc.verifyEqual({t.nodes.name}, {'A', 'C', 'D'});
            tc.verifyEqual(t.rods, [1 2; 1 3; 2 3]);
            tc.verifySize(t.nodes, [3 1]);
        end

        function removingTheLastNodeLeavesAnEmptyTruss(tc)
            t = truss.addNode(truss.empty(), 0, 0);
            t = truss.removeNode(t, 1);
            tc.verifySize(t.nodes, [0 1]);
            tc.verifySize(t.rods, [0 2]);
        end

        function supportsSayWhichDirectionsAreFixed(tc)
            tc.verifyEqual(truss.supports('free'), [false false]);
            tc.verifyEqual(truss.supports('pinned'), [true true]);
            tc.verifyEqual(truss.supports('slide_y'), [true false]);
            tc.verifyEqual(truss.supports('slide_x'), [false true]);
            tc.verifyError(@() truss.supports('glued'), 'truss:unknownSupport');
            tc.verifyEqual(truss.supportKinds(), {'free', 'pinned', 'slide_y', 'slide_x'});
        end

        function theHandoutTrussFollowsLAndTheta(tc)
            t = truss.handout(2, 30);
            tc.verifyEqual([t.nodes.X], [2 0 0 0]);
            tc.verifyEqual([t.nodes.Y], [0 -2 * tand(30) 0 2 * tand(30)], 'AbsTol', 1e-12);
            tc.verifyEqual(t.rods, [1 2; 1 3; 1 4]);
            tc.verifyEqual([t.nodes(1).load t.nodes(1).load_angle], [10 30]);
        end

        function thePresetsAreThePythonOnes(tc)
            folder = fileparts(mfilename('fullpath'));
            reference = jsondecode(fileread(fullfile(folder, 'reference.json')));
            [names, makers] = truss.presets();
            tc.verifyEqual(names, {reference.cases.name});
            for k = 1:numel(names)
                t = makers{k}();
                expected = reference.cases(k).truss;
                nodeNames = {t.nodes.name};
                tc.verifyEqual(nodeNames, {expected.nodes.name});
                tc.verifyEqual([t.nodes.X; t.nodes.Y], [expected.nodes.X; expected.nodes.Y], 'AbsTol', 1e-12);
                tc.verifyEqual({t.nodes.support}, {expected.nodes.support});
                tc.verifyEqual([t.nodes.load; t.nodes.load_angle], [expected.nodes.load; expected.nodes.load_angle]);
                tc.verifyEqual(nodeNames(t.rods), [expected.rods{:}]');    % each rod as its two node names
                tc.verifyEqual([t.E t.S], [expected.E_GPa expected.S_cm2]);
            end
        end
    end
end
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `matlab/run_tests.sh 'ModelTest*'`
Expected: every test errors with `Unable to resolve the name 'truss.empty'` (or another `truss.` name), exit status 1.

- [ ] **Step 3: Write the model functions**

`matlab/+truss/node.m`:

```matlab
function n = node(name, X, Y, support, P, loadAngle)
%NODE One node of a truss. X (down) and Y (right) in m, P in kN, loadAngle in degrees from X towards Y.
if nargin < 4, support = 'free'; end
if nargin < 5, P = 0; end
if nargin < 6, loadAngle = 0; end
n = struct('name', name, 'X', double(X), 'Y', double(Y), 'support', support, ...
    'load', double(P), 'load_angle', double(loadAngle));
end
```

`matlab/+truss/empty.m`:

```matlab
function t = empty(E, S)
%EMPTY A truss with no nodes and no rods. E in GPa and S in cm², shared by all rods.
if nargin < 1, E = 210; end
if nargin < 2, S = 1; end
t = struct('nodes', repmat(truss.node('', 0, 0), 0, 1), 'rods', zeros(0, 2), 'E', E, 'S', S);
end
```

`matlab/+truss/supportKinds.m`:

```matlab
function kinds = supportKinds()
%SUPPORTKINDS The support kinds a node can have.
kinds = {'free', 'pinned', 'slide_y', 'slide_x'};
end
```

`matlab/+truss/supports.m`:

```matlab
function fixed = supports(kind)
%SUPPORTS Which displacements a support fixes: [X fixed, Y fixed].
switch kind
    case 'free',    fixed = [false false];
    case 'pinned',  fixed = [true true];
    case 'slide_y', fixed = [true false];     % roller: X fixed, free to slide along Y
    case 'slide_x', fixed = [false true];     % roller: Y fixed, free to slide along X
    otherwise
        error('truss:unknownSupport', 'unknown support ''%s''', kind);
end
end
```

`matlab/+truss/nextName.m`:

```matlab
function name = nextName(t)
%NEXTNAME The first unused node name: A to Z, then N27, N28 and so on.
used = {t.nodes.name};
for letter = 'A':'Z'
    if ~any(strcmp(used, letter))
        name = letter;
        return
    end
end
number = numel(t.nodes) + 1;
while any(strcmp(used, sprintf('N%d', number)))
    number = number + 1;
end
name = sprintf('N%d', number);
end
```

`matlab/+truss/nodeAt.m`:

```matlab
function index = nodeAt(t, X, Y, tolerance)
%NODEAT Number of the node at (X, Y), or 0 if there is none.
if nargin < 4, tolerance = 1e-9; end
index = 0;
for k = 1:numel(t.nodes)
    if abs(t.nodes(k).X - X) <= tolerance && abs(t.nodes(k).Y - Y) <= tolerance
        index = k;
        return
    end
end
end
```

`matlab/+truss/addNode.m`:

```matlab
function [t, index] = addNode(t, X, Y, varargin)
%ADDNODE Add a node at (X, Y). Optional pairs: 'support', 'load', 'load_angle'.
n = truss.node(truss.nextName(t), X, Y);
for k = 1:2:numel(varargin)
    n.(varargin{k}) = varargin{k + 1};
end
t.nodes(end + 1, 1) = n;
index = numel(t.nodes);
end
```

`matlab/+truss/addRod.m`:

```matlab
function [t, rod] = addRod(t, a, b)
%ADDROD Join nodes a and b. rod is the new rod's number, or 0 if the rod is not allowed.
rod = 0;
if a == b
    return
end
if any(all(t.rods == [a b], 2) | all(t.rods == [b a], 2))
    return
end
t.rods(end + 1, :) = [a b];
rod = size(t.rods, 1);
end
```

`matlab/+truss/removeRod.m`:

```matlab
function t = removeRod(t, rod)
%REMOVEROD Remove one rod.
t.rods(rod, :) = [];
end
```

`matlab/+truss/removeNode.m`:

```matlab
function t = removeNode(t, node)
%REMOVENODE Remove a node and every rod attached to it. Later nodes move down one number.
t.nodes(node, :) = [];        % deleting a row keeps the list N-by-1, also when it becomes empty
t.rods = t.rods(~any(t.rods == node, 2), :);
t.rods = t.rods - (t.rods > node);
end
```

- [ ] **Step 4: Write the presets**

`matlab/+truss/handout.m`:

```matlab
function t = handout(L, theta, E, S, P, alpha)
%HANDOUT Tutorial 4, Exercise 1: A hangs on three rods from the pinned supports B, C and D.
if nargin < 1, L = 1; end
if nargin < 2, theta = 45; end
if nargin < 3, E = 210; end
if nargin < 4, S = 1; end
if nargin < 5, P = 10; end
if nargin < 6, alpha = 30; end
halfWidth = L * tand(theta);
t = truss.empty(E, S);
t.nodes = [truss.node('A', L, 0, 'free', P, alpha)
           truss.node('B', 0, -halfWidth, 'pinned')
           truss.node('C', 0, 0, 'pinned')
           truss.node('D', 0, halfWidth, 'pinned')];
t.rods = [1 2; 1 3; 1 4];
end
```

`matlab/+truss/twoRodBracket.m`:

```matlab
function t = twoRodBracket()
%TWORODBRACKET A loaded node held by two rods.
t = truss.empty();
t.nodes = [truss.node('A', 1, 1, 'free', 10)
           truss.node('B', 0, 0, 'pinned')
           truss.node('C', 1, 0, 'pinned')];
t.rods = [1 2; 1 3];
end
```

`matlab/+truss/warrenBridge.m`:

```matlab
function t = warrenBridge()
%WARRENBRIDGE A Warren truss on a pin and a roller, loaded on its bottom chord.
t = truss.empty();
for i = 0:4
    t = truss.addNode(t, 1, i);               % bottom chord: nodes 1 to 5
end
for i = 0:3
    t = truss.addNode(t, 0, i + 0.5);         % top chord: nodes 6 to 9
end
t.nodes(1).support = 'pinned';
t.nodes(5).support = 'slide_y';
for i = 2:4
    t.nodes(i).load = 10;
end
for i = 1:4
    t = truss.addRod(t, i, i + 1);            % bottom chord
    t = truss.addRod(t, i, 5 + i);            % diagonal up
    t = truss.addRod(t, 5 + i, i + 1);        % diagonal down
end
for i = 1:3
    t = truss.addRod(t, 5 + i, 6 + i);        % top chord
end
end
```

`matlab/+truss/cantilever.m`:

```matlab
function t = cantilever()
%CANTILEVER Three braced bays fixed at two pins, loaded at the far end.
t = truss.empty();
t = truss.addNode(t, 0, 0, 'support', 'pinned');
t = truss.addNode(t, 1, 0, 'support', 'pinned');
for i = 1:3
    t = truss.addNode(t, 0, i);
    t = truss.addNode(t, 1, i);
end
t.nodes(8).load = 5;
for i = 0:2
    top = 2 * i + 1;
    bottom = 2 * i + 2;
    t = truss.addRod(t, top, top + 2);
    t = truss.addRod(t, bottom, bottom + 2);
    t = truss.addRod(t, top + 2, bottom + 2);
    t = truss.addRod(t, top, bottom + 2);
end
end
```

`matlab/+truss/presets.m`:

```matlab
function [names, makers] = presets()
%PRESETS The ready-made trusses: their names and the functions that build them.
names = {'Three-rod truss (handout)', 'Two-rod bracket', 'Warren bridge', 'Cantilever'};
makers = {@truss.handout, @truss.twoRodBracket, @truss.warrenBridge, @truss.cantilever};
end
```

- [ ] **Step 5: Run the tests to verify they pass**

Run: `matlab/run_tests.sh 'ModelTest*'`
Expected: 12 tests passed, exit status 0.

- [ ] **Step 6: Commit**

```bash
git add matlab/+truss matlab/tests/ModelTest.m
git commit -m "Add the truss model and the four presets in MATLAB

Co-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>"
```

---

### Task 3: The solver

**Files:**
- Create: `matlab/+truss/loadVector.m`, `rodStiffnessMatrix.m`, `rodForces.m`, `solve.m`
- Test: `matlab/tests/SolverTest.m`

**Interfaces:**
- Consumes: the truss struct, `truss.supports`, the presets and `truss.addNode`, `truss.addRod`, `truss.empty` (Task 2); `reference.json` (Task 1).
- Produces:
  - `F = truss.loadVector(t, skipNode)`: 2N×1 loads in N; the node `skipNode` is left out (default 0, none).
  - `Ke = truss.rodStiffnessMatrix(EA, len, angle)`: 4×4, `angle` in rad.
  - `forces = truss.rodForces(t, lengths, angles, q)`: M×C axial forces in N for `q` of size 2N×C.
  - `solution = truss.solve(t)`: struct with `coordinates` (N×2, m), `lengths` (M×1), `angles` (M×1, rad), `K` (2N×2N, N/m), `freeDofs` (1×F), `q` (2N×1, m), `R` (2N×1, N), `forces` (M×1, N), `stresses` (M×1, Pa), `ok` (logical), `message` (char), `notes` (cell of char). Node `k` has the degrees of freedom `2k-1` (X) and `2k` (Y).

- [ ] **Step 1: Write the failing tests**

`matlab/tests/SolverTest.m`:

```matlab
classdef SolverTest < matlab.unittest.TestCase
    properties
        Reference
    end

    properties (TestParameter)
        preset = struct('handout', 1, 'bracket', 2, 'bridge', 3, 'cantilever', 4);
    end

    methods (TestClassSetup)
        function readReference(tc)
            folder = fileparts(mfilename('fullpath'));
            tc.Reference = jsondecode(fileread(fullfile(folder, 'reference.json')));
        end
    end

    methods (Test)
        function aPresetGivesThePythonSolution(tc, preset)
            [~, makers] = truss.presets();
            expected = tc.Reference.cases(preset);
            solution = truss.solve(makers{preset}());
            tc.verifyTrue(solution.ok);
            tc.verifyEqual(solution.message, '');
            tc.verifyEqual(solution.lengths, expected.lengths, 'RelTol', 1e-12);
            tc.verifyEqual(solution.q, expected.q, 'RelTol', 1e-9, 'AbsTol', 1e-15);
            tc.verifyEqual(solution.R, expected.R, 'RelTol', 1e-9, 'AbsTol', 1e-6);
            tc.verifyEqual(solution.forces, expected.forces, 'RelTol', 1e-9, 'AbsTol', 1e-6);
            tc.verifyEqual(solution.stresses, expected.stresses, 'RelTol', 1e-9, 'AbsTol', 1e-2);
        end

        function theReactionsBalanceTheLoads(tc, preset)
            [~, makers] = truss.presets();
            t = makers{preset}();
            solution = truss.solve(t);
            total = solution.R + truss.loadVector(t);
            tc.verifyEqual(sum(total(1:2:end)), 0, 'AbsTol', 1e-6);
            tc.verifyEqual(sum(total(2:2:end)), 0, 'AbsTol', 1e-6);
        end

        function theHandoutTrussGivesTheReportValues(tc)
            solution = truss.solve(truss.handout());
            tc.verifyEqual(solution.forces / 1e3, [6.0721; 5.0731; -0.9990], 'AbsTol', 5e-4);
            tc.verifyEqual(solution.q(1:2) * 1e3, [0.242; 0.337], 'AbsTol', 5e-4);
            tc.verifyEqual(solution.stresses / 1e6, [60.72; 50.73; -9.99], 'AbsTol', 5e-3);
            tc.verifyEqual(solution.freeDofs, [1 2]);
            tc.verifySize(solution.K, [8 8]);
        end

        function supportedDirectionsDoNotMove(tc)
            solution = truss.solve(truss.warrenBridge());
            tc.verifyEqual(solution.q([1 2]), [0; 0]);       % node 1 is pinned
            tc.verifyEqual(solution.q(9), 0);                % node 5 slides along Y: its X is fixed
            tc.verifyNotEqual(solution.q(10), 0);
            tc.verifyEqual(solution.R(10), 0);               % and it has no reaction along Y
        end

        function theLoadVectorTurnsALoadIntoItsTwoParts(tc)
            t = truss.handout(1, 45, 210, 1, 10, 30);
            F = truss.loadVector(t);
            tc.verifyEqual(F(1:2), 1e4 * [cosd(30); sind(30)], 'RelTol', 1e-12);
            tc.verifyEqual(F(3:8), zeros(6, 1));
            tc.verifyEqual(truss.loadVector(t, 1), zeros(8, 1));
        end

        function aTrussWithNoRodsAsksForRods(tc)
            t = truss.addNode(truss.empty(), 0, 0, 'support', 'pinned');
            solution = truss.solve(t);
            tc.verifyFalse(solution.ok);
            tc.verifyEqual(solution.message, 'Add rods to build a truss.');
            tc.verifyEqual(solution.coordinates, [0 0]);
            tc.verifySize(solution.forces, [0 1]);
        end

        function anEmptyTrussIsNotSolved(tc)
            solution = truss.solve(truss.empty());
            tc.verifyFalse(solution.ok);
            tc.verifySize(solution.coordinates, [0 2]);
            tc.verifySize(solution.q, [0 1]);
        end

        function joinedNodesAtOnePointAreReported(tc)
            t = truss.handout();
            t.nodes(1).X = 0;                                % A now sits on C
            solution = truss.solve(t);
            tc.verifyFalse(solution.ok);
            tc.verifyEqual(solution.message, 'Two joined nodes sit at the same point.');
        end

        function aTrussWithNoSupportAsksForOne(tc)
            t = truss.handout();
            for k = 2:4
                t.nodes(k).support = 'free';
            end
            solution = truss.solve(t);
            tc.verifyFalse(solution.ok);
            tc.verifyEqual(solution.message, 'No supports: pin at least one node.');
        end

        function aMechanismNamesTheLooseNode(tc)
            t = truss.addNode(truss.empty(), 0, 0, 'support', 'pinned');    % A
            t = truss.addNode(t, 1, 0, 'load', 1);                          % B hangs on one rod: it can swing
            t = truss.addRod(t, 1, 2);
            solution = truss.solve(t);
            tc.verifyFalse(solution.ok);
            tc.verifyEqual(solution.message, ...
                'Mechanism: node B can move without stretching any rod. Add a rod or a support.');
            tc.verifyEqual(solution.q, zeros(4, 1));
        end

        function aNodeJoinedToNoRodIsLeftOutAndNoted(tc)
            t = truss.addNode(truss.handout(), 2, 2, 'load', 3);    % E carries a load but hangs on nothing
            solution = truss.solve(t);
            plain = truss.solve(truss.handout());
            tc.verifyTrue(solution.ok);
            tc.verifyEqual(solution.notes, {'Node E is not joined to any rod.'});
            tc.verifyEqual(solution.q(9:10), [0; 0]);
            tc.verifyEqual(solution.R(9:10), [0; 0]);
            tc.verifyEqual(solution.forces, plain.forces, 'RelTol', 1e-12);
        end
    end
end
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `matlab/run_tests.sh 'SolverTest*'`
Expected: every test errors with `Unable to resolve the name 'truss.solve'` or `'truss.loadVector'`, exit status 1.

- [ ] **Step 3: Write the solver**

`matlab/+truss/loadVector.m`:

```matlab
function F = loadVector(t, skipNode)
%LOADVECTOR The loads on the nodes as a vector in N. The node skipNode is left out.
if nargin < 2, skipNode = 0; end
F = zeros(2 * numel(t.nodes), 1);
for k = 1:numel(t.nodes)
    if k ~= skipNode
        n = t.nodes(k);
        F(2 * k - 1) = n.load * 1e3 * cosd(n.load_angle);
        F(2 * k)     = n.load * 1e3 * sind(n.load_angle);
    end
end
end
```

`matlab/+truss/rodStiffnessMatrix.m`:

```matlab
function Ke = rodStiffnessMatrix(EA, len, angle)
%RODSTIFFNESSMATRIX The 4x4 stiffness matrix of one rod in global axes. angle in rad.
c = cos(angle);
s = sin(angle);
Ke = EA / len * [ c*c   c*s  -c*c  -c*s
                  c*s   s*s  -c*s  -s*s
                 -c*c  -c*s   c*c   c*s
                 -c*s  -s*s   c*s   s*s];
end
```

`matlab/+truss/rodForces.m`:

```matlab
function forces = rodForces(t, lengths, angles, q)
%RODFORCES Axial force in each rod (N) for the displacements q. One column of q per load case.
EA = t.E * 1e9 * t.S * 1e-4;
forces = zeros(size(t.rods, 1), size(q, 2));
for rod = 1:size(t.rods, 1)
    a = t.rods(rod, 1);
    b = t.rods(rod, 2);
    c = cos(angles(rod));
    s = sin(angles(rod));
    elongation = c * (q(2*b - 1, :) - q(2*a - 1, :)) + s * (q(2*b, :) - q(2*a, :));
    forces(rod, :) = EA / lengths(rod) * elongation;
end
end
```

`matlab/+truss/solve.m`:

```matlab
function solution = solve(t)
%SOLVE Solve a truss by the direct stiffness method. Results are in SI units.
%   The steps are those of truss_fea_simple.ipynb: rod lengths and angles, element matrices,
%   assembly, supports, solution, reactions and rod forces.
numberOfNodes = numel(t.nodes);
numberOfRods = size(t.rods, 1);
EA = t.E * 1e9 * t.S * 1e-4;
coordinates = zeros(numberOfNodes, 2);
for k = 1:numberOfNodes
    coordinates(k, :) = [t.nodes(k).X, t.nodes(k).Y];
end

% Lengths and angles
lengths = zeros(numberOfRods, 1);
angles = zeros(numberOfRods, 1);
for rod = 1:numberOfRods
    d = coordinates(t.rods(rod, 2), :) - coordinates(t.rods(rod, 1), :);
    lengths(rod) = hypot(d(1), d(2));
    angles(rod) = atan2(d(2), d(1));
end

% Assembly
K = zeros(2 * numberOfNodes);
for rod = 1:numberOfRods
    if lengths(rod) > 0
        a = t.rods(rod, 1);
        b = t.rods(rod, 2);
        dofs = [2*a - 1, 2*a, 2*b - 1, 2*b];
        K(dofs, dofs) = K(dofs, dofs) + truss.rodStiffnessMatrix(EA, lengths(rod), angles(rod));
    end
end

% Supports. A node with no rod carries nothing, so it is left out of the solution.
connected = false(numberOfNodes, 1);
connected(t.rods(:)) = true;
notes = {};
freeDofs = zeros(1, 0);
supported = false;
for k = 1:numberOfNodes
    if ~connected(k)
        notes{end + 1} = sprintf('Node %s is not joined to any rod.', t.nodes(k).name); %#ok<AGROW>
        continue
    end
    fixed = truss.supports(t.nodes(k).support);
    supported = supported || any(fixed);
    dofs = [2*k - 1, 2*k];
    freeDofs = [freeDofs, dofs(~fixed)]; %#ok<AGROW>
end

F = truss.loadVector(t);
q = zeros(2 * numberOfNodes, 1);
solution = struct('coordinates', coordinates, 'lengths', lengths, 'angles', angles, 'K', K, ...
    'freeDofs', freeDofs, 'q', q, 'R', zeros(2 * numberOfNodes, 1), ...
    'forces', zeros(numberOfRods, 1), 'stresses', zeros(numberOfRods, 1), ...
    'ok', false, 'message', '', 'notes', {notes});

if numberOfRods == 0
    solution.message = 'Add rods to build a truss.';
    return
end
if any(lengths == 0)
    solution.message = 'Two joined nodes sit at the same point.';
    return
end
if ~supported
    solution.message = 'No supports: pin at least one node.';
    return
end

if ~isempty(freeDofs)
    reduced = K(freeDofs, freeDofs);
    % eig sorts the eigenvalues of a symmetric matrix from smallest to largest
    [shapes, stiffnesses] = eig((reduced + reduced') / 2, 'vector');
    if stiffnesses(1) <= 1e-9 * stiffnesses(end)
        % The shape with no stiffness shows which node is loose
        [~, loose] = max(abs(shapes(:, 1)));
        name = t.nodes(ceil(freeDofs(loose) / 2)).name;
        solution.message = sprintf( ...
            'Mechanism: node %s can move without stretching any rod. Add a rod or a support.', name);
        return
    end
    q(freeDofs) = reduced \ F(freeDofs);
end

R = K * q - F;
R(freeDofs) = 0;                                  % rounding error only
for k = find(~connected)'
    R([2*k - 1, 2*k]) = 0;                        % an unjoined node has no reaction
end
solution.q = q;
solution.R = R;
solution.forces = truss.rodForces(t, lengths, angles, q);
solution.stresses = solution.forces / (t.S * 1e-4);
solution.ok = true;
end
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `matlab/run_tests.sh 'SolverTest*'`
Expected: 17 tests passed (the two parameterised tests run four times each), exit status 0.

- [ ] **Step 5: Commit**

```bash
git add matlab/+truss/loadVector.m matlab/+truss/rodStiffnessMatrix.m matlab/+truss/rodForces.m matlab/+truss/solve.m matlab/tests/SolverTest.m
git commit -m "Add the stiffness-method solver in MATLAB, checked against the Python solver

Co-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>"
```

---

### Task 4: The load sweep

**Files:**
- Create: `matlab/+truss/forcesAgainstLoadAngle.m`
- Modify: `matlab/tests/SolverTest.m` (add two tests)

**Interfaces:**
- Consumes: `truss.solve`, `truss.loadVector`, `truss.rodForces` (Task 3); `reference.json` fields `sweep_node`, `sweep_degrees`, `sweep_forces`.
- Produces: `forces = truss.forcesAgainstLoadAngle(t, solution, node, loadAngles)`: M×A rod forces in N as the load on `node` turns through `loadAngles` (rad, row or column).

- [ ] **Step 1: Write the failing tests**

Add these two methods inside the `methods (Test)` block of `matlab/tests/SolverTest.m`, after `aNodeJoinedToNoRodIsLeftOutAndNoted`:

```matlab
        function theSweepMatchesPython(tc, preset)
            [~, makers] = truss.presets();
            expected = tc.Reference.cases(preset);
            t = makers{preset}();
            forces = truss.forcesAgainstLoadAngle(t, truss.solve(t), expected.sweep_node, ...
                deg2rad(expected.sweep_degrees));
            tc.verifyEqual(forces, expected.sweep_forces, 'RelTol', 1e-9, 'AbsTol', 1e-6);
        end

        function theSweepMatchesADirectSolveAtEveryAngle(tc)
            t = truss.warrenBridge();
            node = 3;
            degrees = 0:15:345;
            forces = truss.forcesAgainstLoadAngle(t, truss.solve(t), node, deg2rad(degrees));
            tc.verifySize(forces, [15 24]);
            for i = 1:numel(degrees)
                turned = t;
                turned.nodes(node).load_angle = degrees(i);
                direct = truss.solve(turned);
                tc.verifyEqual(forces(:, i), direct.forces, 'RelTol', 1e-9, 'AbsTol', 1e-6);
            end
        end
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `matlab/run_tests.sh 'SolverTest/theSweep*'`
Expected: 5 tests error with `Unable to resolve the name 'truss.forcesAgainstLoadAngle'`, exit status 1.

- [ ] **Step 3: Write the function**

`matlab/+truss/forcesAgainstLoadAngle.m`:

```matlab
function forces = forcesAgainstLoadAngle(t, solution, node, loadAngles)
%FORCESAGAINSTLOADANGLE Rod forces (rods x angles, N) as the load on one node turns.
%   loadAngles are in rad. The problem is linear: solve once for the other loads, once for a
%   unit load along X and once along Y on the chosen node. Every direction is a mix of the three.
numberOfDofs = 2 * numel(t.nodes);
cases = zeros(numberOfDofs, 3);
free = solution.freeDofs;
if ~isempty(free)
    loads = zeros(numberOfDofs, 3);
    loads(:, 1) = truss.loadVector(t, node);
    loads(2 * node - 1, 2) = 1;
    loads(2 * node, 3) = 1;
    cases(free, :) = solution.K(free, free) \ loads(free, :);
end
parts = truss.rodForces(t, solution.lengths, solution.angles, cases);    % rods x 3
P = t.nodes(node).load * 1e3;
loadAngles = loadAngles(:)';
forces = parts(:, 1) + P * parts(:, 2) * cos(loadAngles) + P * parts(:, 3) * sin(loadAngles);
end
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `matlab/run_tests.sh 'SolverTest*'`
Expected: 22 tests passed, exit status 0.

- [ ] **Step 5: Commit**

```bash
git add matlab/+truss/forcesAgainstLoadAngle.m matlab/tests/SolverTest.m
git commit -m "Add the load-direction sweep to the MATLAB solver

Co-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>"
```

---

### Task 5: Truss files

**Files:**
- Create: `matlab/+truss/toData.m`, `fromData.m`, `save.m`, `load.m`
- Test: `matlab/tests/FileTest.m`

**Interfaces:**
- Consumes: `truss.empty`, `truss.node`, `truss.addRod`, `truss.supportKinds`, the presets (Task 2); `python_warren_bridge.json` (Task 1).
- Produces:
  - `data = truss.toData(t)`: a struct that `jsonencode` writes in the Python app's format.
  - `t = truss.fromData(data)`: a truss from `jsondecode`'s output. Errors with identifier `truss:badFile`.
  - `truss.save(t, path)` and `t = truss.load(path)`.

The result of `jsondecode` depends on what a list holds: one node decodes to a 1×1 struct, nodes with different fields decode to a cell array of structs, rods decode to a cell array of cell arrays of names, and an empty list decodes to `[]`. `fromData` accepts each of these. `jsonencode` writes a 1×1 struct array as an object, so `toData` passes the nodes as a cell array to keep the list.

- [ ] **Step 1: Write the failing tests**

`matlab/tests/FileTest.m`:

```matlab
classdef FileTest < matlab.unittest.TestCase
    methods (Test)
        function everyPresetSurvivesSaveAndLoad(tc)
            [~, makers] = truss.presets();
            for k = 1:numel(makers)
                t = makers{k}();
                path = tc.temporaryFile();
                truss.save(t, path);
                tc.verifyEqual(truss.load(path), t);
            end
        end

        function smallTrussesSurviveSaveAndLoad(tc)
            none = truss.empty(70, 2.5);
            one = truss.addNode(none, 1, 2, 'support', 'pinned');
            two = truss.addRod(truss.addNode(one, 0.25, -3, 'load', 4, 'load_angle', 90), 1, 2);
            for t = {none, one, two}
                path = tc.temporaryFile();
                truss.save(t{1}, path);
                tc.verifyEqual(truss.load(path), t{1});
            end
        end

        function theFileKeepsItsListsForOneNode(tc)
            % jsonencode writes a 1x1 struct array as an object: the file must still hold a list
            one = truss.addNode(truss.empty(), 1, 2);
            text = jsonencode(truss.toData(one));
            tc.verifyTrue(contains(text, '"nodes":[{"name":"A"'));
            tc.verifyTrue(contains(text, '"rods":[]'));
            tc.verifyTrue(startsWith(text, '{"E_GPa":210,"S_cm2":1,"nodes":'));
        end

        function rodsAreSavedAsPairsOfNodeNames(tc)
            text = jsonencode(truss.toData(truss.twoRodBracket()));
            tc.verifyTrue(contains(text, '"rods":[["A","B"],["A","C"]]'));
        end

        function aFileSavedByThePythonAppOpens(tc)
            folder = fileparts(mfilename('fullpath'));
            t = truss.load(fullfile(folder, 'python_warren_bridge.json'));
            tc.verifyEqual(t, truss.warrenBridge());
        end

        function missingValuesTakeTheirDefaults(tc)
            data = jsondecode(['{"nodes":[{"name":"A","X":1,"Y":0,"load":5},' ...
                '{"name":"B","X":0,"Y":0,"support":"pinned"}],"rods":[["A","B"]]}']);
            t = truss.fromData(data);
            tc.verifyEqual([t.E t.S], [210 1]);
            tc.verifyEqual({t.nodes.support}, {'free', 'pinned'});
            tc.verifyEqual([t.nodes.load], [5 0]);
            tc.verifyEqual([t.nodes.load_angle], [0 0]);
            tc.verifyEqual(t.rods, [1 2]);
            tc.verifySize(t.nodes, [2 1]);
        end

        function aFileWithNoRodsGivesATrussWithNoRods(tc)
            t = truss.fromData(jsondecode('{"nodes":[{"name":"A","X":1,"Y":0}]}'));
            tc.verifySize(t.rods, [0 2]);
            tc.verifyEqual(t.nodes.name, 'A');
        end

        function badFilesAreRefusedWithTheReason(tc)
            same = '{"nodes":[{"name":"A","X":1,"Y":0},{"name":"A","X":0,"Y":0}]}';
            glued = '{"nodes":[{"name":"A","X":1,"Y":0,"support":"glued"}]}';
            lost = '{"nodes":[{"name":"A","X":1,"Y":0},{"name":"B","X":0,"Y":0}],"rods":[["A","Z"]]}';
            bare = '[1, 2, 3]';
            tc.verifyEqual(tc.refusal(same), 'two nodes have the same name');
            tc.verifyEqual(tc.refusal(glued), 'node A: unknown support ''glued''');
            tc.verifyEqual(tc.refusal(lost), 'rod A-Z names a node that does not exist');
            tc.verifyEqual(tc.refusal(bare), 'the file does not hold a truss');
        end
    end

    methods
        function path = temporaryFile(tc)
            path = [tempname '.json'];
            tc.addTeardown(@() delete(path));
        end

        function message = refusal(~, text)
            % The message of the truss:badFile error that fromData raises for this JSON text
            message = '(no error)';
            try
                truss.fromData(jsondecode(text));
            catch problem
                if strcmp(problem.identifier, 'truss:badFile')
                    message = problem.message;
                else
                    message = ['(wrong error) ' problem.message];
                end
            end
        end
    end
end
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `matlab/run_tests.sh 'FileTest*'`
Expected: every test but the last errors with `Unable to resolve the name 'truss.save'`, `'truss.toData'`, `'truss.load'` or `'truss.fromData'`. The last test, `badFilesAreRefusedWithTheReason`, fails with `(wrong error)` messages, because its helper catches the error. Exit status 1.

- [ ] **Step 3: Write the functions**

`matlab/+truss/toData.m`:

```matlab
function data = toData(t)
%TODATA The truss in the layout of a truss file: rods name their two nodes.
rods = cell(size(t.rods, 1), 1);
for rod = 1:size(t.rods, 1)
    rods{rod} = {t.nodes(t.rods(rod, 1)).name, t.nodes(t.rods(rod, 2)).name};
end
% num2cell keeps "nodes" a list in the file even when there is one node
data = struct('E_GPa', t.E, 'S_cm2', t.S, 'nodes', {num2cell(t.nodes)}, 'rods', {rods});
end
```

`matlab/+truss/fromData.m`:

```matlab
function t = fromData(data)
%FROMDATA A truss from the decoded contents of a truss file. Missing values take their defaults.
if ~isstruct(data) || ~isscalar(data) || ~isfield(data, 'nodes')
    error('truss:badFile', 'the file does not hold a truss');
end
E = 210;
S = 1;
if isfield(data, 'E_GPa'), E = double(data.E_GPa); end
if isfield(data, 'S_cm2'), S = double(data.S_cm2); end
t = truss.empty(E, S);

nodes = data.nodes;
if isstruct(nodes)
    nodes = num2cell(nodes);          % one node, or nodes that all have the same fields
end
for k = 1:numel(nodes)
    item = nodes{k};
    n = truss.node(item.name, item.X, item.Y);
    if isfield(item, 'support'), n.support = item.support; end
    if isfield(item, 'load'), n.load = double(item.load); end
    if isfield(item, 'load_angle'), n.load_angle = double(item.load_angle); end
    if ~any(strcmp(n.support, truss.supportKinds()))
        error('truss:badFile', 'node %s: unknown support ''%s''', n.name, n.support);
    end
    t.nodes(end + 1, 1) = n;
end
names = {t.nodes.name};
if numel(unique(names)) ~= numel(names)
    error('truss:badFile', 'two nodes have the same name');
end

rods = {};
if isfield(data, 'rods') && iscell(data.rods)
    rods = data.rods;                 % an empty list decodes to [], which is not a cell
end
for k = 1:numel(rods)
    pair = rods{k};
    a = find(strcmp(names, pair{1}), 1);
    b = find(strcmp(names, pair{2}), 1);
    if isempty(a) || isempty(b)
        error('truss:badFile', 'rod %s-%s names a node that does not exist', pair{1}, pair{2});
    end
    t = truss.addRod(t, a, b);
end
end
```

`matlab/+truss/save.m`:

```matlab
function save(t, path)
%SAVE Write a truss to a JSON file that the Python app can also open.
text = jsonencode(truss.toData(t), 'PrettyPrint', true);
file = fopen(path, 'w', 'n', 'UTF-8');
if file < 0
    error('truss:cannotWrite', 'the file cannot be written');
end
closer = onCleanup(@() fclose(file));
fwrite(file, text, 'char');
end
```

`matlab/+truss/load.m`:

```matlab
function t = load(path)
%LOAD Read a truss from a JSON file written by this app or by the Python app.
t = truss.fromData(jsondecode(fileread(path, 'Encoding', 'UTF-8')));
end
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `matlab/run_tests.sh 'FileTest*'`
Expected: 8 tests passed, exit status 0.

- [ ] **Step 5: Check that the Python app opens a file saved by MATLAB**

```bash
dir=$(mktemp -d)
/Applications/MATLAB_R2026b.app/bin/matlab -batch "cd matlab; truss.save(truss.cantilever(), '$dir/cantilever.json')" > "$dir/out.txt" 2>&1 < /dev/null; cat "$dir/out.txt"
uv run python -c "
import sys
from truss_solver import Truss, cantilever
loaded = Truss.load(sys.argv[1])
assert loaded.to_dict() == cantilever().to_dict(), loaded.to_dict()
print('the Python app reads the MATLAB file')" "$dir/cantilever.json"
rm -rf "$dir"
```

Expected: `the Python app reads the MATLAB file`

- [ ] **Step 6: Commit**

```bash
git add matlab/+truss/toData.m matlab/+truss/fromData.m matlab/+truss/save.m matlab/+truss/load.m matlab/tests/FileTest.m
git commit -m "Read and write the Python app's truss files from MATLAB

Co-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>"
```

---

### Task 6: Small UI helpers and hit testing

**Files:**
- Create: `matlab/+trussui/palette.m`, `blend.m`, `stateOf.m`, `gridSteps.m`, `tools.m`, `pick.m`, `rodTargets.m`, `sweptNode.m`
- Test: `matlab/tests/HelperTest.m`

**Interfaces:**
- Consumes: the truss struct and presets (Task 2).
- Produces:
  - `p = trussui.palette()`: struct of 1×3 RGB colours `ground`, `panel`, `ink`, `soft`, `edge`, `line`, `fill`, `accent`, `hot`, `result`, `tint`, and `tension`, `compression`, `zero`.
  - `colour = trussui.blend(from, to, share)`.
  - `state = trussui.stateOf(force, largest)`: `'tension'`, `'compression'` or `'zero'`.
  - `steps = trussui.gridSteps()`: the 12 grid steps in m.
  - `list = trussui.tools()`: 4×4 cell; columns are key, button text, shortcut, hint.
  - `[kind, index] = trussui.pick(point, shapes, rods, nodeReach, rodReach)`: `point` is `[X Y]` in m, `shapes` a cell of N×2 coordinate arrays, reaches in m. `kind` is `''`, `'node'` or `'rod'`; `index` is 0 for `''`.
  - `targets = trussui.rodTargets(t, tool, rodStart)`: N×1 logical.
  - `node = trussui.sweptNode(t, selKind, selIndex)`: node number, or 0.

- [ ] **Step 1: Write the failing tests**

`matlab/tests/HelperTest.m`:

```matlab
classdef HelperTest < matlab.unittest.TestCase
    properties
        Points = [1 0; 0 -1; 0 0; 0 1]      % the handout truss: A, B, C, D as [X Y]
        Rods = [1 2; 1 3; 1 4]
    end

    methods (Test)
        function thePaletteGivesColoursAsNumbers(tc)
            p = trussui.palette();
            tc.verifyEqual(p.accent, [63 126 232] / 255, 'AbsTol', 1e-12);     % #3f7ee8
            tc.verifyEqual(p.panel, [1 1 1]);
            tc.verifyEqual(p.tension, p.accent);
            tc.verifyEqual(p.compression, p.hot);
            tc.verifyEqual(p.zero, p.fill);
        end

        function blendMixesTwoColours(tc)
            tc.verifyEqual(trussui.blend([0 0 0], [1 1 1], 0.25), [0.25 0.25 0.25]);
            tc.verifyEqual(trussui.blend([1 0 0], [0 0 1], 1), [0 0 1]);
        end

        function stateOfTreatsRoundingErrorAsZero(tc)
            tc.verifyEqual(trussui.stateOf(5, 10), 'tension');
            tc.verifyEqual(trussui.stateOf(-5, 10), 'compression');
            tc.verifyEqual(trussui.stateOf(1e-12, 10), 'zero');
            tc.verifyEqual(trussui.stateOf(0, 0), 'zero');
        end

        function theToolsHaveAKeyATextAShortcutAndAHint(tc)
            list = trussui.tools();
            tc.verifyEqual(list(:, 1)', {'select', 'node', 'rod', 'delete'});
            tc.verifyEqual(list(:, 2)', {'Select', 'Add node', 'Add rod', 'Delete'});
            tc.verifyEqual(list(:, 3)', {'v', 'n', 'r', 'x'});
            tc.verifyEqual(list{3, 4}, 'Click a ringed node, then a second one or an empty spot, to join them.');
        end

        function theGridStepsRunFromAMillimetreToFiveMetres(tc)
            steps = trussui.gridSteps();
            tc.verifyNumElements(steps, 12);
            tc.verifyEqual(steps([1 6 end]), [0.001 0.05 5]);
            tc.verifyTrue(issorted(steps));
        end

        function pickFindsANode(tc)
            [kind, index] = trussui.pick([0.98 0.01], {tc.Points}, tc.Rods, 0.05, 0.03);
            tc.verifyEqual({kind, index}, {'node', 1});
        end

        function pickFindsARodAwayFromItsNodes(tc)
            [kind, index] = trussui.pick([0.5 0.01], {tc.Points}, tc.Rods, 0.05, 0.03);   % beside rod 2 (A-C)
            tc.verifyEqual({kind, index}, {'rod', 2});
        end

        function nodesWinOverRods(tc)
            [kind, index] = trussui.pick([0.04 0], {tc.Points}, tc.Rods, 0.05, 0.03);     % on rod 2, close to C
            tc.verifyEqual({kind, index}, {'node', 3});
        end

        function pickFindsNothingInEmptySpace(tc)
            [kind, index] = trussui.pick([0.5 0.8], {tc.Points}, tc.Rods, 0.05, 0.03);
            tc.verifyEqual({kind, index}, {'', 0});
        end

        function pickLooksAtEveryShape(tc)
            % A node can be clicked where it is drawn (deformed) and where it really is
            moved = tc.Points + [0.2 0];
            [kind, index] = trussui.pick([1.2 0], {moved, tc.Points}, tc.Rods, 0.05, 0.03);
            tc.verifyEqual({kind, index}, {'node', 1});
            [kind, index] = trussui.pick([1 0], {moved, tc.Points}, tc.Rods, 0.05, 0.03);
            tc.verifyEqual({kind, index}, {'node', 1});
        end

        function pickCopesWithNoNodes(tc)
            [kind, index] = trussui.pick([0 0], {zeros(0, 2), zeros(0, 2)}, zeros(0, 2), 1, 1);
            tc.verifyEqual({kind, index}, {'', 0});
        end

        function theRodToolCanUseEveryNodeNotYetJoinedToTheStart(tc)
            t = truss.addNode(truss.handout(), 2, 2);                   % E, joined to nothing
            tc.verifyEqual(trussui.rodTargets(t, 'select', 0), false(5, 1));
            tc.verifyEqual(trussui.rodTargets(t, 'rod', 0), true(5, 1));
            tc.verifyEqual(trussui.rodTargets(t, 'rod', 1), [false; false; false; false; true]);   % A is joined to B, C, D
            tc.verifyEqual(trussui.rodTargets(t, 'rod', 2), [false; false; true; true; true]);     % B is joined to A
            tc.verifyEqual(trussui.rodTargets(t, 'rod', 5), [true; true; true; true; false]);      % E is joined to nothing
        end

        function theSweepTurnsTheSelectedLoadOrElseTheFirstOne(tc)
            t = truss.warrenBridge();                                   % loads on nodes 2, 3 and 4
            tc.verifyEqual(trussui.sweptNode(t, '', 0), 2);
            tc.verifyEqual(trussui.sweptNode(t, 'node', 3), 3);
            tc.verifyEqual(trussui.sweptNode(t, 'node', 1), 2);         % the selected node carries no load
            tc.verifyEqual(trussui.sweptNode(t, 'rod', 3), 2);
            for k = 2:4
                t.nodes(k).load = 0;
            end
            tc.verifyEqual(trussui.sweptNode(t, '', 0), 0);
            tc.verifyEqual(trussui.sweptNode(truss.empty(), '', 0), 0);
        end
    end
end
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `matlab/run_tests.sh 'HelperTest*'`
Expected: every test errors with `Unable to resolve the name 'trussui.<function>'`, exit status 1.

- [ ] **Step 3: Write the helpers**

`matlab/+trussui/palette.m`:

```matlab
function p = palette()
%PALETTE The colours of the app, as RGB rows between 0 and 1. The same palette as the report.
hex = struct('ground', 'f7f8fb', 'panel', 'ffffff', 'ink', '2b3040', 'soft', '5c6579', ...
    'edge', '525b71', 'line', 'd4d9e4', 'fill', 'b7bfd0', 'accent', '3f7ee8', 'hot', 'c2548a', ...
    'result', '2f9466', 'tint', 'e6eefc');
names = fieldnames(hex);
p = struct();
for k = 1:numel(names)
    p.(names{k}) = hex2dec(reshape(hex.(names{k}), 2, 3)')' / 255;
end
% Colour always means the same thing: blue is tension, pink is compression, grey carries nothing
p.tension = p.accent;
p.compression = p.hot;
p.zero = p.fill;
end
```

`matlab/+trussui/blend.m`:

```matlab
function colour = blend(from, to, share)
%BLEND A colour between two colours: share = 0 gives from, share = 1 gives to.
colour = from * (1 - share) + to * share;
end
```

`matlab/+trussui/stateOf.m`:

```matlab
function state = stateOf(force, largest)
%STATEOF 'tension', 'compression' or 'zero', treating rounding error as zero.
if abs(force) <= 1e-9 * max(largest, 1e-30)
    state = 'zero';
elseif force > 0
    state = 'tension';
else
    state = 'compression';
end
end
```

`matlab/+trussui/gridSteps.m`:

```matlab
function steps = gridSteps()
%GRIDSTEPS The grid spacings the editor chooses from, in m.
steps = [0.001 0.002 0.005 0.01 0.02 0.05 0.1 0.2 0.5 1 2 5];
end
```

`matlab/+trussui/tools.m`:

```matlab
function list = tools()
%TOOLS The editing tools: key, button text, shortcut, hint.
list = {
    'select', 'Select',   'v', 'Click a node or a rod to edit it. Drag a node to move it.'
    'node',   'Add node', 'n', 'Click anywhere to add a node.'
    'rod',    'Add rod',  'r', 'Click a ringed node, then a second one or an empty spot, to join them.'
    'delete', 'Delete',   'x', 'Click a node or a rod to remove it.'};
end
```

`matlab/+trussui/pick.m`:

```matlab
function [kind, index] = pick(point, shapes, rods, nodeReach, rodReach)
%PICK The node or rod under a point: kind is 'node', 'rod' or ''. Nodes win over rods.
%   point is [X Y] in m. shapes is a cell of N-by-2 coordinate arrays: the drawn (deformed)
%   shape and the true shape can both be clicked. The reaches are in m.
kind = '';
index = 0;
best = inf;
for s = 1:numel(shapes)
    points = shapes{s};
    if isempty(points)
        continue
    end
    [distance, nearest] = min(hypot(points(:, 1) - point(1), points(:, 2) - point(2)));
    if distance <= nodeReach && distance < best
        best = distance;
        kind = 'node';
        index = nearest;
    end
end
if ~isempty(kind)
    return
end
for s = 1:numel(shapes)
    points = shapes{s};
    for rod = 1:size(rods, 1)
        start = points(rods(rod, 1), :);
        along = points(rods(rod, 2), :) - start;
        share = min(max(dot(point - start, along) / max(dot(along, along), 1e-12), 0), 1);
        distance = norm(point - start - share * along);
        if distance <= rodReach && distance < best
            best = distance;
            kind = 'rod';
            index = rod;
        end
    end
end
end
```

`matlab/+trussui/rodTargets.m`:

```matlab
function targets = rodTargets(t, tool, rodStart)
%RODTARGETS The nodes a click with the rod tool can use, as an N-by-1 logical.
%   Any node to start from, then every node that is not already joined to the starting node.
targets = false(numel(t.nodes), 1);
if ~strcmp(tool, 'rod')
    return
end
targets(:) = true;
if rodStart == 0
    return
end
joined = t.rods(any(t.rods == rodStart, 2), :);
targets(joined(:)) = false;
targets(rodStart) = false;
end
```

`matlab/+trussui/sweptNode.m`:

```matlab
function node = sweptNode(t, selKind, selIndex)
%SWEPTNODE The loaded node whose load direction the sweep plot turns, or 0 if no node is loaded.
%   The selected node if it carries a load, otherwise the first loaded node.
node = 0;
if strcmp(selKind, 'node') && selIndex >= 1 && selIndex <= numel(t.nodes) && t.nodes(selIndex).load > 0
    node = selIndex;
    return
end
loaded = find([t.nodes.load] > 0, 1);
if ~isempty(loaded)
    node = loaded;
end
end
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `matlab/run_tests.sh 'HelperTest*'`
Expected: 13 tests passed, exit status 0.

- [ ] **Step 5: Commit**

```bash
git add matlab/+trussui matlab/tests/HelperTest.m
git commit -m "Add the palette, the tool list and hit testing for the MATLAB editor

Co-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>"
```

---

### Task 7: Drawing the truss

**Files:**
- Create: `matlab/+trussui/styleAxes.m`, `matlab/+trussui/drawTruss.m`
- Test: `matlab/tests/DrawTest.m`

**Interfaces:**
- Consumes: `truss.solve` and the presets; `trussui.palette`, `blend`, `stateOf`, `gridSteps`, `rodTargets` (Task 6).
- Produces:
  - `trussui.styleAxes(ax, heading, fontSize)`: colours, font sizes and a left-aligned title.
  - `info = trussui.drawTruss(ax, t, solution, view)`. `view` is a struct with the fields below. `info` has `mpp` (metres per pixel, the same in both directions), `gridStep` (m), `limitsX` and `limitsY` (the view, in m).

| `view` field | Meaning |
|---|---|
| `deformed` | N×2 coordinates to draw the truss at |
| `scale` | The deformation scale, for the title |
| `selKind`, `selIndex` | The selection: `''`, `'node'` or `'rod'`, and its number |
| `tool` | `'select'`, `'node'`, `'rod'` or `'delete'` |
| `rodStart` | First node picked with the rod tool, or 0 |
| `hover` | Node under the mouse with the rod tool, or 0 |
| `cursor` | Mouse position `[X Y]` in m, or `[]` |
| `showLabels` | Whether rod forces are written on the rods |
| `frozen` | `[]`, or a struct with `x` and `y` limits to keep (during a drag) |
| `fontSize` | Base font size in points |
| `dragging` | Whether a node is being dragged (the legend is then left out) |

The plot has Y across and X down, so a point `[X Y]` is plotted at `(Y, X)` and the vertical axis is reversed. MATLAB draws objects in the order they are created, so `drawTruss` creates its layers from back to front. The limits are fitted to the pixel shape of the axes so that one metre is the same number of pixels in both directions. One factor therefore converts a size on screen to metres: sizes that must stay fixed on screen (support symbols, name offsets, arrowheads) are given in points and converted with `pt`, the number of metres in one point.

- [ ] **Step 1: Write the failing tests**

`matlab/tests/DrawTest.m`:

```matlab
classdef DrawTest < matlab.unittest.TestCase
    properties
        Axes
    end

    methods (TestMethodSetup)
        function makeAxes(tc)
            window = uifigure('Visible', 'off', 'Position', [100 100 700 500]);
            tc.addTeardown(@() delete(window));
            tc.Axes = uiaxes(window, 'Position', [10 10 680 480]);
            drawnow;
        end
    end

    methods
        function v = viewOf(~, solution, varargin)
            % A plain view of the solved truss; name-value pairs change single fields
            v = struct('deformed', solution.coordinates, 'scale', 300, 'selKind', '', 'selIndex', 0, ...
                'tool', 'select', 'rodStart', 0, 'hover', 0, 'cursor', [], 'showLabels', true, ...
                'frozen', [], 'fontSize', 10, 'dragging', false);
            for k = 1:2:numel(varargin)
                v.(varargin{k}) = varargin{k + 1};
            end
        end

        function n = count(tc, varargin)
            n = numel(findobj(tc.Axes, varargin{:}));
        end
    end

    methods (Test)
        function theViewHasTheSameScaleInBothDirections(tc)
            t = truss.handout();
            solution = truss.solve(t);
            pixels = tc.Axes.InnerPosition(3:4);
            info = trussui.drawTruss(tc.Axes, t, solution, tc.viewOf(solution));
            tc.verifyEqual(diff(tc.Axes.XLim) / pixels(1), diff(tc.Axes.YLim) / pixels(2), 'RelTol', 1e-9);
            tc.verifyEqual(info.mpp, diff(tc.Axes.XLim) / pixels(1), 'RelTol', 1e-9);
            tc.verifyEqual(info.limitsY, tc.Axes.XLim);
            tc.verifyEqual(info.limitsX, tc.Axes.YLim);
            tc.verifyEqual(char(tc.Axes.YDir), 'reverse');          % X points down
            tc.verifyEqual(info.gridStep, 0.05);
            Y = solution.coordinates(:, 2);
            X = solution.coordinates(:, 1);
            tc.verifyTrue(all(Y > tc.Axes.XLim(1) & Y < tc.Axes.XLim(2)));
            tc.verifyTrue(all(X > tc.Axes.YLim(1) & X < tc.Axes.YLim(2)));
        end

        function aSolvedTrussShowsBothShapesAndItsForces(tc)
            t = truss.handout();
            solution = truss.solve(t);
            trussui.drawTruss(tc.Axes, t, solution, tc.viewOf(solution));
            tc.verifyEqual(tc.count('Type', 'line', 'LineStyle', ':'), 3 + 1);   % three rods and the legend entry
            tc.verifyEqual(tc.count('Type', 'text'), 3 + 4 + 1);                 % rod forces, node names, the load
            tc.verifyEqual(tc.Axes.Title.String, 'Deformed truss, displacements ×300      rod forces in kN');
            tc.verifyNotEmpty(tc.Axes.Legend);
            labels = get(findobj(tc.Axes, 'Type', 'text'), 'String');
            tc.verifyTrue(all(ismember({'+6.07', '+5.07', '-1.00', 'A', 'B', 'C', 'D', '10 kN'}, labels)));
        end

        function rodsTakeTheColourOfTheirState(tc)
            p = trussui.palette();
            t = truss.handout();
            solution = truss.solve(t);
            trussui.drawTruss(tc.Axes, t, solution, tc.viewOf(solution));
            tc.verifyEqual(tc.count('Type', 'line', 'LineStyle', '-', 'Color', p.tension), 2 + 1);       % rods 1, 2 and the legend
            tc.verifyEqual(tc.count('Type', 'line', 'LineStyle', '-', 'Color', p.compression), 1 + 1);   % rod 3 and the legend
        end

        function theForceLabelsCanBeHidden(tc)
            t = truss.handout();
            solution = truss.solve(t);
            trussui.drawTruss(tc.Axes, t, solution, tc.viewOf(solution, 'showLabels', false));
            tc.verifyEqual(tc.count('Type', 'text'), 4 + 1);
            tc.verifyEqual(tc.Axes.Title.String, 'Deformed truss, displacements ×300');
        end

        function theSelectedRodGetsAHalo(tc)
            t = truss.handout();
            solution = truss.solve(t);
            trussui.drawTruss(tc.Axes, t, solution, tc.viewOf(solution));
            plain = tc.count('Type', 'line');
            trussui.drawTruss(tc.Axes, t, solution, tc.viewOf(solution, 'selKind', 'rod', 'selIndex', 2));
            tc.verifyEqual(tc.count('Type', 'line'), plain + 1);
        end

        function theSelectedNodeGetsAHalo(tc)
            t = truss.handout();
            solution = truss.solve(t);
            trussui.drawTruss(tc.Axes, t, solution, tc.viewOf(solution, 'selKind', 'node', 'selIndex', 1));
            tc.verifyEqual(tc.count('Type', 'scatter'), 1);
        end

        function theLegendIsLeftOutDuringADrag(tc)
            t = truss.handout();
            solution = truss.solve(t);
            trussui.drawTruss(tc.Axes, t, solution, tc.viewOf(solution));
            trussui.drawTruss(tc.Axes, t, solution, tc.viewOf(solution, 'dragging', true));
            tc.verifyEmpty(tc.Axes.Legend);
        end

        function anUnsolvedTrussIsDrawnWithoutForces(tc)
            t = truss.handout();
            for k = 2:4
                t.nodes(k).support = 'free';
            end
            solution = truss.solve(t);
            trussui.drawTruss(tc.Axes, t, solution, tc.viewOf(solution));
            tc.verifyEqual(tc.Axes.Title.String, 'Truss (not solved)');
            tc.verifyEqual(tc.count('Type', 'line', 'LineStyle', ':'), 0);
            tc.verifyEqual(tc.count('Type', 'text'), 4 + 1);
            tc.verifyEmpty(tc.Axes.Legend);
        end

        function everyKindOfSupportHasItsSymbol(tc)
            t = truss.warrenBridge();                    % node 1 is pinned, node 5 slides along Y
            solution = truss.solve(t);
            trussui.drawTruss(tc.Axes, t, solution, tc.viewOf(solution));
            tc.verifyEqual(tc.count('Type', 'line', 'Marker', '^'), 2);
            tc.verifyEqual(tc.count('Type', 'line', 'Marker', '>'), 0);
            t.nodes(5).support = 'slide_x';
            solution = truss.solve(t);
            trussui.drawTruss(tc.Axes, t, solution, tc.viewOf(solution));
            tc.verifyEqual(tc.count('Type', 'line', 'Marker', '^'), 1);
            tc.verifyEqual(tc.count('Type', 'line', 'Marker', '>'), 1);
        end

        function theRodToolRingsItsTargetsAndFollowsTheMouse(tc)
            t = truss.handout();
            solution = truss.solve(t);
            rings = {'Type', 'line', 'Marker', 'o', 'MarkerSize', 21};
            trussui.drawTruss(tc.Axes, t, solution, tc.viewOf(solution, 'tool', 'rod'));
            tc.verifyEqual(tc.count(rings{:}), 4);
            tc.verifyEqual(tc.count('Type', 'line', 'LineStyle', '--'), 0);

            % Starting from B: C and D can be joined to it, A already is
            trussui.drawTruss(tc.Axes, t, solution, ...
                tc.viewOf(solution, 'tool', 'rod', 'rodStart', 2, 'cursor', [0.5 0.5]));
            tc.verifyEqual(tc.count(rings{:}), 2);
            band = findobj(tc.Axes, 'Type', 'line', 'LineStyle', '--');
            tc.verifyEqual([band.XData; band.YData], [-1 0.5; 0 0.5]);     % from B to the mouse

            % Over C the line jumps to C, and C's ring is filled in
            trussui.drawTruss(tc.Axes, t, solution, ...
                tc.viewOf(solution, 'tool', 'rod', 'rodStart', 2, 'cursor', [0.03 0.02], 'hover', 3));
            band = findobj(tc.Axes, 'Type', 'line', 'LineStyle', '--');
            tc.verifyEqual([band.XData; band.YData], [-1 0; 0 0]);
            tc.verifyEqual(tc.count(rings{:}), 1);
            tc.verifyEqual(tc.count('Type', 'scatter'), 2);                % the start's halo and the filled ring
        end

        function anEmptyTrussShowsAHint(tc)
            t = truss.empty();
            solution = truss.solve(t);
            trussui.drawTruss(tc.Axes, t, solution, tc.viewOf(solution));
            hint = findobj(tc.Axes, 'Type', 'text');
            tc.verifyEqual(hint.String, 'Click to place the first node, then click again to draw a rod.');
        end

        function aFrozenViewIsKept(tc)
            t = truss.handout();
            solution = truss.solve(t);
            frozen = struct('x', [-1 3], 'y', [-2 2]);
            trussui.drawTruss(tc.Axes, t, solution, tc.viewOf(solution, 'frozen', frozen));
            tc.verifyEqual(tc.Axes.XLim, [-2 2]);
            tc.verifyEqual(tc.Axes.YLim, [-1 3]);
        end

        function everyPresetDraws(tc)
            [~, makers] = truss.presets();
            for k = 1:numel(makers)
                t = makers{k}();
                solution = truss.solve(t);
                deformed = solution.coordinates + 100 * reshape(solution.q, 2, [])';
                trussui.drawTruss(tc.Axes, t, solution, tc.viewOf(solution, 'deformed', deformed));
                tc.verifyGreaterThanOrEqual(tc.count('Type', 'line'), 2 * size(t.rods, 1));
            end
        end
    end
end
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `matlab/run_tests.sh 'DrawTest*'`
Expected: every test errors with `Unable to resolve the name 'trussui.drawTruss'`, exit status 1.

- [ ] **Step 3: Write `styleAxes`**

`matlab/+trussui/styleAxes.m`:

```matlab
function styleAxes(ax, heading, fontSize)
%STYLEAXES The app's look for an axes: palette colours, font sizes and a title on the left.
p = trussui.palette();
ax.Color = p.ground;
ax.XColor = p.soft;
ax.YColor = p.soft;
ax.FontSize = fontSize - 1;
ax.XLabel.FontSize = fontSize;
ax.YLabel.FontSize = fontSize;
title(ax, heading, 'Color', p.ink, 'FontSize', fontSize + 1, 'FontWeight', 'normal', 'Interpreter', 'none');
ax.TitleHorizontalAlignment = 'left';
end
```

- [ ] **Step 4: Write `drawTruss`**

`matlab/+trussui/drawTruss.m`:

```matlab
function info = drawTruss(ax, t, solution, view)
%DRAWTRUSS Draw the truss in ax, with Y across and X down so the picture matches the handout.
%   view is a struct: deformed, scale, selKind, selIndex, tool, rodStart, hover, cursor,
%   showLabels, frozen, fontSize, dragging. info returns mpp (metres per pixel), gridStep,
%   limitsX and limitsY.
p = trussui.palette();
fontSize = view.fontSize;
original = solution.coordinates;
deformed = view.deformed;
forces = solution.forces;
largest = max([abs(forces); 0]);
numberOfNodes = numel(t.nodes);
numberOfRods = size(t.rods, 1);
rodPicked = strcmp(view.selKind, 'rod') && view.selIndex >= 1 && view.selIndex <= numberOfRods;

% The view is fitted to the truss, with room around it for the load arrows
if numberOfNodes > 1
    points = [original; deformed];
else
    points = [original; 0 0; 1 1];
end
low = min(points, [], 1);
high = max(points, [], 1);
extent = max([high - low, 1e-6]);
margin = 0.32 * extent;
reach = 0.2 * extent;                               % length of the longest load arrow
steps = trussui.gridSteps();
info.gridStep = max(steps(steps <= max(extent / 30, steps(1))));

pixels = max(ax.InnerPosition(3:4), 1);             % width and height of the plot box
if isempty(view.frozen)
    % Widen one direction so that 1 m is the same on both axes and the plot fills its space
    centre = (low + high) / 2;
    half = (high - low) / 2 + margin;               % [half X, half Y]
    shape = pixels(1) / pixels(2);
    halfX = max(half(1), half(2) / shape);
    halfY = max(half(2), half(1) * shape);
    limitsX = centre(1) + [-halfX, halfX];
    limitsY = centre(2) + [-halfY, halfY];
else
    limitsX = view.frozen.x;
    limitsY = view.frozen.y;
end
mpp = diff(limitsY) / pixels(1);
pt = mpp * get(groot, 'ScreenPixelsPerInch') / 72;  % metres in one point
info.mpp = mpp;
info.limitsX = limitsX;
info.limitsY = limitsY;

if ~isempty(ax.Legend)
    delete(ax.Legend);
end
cla(ax);
hold(ax, 'on');

% Colour and width of each rod: thicker rods carry more
colours = repmat(p.soft, numberOfRods, 1);
widths = 2.5 * ones(numberOfRods, 1);
if solution.ok
    for rod = 1:numberOfRods
        colours(rod, :) = p.(trussui.stateOf(forces(rod), largest));
        if largest > 0
            widths(rod) = 2.5 + 3.0 * abs(forces(rod)) / largest;
        end
    end
end

% Layer 1: the rods before loading, dotted
if solution.ok
    for rod = 1:numberOfRods
        ends = original(t.rods(rod, :), :);
        line(ax, ends(:, 2), ends(:, 1), 'Color', p.fill, 'LineStyle', ':', 'LineWidth', 1.2);
    end
end

% Layer 2: a soft halo marks the selected rod
if rodPicked
    ends = deformed(t.rods(view.selIndex, :), :);
    line(ax, ends(:, 2), ends(:, 1), 'Color', trussui.blend(p.ground, p.accent, 0.22), ...
        'LineWidth', widths(view.selIndex) + 9);
end

% Layer 3: the rods
for rod = 1:numberOfRods
    ends = deformed(t.rods(rod, :), :);
    line(ax, ends(:, 2), ends(:, 1), 'Color', colours(rod, :), 'LineWidth', widths(rod));
end

% Layer 4: the rod being drawn follows the mouse, and jumps to a ringed node under it
targets = trussui.rodTargets(t, view.tool, view.rodStart);
if strcmp(view.tool, 'rod') && view.rodStart >= 1 && view.rodStart <= numberOfNodes && ~isempty(view.cursor)
    start = original(view.rodStart, :);
    stop = view.cursor;
    if view.hover >= 1 && view.hover <= numberOfNodes && targets(view.hover)
        stop = original(view.hover, :);
    end
    line(ax, [start(2) stop(2)], [start(1) stop(1)], 'Color', p.accent, 'LineStyle', '--', 'LineWidth', 1.8);
end

% Layer 5: supports. A triangle for a pin, a triangle on a rail for a roller.
for n = 1:numberOfNodes
    X = deformed(n, 1);
    Y = deformed(n, 2);
    switch t.nodes(n).support
        case 'pinned'
            triangle(ax, Y, X + 11 * pt, '^', p);
        case 'slide_y'                              % X fixed: the rail runs along Y, below the node
            triangle(ax, Y, X + 11 * pt, '^', p);
            line(ax, Y + [-9 9] * pt, [1 1] * (X + 19 * pt), 'Color', p.edge, 'LineWidth', 1.3);
        case 'slide_x'                              % Y fixed: the rail runs along X, beside the node
            triangle(ax, Y - 11 * pt, X, '>', p);
            line(ax, [1 1] * (Y - 19 * pt), X + [-9 9] * pt, 'Color', p.edge, 'LineWidth', 1.3);
    end
end

% Layer 6: nodes. With the rod tool, every node that can be clicked gets a green ring,
% and the one under the mouse is filled in.
for n = 1:numberOfNodes
    X = deformed(n, 1);
    Y = deformed(n, 2);
    picked = (strcmp(view.selKind, 'node') && view.selIndex == n) || ...
        (strcmp(view.tool, 'rod') && view.rodStart == n);
    if picked
        scatter(ax, Y, X, 22^2, p.accent, 'filled', 'MarkerFaceAlpha', 0.22);
    end
    if targets(n)
        if n == view.hover
            scatter(ax, Y, X, 21^2, p.result, 'filled', 'MarkerFaceAlpha', 0.35, ...
                'MarkerEdgeColor', p.result, 'MarkerEdgeAlpha', 0.35, 'LineWidth', 1.6);
        else
            line(ax, Y, X, 'Marker', 'o', 'MarkerSize', 21, 'MarkerFaceColor', 'none', ...
                'MarkerEdgeColor', p.result, 'LineWidth', 1.6, 'LineStyle', 'none');
        end
    end
    face = [1 1 1];
    if strcmp(t.nodes(n).support, 'free')
        face = p.fill;
    end
    edge = p.edge;
    if picked
        edge = p.accent;
    end
    line(ax, Y, X, 'Marker', 'o', 'MarkerSize', 9, 'MarkerFaceColor', face, 'MarkerEdgeColor', edge, ...
        'LineWidth', 1.8, 'LineStyle', 'none');
end

% Layer 7: the force in each rod, written at its middle
if solution.ok && view.showLabels
    for rod = 1:numberOfRods
        middle = mean(deformed(t.rods(rod, :), :), 1);
        colour = colours(rod, :);
        if isequal(colour, p.zero)
            colour = p.ink;
        end
        weight = 'normal';
        if rodPicked && view.selIndex == rod
            weight = 'bold';
        end
        text(ax, middle(2), middle(1), sprintf('%+.2f', forces(rod) / 1e3), ...
            'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', 'FontSize', fontSize - 1, ...
            'Color', colour, 'FontWeight', weight, 'BackgroundColor', 'w', 'EdgeColor', p.line, ...
            'LineWidth', 0.8, 'Margin', 2, 'Clipping', 'on');
    end
end

% Layer 8: load arrows. They grow with the load, but the smallest stays visible.
heaviest = max([t.nodes.load, 0]);
for n = 1:numberOfNodes
    P = t.nodes(n).load;
    if P <= 0
        continue
    end
    len = reach * (0.5 + 0.5 * P / heaviest);
    direction = [cosd(t.nodes(n).load_angle), sind(t.nodes(n).load_angle)];     % [along X, along Y]
    tail = deformed(n, :);
    tip = tail + len * direction;
    arrow(ax, tail + 6 * pt * direction, tip, p.ink, pt);
    spot = tail + (len + 0.045 * extent) * direction;
    text(ax, spot(2), spot(1), sprintf('%g kN', P), 'Color', p.ink, 'FontSize', fontSize, ...
        'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', 'BackgroundColor', p.ground, ...
        'Margin', 1, 'Clipping', 'on');
end

% Layer 9: node names, up and to the right of each node
for n = 1:numberOfNodes
    text(ax, deformed(n, 2) + 9 * pt, deformed(n, 1) - 9 * pt, t.nodes(n).name, 'FontSize', fontSize, ...
        'Color', p.ink, 'FontWeight', 'bold', 'VerticalAlignment', 'bottom', 'Interpreter', 'none', ...
        'Clipping', 'on');
end

if numberOfNodes == 0
    text(ax, 0.5, 0.5, 'Click to place the first node, then click again to draw a rod.', ...
        'Units', 'normalized', 'HorizontalAlignment', 'center', 'Color', p.soft, 'FontSize', fontSize + 1);
end

ax.YDir = 'reverse';                                % X points down
ax.XLim = limitsY;
ax.YLim = limitsX;
grid(ax, 'on');
box(ax, 'on');
ax.Layer = 'bottom';
ax.GridColor = p.line;
ax.GridAlpha = 0.7;
xlabel(ax, 'Y (m)');
ylabel(ax, 'X (m)');
if solution.ok
    heading = sprintf('Deformed truss, displacements ×%.0f', view.scale);
    if view.showLabels
        heading = [heading '      rod forces in kN'];
    end
else
    heading = 'Truss (not solved)';
end
trussui.styleAxes(ax, heading, fontSize);

% The legend costs about 35 ms, so it is left out while a node is dragged
if solution.ok && ~view.dragging
    entries = [line(ax, NaN, NaN, 'Color', p.tension, 'LineWidth', 3.5)
               line(ax, NaN, NaN, 'Color', p.compression, 'LineWidth', 3.5)
               line(ax, NaN, NaN, 'Color', p.zero, 'LineWidth', 3.5)
               line(ax, NaN, NaN, 'Color', p.fill, 'LineStyle', ':', 'LineWidth', 1.2)];
    legend(ax, entries, {'Tension', 'Compression', 'No force', 'Before loading'}, 'Location', 'southwest', ...
        'NumColumns', 2, 'FontSize', fontSize - 1, 'TextColor', p.soft, 'Color', 'w', 'EdgeColor', p.line, ...
        'AutoUpdate', 'off');
end
end

function triangle(ax, x, y, marker, p)
% A support triangle, drawn as a marker so it keeps its size when the view changes
line(ax, x, y, 'Marker', marker, 'MarkerSize', 13, 'MarkerFaceColor', p.line, 'MarkerEdgeColor', p.edge, ...
    'LineWidth', 1.3, 'LineStyle', 'none');
end

function arrow(ax, tail, tip, colour, pt)
% A line from tail to tip with a filled head. tail and tip are [X Y]; pt is the metres in one point.
direction = (tip - tail) / max(norm(tip - tail), eps);
across = [-direction(2), direction(1)];
base = tip - 9 * pt * direction;
line(ax, [tail(2) base(2)], [tail(1) base(1)], 'Color', colour, 'LineWidth', 2);
corners = [tip; base + 4.5 * pt * across; base - 4.5 * pt * across];
patch(ax, corners(:, 2), corners(:, 1), colour, 'EdgeColor', 'none');
end
```

- [ ] **Step 5: Run the tests to verify they pass**

Run: `matlab/run_tests.sh 'DrawTest*'`
Expected: 13 tests passed, exit status 0.

- [ ] **Step 6: Look at the drawing**

```bash
dir=$(mktemp -d)
/Applications/MATLAB_R2026b.app/bin/matlab -batch "cd matlab; f = uifigure('Position', [100 100 800 600]); f.Theme = 'light'; ax = uiaxes(f, 'Position', [10 10 780 580]); drawnow; t = truss.warrenBridge(); t.nodes(9).support = 'slide_x'; s = truss.solve(t); v = struct('deformed', s.coordinates + 100 * reshape(s.q, 2, [])', 'scale', 100, 'selKind', 'rod', 'selIndex', 2, 'tool', 'rod', 'rodStart', 6, 'hover', 0, 'cursor', [0.5 2.2], 'showLabels', true, 'frozen', [], 'fontSize', 10, 'dragging', false); trussui.drawTruss(ax, t, s, v); drawnow; exportapp(f, '$dir/truss.png'); delete(f)" > "$dir/out.txt" 2>&1 < /dev/null; cat "$dir/out.txt"; echo "$dir/truss.png"
```

The command prints the path of a PNG file. Open that file with the Read tool and check it against this list. If an item fails, fix `drawTruss` and rerun the tests.

1. Tension rods are blue, compression rods pink, and thicker rods carry more.
2. Each rod has its force on a white label at its middle, and the dotted undeformed shape is visible behind.
3. The pin at node A is a triangle below the node, the roller at node E is a triangle on a rail below the node, and the roller at node I is a triangle on a rail to the left of the node.
4. The three load arrows point down from nodes B, C and D, each with "10 kN" at its tip.
5. Rod 2 (A to F) has a soft blue halo, node F has a halo, and a dashed line runs from F to a point inside the bridge.
6. Green rings mark nodes C, D, E, H and I, which are not joined to F. Nodes A, B and G have none, because each is already joined to F.
7. The legend sits in the lower left corner and covers no rod.

- [ ] **Step 7: Commit**

```bash
git add matlab/+trussui/styleAxes.m matlab/+trussui/drawTruss.m matlab/tests/DrawTest.m
git commit -m "Draw the truss in MATLAB: rods by force, supports, loads and the rod tool's guides

Co-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>"
```

---

### Task 8: The load-direction plot

**Files:**
- Create: `matlab/+trussui/drawSweep.m`
- Modify: `matlab/tests/DrawTest.m` (add six tests)

**Interfaces:**
- Consumes: `truss.forcesAgainstLoadAngle` (Task 4); `trussui.palette`, `blend`, `stateOf`, `sweptNode` (Task 6); `trussui.styleAxes` (Task 7).
- Produces: `trussui.drawSweep(ax, t, solution, view)`. It reads `view.selKind`, `view.selIndex` and `view.fontSize`.

The plot shows the force in each rod as the load on one node turns through 360°. That node is the selected node if it carries a load, and the first loaded node otherwise. Each curve is blue while the rod is in tension and pink while it is in compression. With more than 8 rods the curves are drawn faint and unlabelled, except the selected rod's.

- [ ] **Step 1: Write the failing tests**

Add these methods inside the `methods (Test)` block of `matlab/tests/DrawTest.m`, after `everyPresetDraws`:

```matlab
        function theSweepPlotsEachRodInTwoColours(tc)
            t = truss.handout();
            solution = truss.solve(t);
            trussui.drawSweep(tc.Axes, t, solution, tc.viewOf(solution));
            tc.verifyEqual(tc.Axes.XLim, [0 360]);
            tc.verifyEqual(char(tc.Axes.YDir), 'normal');
            tc.verifyEqual(tc.count('Type', 'line'), 2 + 2 * 3 + 3);   % zero line, load direction, two per rod, a marker per rod
            labels = get(findobj(tc.Axes, 'Type', 'text'), 'String');
            tc.verifyEqual(sort(labels)', {'Rod 1', 'Rod 2', 'Rod 3'});
            tc.verifyEqual(tc.Axes.Title.String, 'Rod forces as the load on A turns');
            tc.verifyEqual(tc.Axes.XLabel.String, 'Direction α of the load on A (deg, from X towards Y)');
        end

        function theSweepMarksTheForcesAtTheCurrentDirection(tc)
            t = truss.handout();
            solution = truss.solve(t);
            trussui.drawSweep(tc.Axes, t, solution, tc.viewOf(solution));
            markers = findobj(tc.Axes, 'Type', 'line', 'Marker', 'o');
            tc.verifyEqual(sort([markers.YData]), sort(solution.forces' / 1e3), 'RelTol', 1e-9);
            tc.verifyEqual(unique([markers.XData]), 30);
        end

        function theSweepExplainsItselfWhenNoNodeIsLoaded(tc)
            t = truss.handout();
            t.nodes(1).load = 0;
            solution = truss.solve(t);
            trussui.drawSweep(tc.Axes, t, solution, tc.viewOf(solution));
            message = findobj(tc.Axes, 'Type', 'text');
            tc.verifyEqual(strjoin(cellstr(message.String), ' '), ...
                'Put a load on a node to see how the rod forces change as it turns.');
            tc.verifyEqual(char(tc.Axes.Visible), 'off');
            tc.verifyEqual(tc.count('Type', 'line'), 0);
        end

        function theSweepWaitsForAStableTruss(tc)
            t = truss.handout();
            for k = 2:4
                t.nodes(k).support = 'free';
            end
            solution = truss.solve(t);
            trussui.drawSweep(tc.Axes, t, solution, tc.viewOf(solution));
            message = findobj(tc.Axes, 'Type', 'text');
            tc.verifyEqual(strjoin(cellstr(message.String), ' '), ...
                'The rod forces appear here once the truss is stable.');
        end

        function theSweepComesBackAfterAMessage(tc)
            t = truss.handout();
            solution = truss.solve(t);
            unloaded = t;
            unloaded.nodes(1).load = 0;
            trussui.drawSweep(tc.Axes, unloaded, truss.solve(unloaded), tc.viewOf(solution));
            trussui.drawSweep(tc.Axes, t, solution, tc.viewOf(solution));
            tc.verifyEqual(char(tc.Axes.Visible), 'on');
            tc.verifyEqual(tc.count('Type', 'text'), 3);
        end

        function manyRodsAreDrawnFaintExceptTheSelectedOne(tc)
            t = truss.warrenBridge();                    % 15 rods
            solution = truss.solve(t);
            trussui.drawSweep(tc.Axes, t, solution, tc.viewOf(solution));
            tc.verifyEqual(tc.count('Type', 'line', 'Marker', 'o'), 0);
            tc.verifyEqual(tc.count('Type', 'text'), 0);
            trussui.drawSweep(tc.Axes, t, solution, tc.viewOf(solution, 'selKind', 'rod', 'selIndex', 4));
            label = findobj(tc.Axes, 'Type', 'text');
            tc.verifyEqual(label.String, 'Rod 4');
            tc.verifyEqual(tc.count('Type', 'line', 'Marker', 'o'), 1);
            tc.verifyEqual(tc.count('Type', 'line', 'LineWidth', 3), 2);   % its two curves are the thick ones
        end
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `matlab/run_tests.sh 'DrawTest/*Sweep*'`
Expected: 5 tests error with `Unable to resolve the name 'trussui.drawSweep'`, exit status 1. (`manyRodsAreDrawnFaintExceptTheSelectedOne` does not match the pattern; it runs in Step 4.)

- [ ] **Step 3: Write `drawSweep`**

`matlab/+trussui/drawSweep.m`:

```matlab
function drawSweep(ax, t, solution, view)
%DRAWSWEEP Plot the force in each rod as the load on one node turns through 360 degrees.
%   view is the struct that drawTruss takes; selKind, selIndex and fontSize are used.
p = trussui.palette();
fontSize = view.fontSize;
if ~isempty(ax.Legend)
    delete(ax.Legend);
end
cla(ax);
hold(ax, 'on');

node = 0;
if solution.ok
    node = trussui.sweptNode(t, view.selKind, view.selIndex);
end
if node == 0
    if solution.ok
        message = {'Put a load on a node to see how', 'the rod forces change as it turns.'};
    else
        message = {'The rod forces appear here', 'once the truss is stable.'};
    end
    axis(ax, 'off');
    title(ax, '');
    text(ax, 0.5, 0.5, message, 'Units', 'normalized', 'HorizontalAlignment', 'center', ...
        'Color', p.soft, 'FontSize', fontSize + 1);
    return
end
axis(ax, 'on');

loadAngles = linspace(0, 2 * pi, 361);
degrees = rad2deg(loadAngles);
forces = truss.forcesAgainstLoadAngle(t, solution, node, loadAngles) / 1e3;      % kN
now = t.nodes(node).load_angle;
largest = max(abs(solution.forces));
numberOfRods = size(t.rods, 1);
few = numberOfRods <= 8;
pickedRod = 0;
if strcmp(view.selKind, 'rod')
    pickedRod = view.selIndex;
end
peak = max(max(abs(forces(:))), 1e-9);
limits = [-1.15 * peak, 1.25 * peak];

line(ax, [0 360], [0 0], 'Color', p.edge, 'LineWidth', 1);
line(ax, [now now], limits, 'Color', p.soft, 'LineStyle', '--', 'LineWidth', 1);

% Each curve is blue while the rod is in tension and pink while it is in compression
for rod = 1:numberOfRods
    picked = rod == pickedRod;
    strong = few || picked;
    width = 1;
    fade = 0.45;
    if picked
        width = 3;
        fade = 1;
    elseif strong
        width = 2;
        fade = 1;
    end
    tension = forces(rod, :);
    tension(tension < 0) = NaN;
    compression = forces(rod, :);
    compression(compression > 0) = NaN;
    line(ax, degrees, tension, 'Color', trussui.blend(p.ground, p.tension, fade), 'LineWidth', width);
    line(ax, degrees, compression, 'Color', trussui.blend(p.ground, p.compression, fade), 'LineWidth', width);
end

% A marker at the current direction, and each curve named at its peak instead of in a legend,
% so nothing covers the curves
for rod = 1:numberOfRods
    picked = rod == pickedRod;
    if ~(few || picked)
        continue
    end
    colour = p.(trussui.stateOf(solution.forces(rod), largest));
    if isequal(colour, p.zero)
        colour = p.ink;
    end
    line(ax, now, solution.forces(rod) / 1e3, 'Marker', 'o', 'MarkerSize', 7, 'MarkerFaceColor', 'w', ...
        'MarkerEdgeColor', colour, 'LineWidth', 1.8, 'LineStyle', 'none');
    [top, i] = max(forces(rod, :));
    align = 'center';
    if degrees(i) < 20
        align = 'left';
    elseif degrees(i) > 340
        align = 'right';
    end
    weight = 'normal';
    if picked
        weight = 'bold';
    end
    text(ax, degrees(i), top, sprintf('Rod %d', rod), 'HorizontalAlignment', align, ...
        'VerticalAlignment', 'bottom', 'FontSize', fontSize, 'Color', p.ink, 'FontWeight', weight, ...
        'Clipping', 'on');
end

ax.YDir = 'normal';
ax.XLim = [0 360];
ax.YLim = limits;
ax.XTick = 0:45:360;
grid(ax, 'on');
box(ax, 'on');
ax.Layer = 'bottom';
ax.GridColor = p.line;
ax.GridAlpha = 1;
name = t.nodes(node).name;
xlabel(ax, sprintf('Direction α of the load on %s (deg, from X towards Y)', name), 'Interpreter', 'none');
ylabel(ax, 'Axial force N (kN), + = tension');
trussui.styleAxes(ax, sprintf('Rod forces as the load on %s turns', name), fontSize);
end
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `matlab/run_tests.sh 'DrawTest*'`
Expected: 19 tests passed, exit status 0.

- [ ] **Step 5: Commit**

```bash
git add matlab/+trussui/drawSweep.m matlab/tests/DrawTest.m
git commit -m "Plot the rod forces against the load direction in MATLAB

Co-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>"
```

---

### Task 9: The slider row

**Files:**
- Create: `matlab/+trussui/SliderRow.m`
- Test: `matlab/tests/SliderRowTest.m`

**Interfaces:**
- Consumes: nothing from earlier tasks.
- Produces: `row = trussui.SliderRow(parent, label, unit, low, high, start, decimals)`, a handle object that puts a label, a numeric box, a unit and a slider into `parent` (a grid layout; the row takes one cell).
  - `row.Value`: reading gives the current value, also in the middle of a drag. Assigning shows a value without calling `OnChange`. A value outside the range is shown in the box, and the slider stops at its end.
  - `row.OnChange`: function handle called with the new value while the slider moves and when a value is typed.
  - `row.BeforeChange`: function handle called with no arguments once before each drag and before each typed change. The app uses it to store an undo step.
  - `row.Slider`, `row.Field`: the `uislider` and the numeric `uieditfield`, for tests.

A `uislider` reports its old `Value` until the mouse is released, so the row keeps the current value itself. The box has no limits of its own, because a numeric field with limits refuses a value outside them, where the Python app clamps it.

- [ ] **Step 1: Write the failing tests**

`matlab/tests/SliderRowTest.m`:

```matlab
classdef SliderRowTest < matlab.uitest.TestCase
    properties
        Window
        Row
    end

    methods (TestMethodSetup)
        function makeRow(tc)
            tc.Window = uifigure('Position', [100 100 360 120]);
            tc.addTeardown(@() delete(tc.Window));
            grid = uigridlayout(tc.Window, [1 1]);
            tc.Row = trussui.SliderRow(grid, 'E   Young''s modulus', 'GPa', 10, 400, 210, 0);
            setappdata(tc.Window, 'changes', []);
            setappdata(tc.Window, 'befores', 0);
            window = tc.Window;
            tc.Row.OnChange = @(value) setappdata(window, 'changes', [getappdata(window, 'changes'), value]);
            tc.Row.BeforeChange = @() setappdata(window, 'befores', getappdata(window, 'befores') + 1);
            drawnow;
        end
    end

    methods (Test)
        function itStartsAtItsStartingValue(tc)
            tc.verifyEqual(tc.Row.Value, 210);
            tc.verifyEqual(tc.Row.Field.Value, 210);
            tc.verifyEqual(tc.Row.Slider.Limits, [10 400]);
            tc.verifyEqual(tc.Row.Field.ValueDisplayFormat, '%.0f');
        end

        function aDragReportsEveryMoveButAsksForOneUndoStep(tc)
            tc.drag(tc.Row.Slider, 210, 300);
            changes = getappdata(tc.Window, 'changes');
            tc.verifyGreaterThan(numel(changes), 1);
            tc.verifyEqual(changes(end), 300, 'AbsTol', 5);
            tc.verifyEqual(getappdata(tc.Window, 'befores'), 1);
            tc.verifyEqual(tc.Row.Value, changes(end));
            tc.verifyEqual(tc.Row.Field.Value, changes(end));
        end

        function twoDragsAreTwoUndoSteps(tc)
            tc.drag(tc.Row.Slider, 210, 300);
            tc.drag(tc.Row.Slider, tc.Row.Value, 100);
            tc.verifyEqual(getappdata(tc.Window, 'befores'), 2);
        end

        function aTypedValueMovesTheSlider(tc)
            tc.type(tc.Row.Field, 120);
            tc.verifyEqual(tc.Row.Value, 120);
            tc.verifyEqual(tc.Row.Slider.Value, 120);
            tc.verifyEqual(getappdata(tc.Window, 'changes'), 120);
            tc.verifyEqual(getappdata(tc.Window, 'befores'), 1);
        end

        function aTypedValueIsClampedToTheRange(tc)
            tc.type(tc.Row.Field, 1000);
            tc.verifyEqual(tc.Row.Value, 400);
            tc.verifyEqual(tc.Row.Field.Value, 400);
            tc.type(tc.Row.Field, -5);
            tc.verifyEqual(tc.Row.Value, 10);
        end

        function typingTheSameValueChangesNothing(tc)
            tc.type(tc.Row.Field, 210);
            tc.verifyEmpty(getappdata(tc.Window, 'changes'));
            tc.verifyEqual(getappdata(tc.Window, 'befores'), 0);
        end

        function assigningAValueIsSilent(tc)
            tc.Row.Value = 50;
            tc.verifyEqual(tc.Row.Value, 50);
            tc.verifyEqual(tc.Row.Slider.Value, 50);
            tc.verifyEqual(tc.Row.Field.Value, 50);
            tc.verifyEmpty(getappdata(tc.Window, 'changes'));
            tc.verifyEqual(getappdata(tc.Window, 'befores'), 0);
        end

        function anAssignedValueOutsideTheRangeIsKept(tc)
            % A truss file can hold E = 500 GPa: the box shows it and the slider stops at its end
            tc.Row.Value = 500;
            tc.verifyEqual(tc.Row.Value, 500);
            tc.verifyEqual(tc.Row.Field.Value, 500);
            tc.verifyEqual(tc.Row.Slider.Value, 400);
        end
    end
end
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `matlab/run_tests.sh 'SliderRowTest*'`
Expected: every test errors in its setup with `Unable to resolve the name 'trussui.SliderRow'`, exit status 1.

- [ ] **Step 3: Write the class**

`matlab/+trussui/SliderRow.m`:

```matlab
classdef SliderRow < handle
    %SLIDERROW A labelled slider with a box to type the value in.
    %   The row takes one cell of its parent grid: a label, the box and a unit above the slider.

    properties
        Label
        Field
        Unit
        Slider
        OnChange = @(value) []          % called with the new value while the slider moves or a value is typed
        BeforeChange = @() []           % called once before each drag, typed change or click on the track
    end

    properties (Dependent)
        Value                           % assigning shows a value without calling OnChange
    end

    properties (Access = private)
        Current                         % a uislider reports its old Value until the mouse is released
        Dragging = false
    end

    methods
        function row = SliderRow(parent, label, unit, low, high, start, decimals)
            grid = uigridlayout(parent, [2 3]);
            grid.RowHeight = {22, 24};
            grid.ColumnWidth = {'1x', 70, 34};
            grid.Padding = [0 0 0 0];
            grid.RowSpacing = 2;
            grid.ColumnSpacing = 6;
            grid.BackgroundColor = parent.BackgroundColor;
            row.Label = uilabel(grid, 'Text', label);
            row.Field = uieditfield(grid, 'numeric', 'Value', start, 'HorizontalAlignment', 'right', ...
                'ValueDisplayFormat', sprintf('%%.%df', decimals));
            row.Unit = uilabel(grid, 'Text', unit);
            row.Slider = uislider(grid, 'Limits', [low high], 'Value', start, 'MajorTicks', [], 'MinorTicks', []);
            row.Slider.Layout.Row = 2;
            row.Slider.Layout.Column = [1 3];
            row.Current = start;
            row.Slider.ValueChangingFcn = @(~, event) row.moved(event.Value);
            row.Slider.ValueChangedFcn = @(~, event) row.released(event.Value);
            row.Field.ValueChangedFcn = @(~, event) row.typed(event.Value);
        end

        function value = get.Value(row)
            value = row.Current;
        end

        function set.Value(row, value)
            row.Current = value;
            row.Field.Value = value;
            if ~row.Dragging                % leave the knob alone while the mouse holds it
                row.Slider.Value = min(max(value, row.Slider.Limits(1)), row.Slider.Limits(2));
            end
        end
    end

    methods (Access = private)
        function moved(row, value)
            if ~row.Dragging
                row.Dragging = true;
                row.BeforeChange();
            end
            row.Current = value;
            row.Field.Value = value;
            row.OnChange(value);
        end

        function released(row, value)
            if ~row.Dragging                % a click on the track, with no drag before it
                row.BeforeChange();
            end
            row.Dragging = false;
            row.Current = value;
            row.Field.Value = value;
            row.OnChange(value);
        end

        function typed(row, value)
            % A typed value is clamped to the slider's range
            value = min(max(value, row.Slider.Limits(1)), row.Slider.Limits(2));
            row.Field.Value = value;
            if value == row.Current
                return
            end
            row.BeforeChange();
            row.Current = value;
            row.Slider.Value = value;
            row.OnChange(value);
        end
    end
end
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `matlab/run_tests.sh 'SliderRowTest*'`
Expected: 8 tests passed, exit status 0.

- [ ] **Step 5: Commit**

```bash
git add matlab/+trussui/SliderRow.m matlab/tests/SliderRowTest.m
git commit -m "Add a slider row with a value box for the MATLAB editor

Co-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>"
```

---

### Task 10: The editor window, live updates, presets and undo

**Files:**
- Create: `matlab/TrussEditor.m`
- Test: `matlab/tests/EditorTest.m`

**Interfaces:**
- Consumes: `truss.handout`, `truss.presets`, `truss.solve` (Tasks 2, 3); `trussui.palette`, `trussui.tools`, `trussui.stateOf` (Task 6); `trussui.drawTruss`, `trussui.drawSweep` (Tasks 7, 8); `trussui.SliderRow` (Task 9).
- Produces: the class `TrussEditor`, started with `TrussEditor` or `app = TrussEditor()`.
  - State, readable from outside: `T`, `Solution`, `Deformed`, `PresetName`, `HandoutLive`, `CurrentFile`, `UndoStack`, `RedoStack`, `Tool`, `SelKind`, `SelIndex`, `RodStart`, `Hover`, `Cursor`, `Drag`, `FrozenView`, `GridStep`, `MetresPerPixel`, `ViewLimits` (struct with `x` and `y`, each `[low high]` in m), `LayoutShape`, `FontSize`.
  - Widgets, readable from outside: `Figure`, `Sidebar`, `PlotGrid`, `TrussAxes`, `SweepPanel`, `SweepAxes`, `ToolButtons` (struct with fields `select`, `node`, `rod`, `delete`), `UndoButton`, `RedoButton`, `HintLabel`, `StatusLabel`, `CountLabel`, `PresetDropDown`, `OpenButton`, `SaveButton`, `ClearButton`, `TrussCard`, `HandoutGrid`, `LSlider`, `ThetaSlider`, `ESlider`, `SSlider`, `ScaleSlider` (all `trussui.SliderRow`), `ShowLabels`, `ShowSweep`, `Snap`, `ResultsGrid`, `SummaryLabel`, `RodTable`, `SupportTable`.
  - Methods: `requestUpdate()`, `solveNow()` (solves and sets `Solution` and `Deformed` without drawing), `dragging()` (true once a pressed node has moved), `setLayout(area)`, `setTool(tool)`, `checkpoint()`, `undo()`, `redo()`, `loadPreset(name)`, `setTruss(t)`, `geometryEdited()`, `fitDeformationScale()`, `paint(button, chosen)`, `card(parent, row, heading, rows)`.

Every change ends in `requestUpdate`. It runs `refresh` (solve, draw, fill the tables, show the status) and then `drawnow`, which lets MATLAB run the callbacks that arrived in the meantime. Such a callback calls `requestUpdate` again while the first call is still running. The inner call only sets `Pending` and returns, and the outer call then runs `refresh` once more. A drag therefore never builds a queue of redraws, and no mouse-up event is lost.

The window manager on the development Mac resizes windows on its own, so the tests never rely on the window's size. `setLayout` takes the plot area's size as an argument for that reason: a test gives the size itself.

- [ ] **Step 1: Write the failing tests**

`matlab/tests/EditorTest.m`:

```matlab
classdef EditorTest < matlab.uitest.TestCase
    properties
        App
    end

    methods (TestMethodSetup)
        function openTheEditor(tc)
            tc.App = TrussEditor();
            tc.addTeardown(@() delete(tc.App));
        end
    end

    methods (Test)
        % ---------------------------------------------------------- window, presets, sliders, undo

        function itOpensOnTheHandoutTruss(tc)
            app = tc.App;
            tc.verifyEqual(app.PresetName, 'Three-rod truss (handout)');
            tc.verifyEqual(app.PresetDropDown.Value, 'Three-rod truss (handout)');
            tc.verifyTrue(app.Solution.ok);
            tc.verifyEqual(app.RodTable.Data, { ...
                '1 AB', '+6.072', '+60.72', 'tension'
                '2 AC', '+5.073', '+50.73', 'tension'
                '3 AD', '-0.999', '-9.99', 'compression'});
            tc.verifyEqual(app.SupportTable.Data(:, 1)', {'B', 'C', 'D'});
            summary = app.SummaryLabel.Text;
            tc.verifyTrue(startsWith(summary{1}, 'Most tension') && endsWith(summary{1}, '+6.072 kN  rod 1'));
            tc.verifyTrue(startsWith(summary{2}, 'Most compression') && endsWith(summary{2}, '-0.999 kN  rod 3'));
            tc.verifyTrue(startsWith(summary{3}, 'Largest movement') && endsWith(summary{3}, 'mm  node A'));
            tc.verifyEqual(app.StatusLabel.Text, '●  Stable');
            tc.verifyEqual(app.CountLabel.Text, '4 nodes   ·   3 rods   ·   grid 0.05 m');
            tc.verifyEqual(app.ScaleSlider.Value, 300);
            tc.verifyEqual(app.Deformed, app.Solution.coordinates + 300 * reshape(app.Solution.q, 2, [])', 'AbsTol', 1e-12);
            tc.verifyEqual(app.Tool, 'select');
            tc.verifyTrue(app.ToolButtons.select.Value);
            tc.verifyEqual(app.TrussAxes.Title.String, 'Deformed truss, displacements ×300      rod forces in kN');
            tc.verifyEqual(app.SweepAxes.Title.String, 'Rod forces as the load on A turns');
            tc.verifyEqual(app.HintLabel.Text, 'Click a node or a rod to edit it. Drag a node to move it.');
        end

        function choosingAPresetLoadsIt(tc)
            app = tc.App;
            tc.choose(app.PresetDropDown, 'Warren bridge');
            tc.verifyEqual(app.PresetName, 'Warren bridge');
            tc.verifySize(app.T.nodes, [9 1]);
            tc.verifySize(app.T.rods, [15 2]);
            tc.verifyFalse(app.HandoutLive);
            tc.verifyEqual(char(app.HandoutGrid.Visible), 'off');
            tc.verifyEqual(app.SelKind, '');
            tc.verifySize(app.RodTable.Data, [15 4]);
            tc.verifyTrue(ismember(app.ScaleSlider.Value, [1 2 5 10 20 50 100 200 300 500 1000 2000]));
            tc.verifyEqual(app.CountLabel.Text, '9 nodes   ·   15 rods   ·   grid 0.1 m');
        end

        function comingBackToTheHandoutTrussBringsItsSlidersBack(tc)
            app = tc.App;
            tc.choose(app.PresetDropDown, 'Cantilever');
            tc.choose(app.PresetDropDown, 'Three-rod truss (handout)');
            tc.verifyTrue(app.HandoutLive);
            tc.verifyEqual(char(app.HandoutGrid.Visible), 'on');
            tc.verifyEqual(app.ScaleSlider.Value, 300);
            tc.verifyEqual({app.SelKind, app.SelIndex}, {'node', 1});
        end

        function choosingCustomTrussKeepsThePreset(tc)
            app = tc.App;
            tc.choose(app.PresetDropDown, 'Custom truss');
            tc.verifyEqual(app.PresetName, 'Three-rod truss (handout)');
            tc.verifyEqual(app.PresetDropDown.Value, 'Three-rod truss (handout)');
            tc.verifyEmpty(app.UndoStack);
        end

        function theMaterialSlidersChangeTheSolution(tc)
            app = tc.App;
            before = app.Solution.q(1);
            tc.type(app.ESlider.Field, 105);
            tc.verifyEqual(app.T.E, 105);
            tc.verifyEqual(app.Solution.q(1), 2 * before, 'RelTol', 1e-9);
            tc.type(app.SSlider.Field, 2);
            tc.verifyEqual(app.T.S, 2);
            tc.verifyEqual(app.Solution.q(1), before, 'RelTol', 1e-9);
        end

        function draggingASliderUpdatesTheTruss(tc)
            app = tc.App;
            tc.drag(app.ESlider.Slider, 210, 300);
            tc.verifyEqual(app.T.E, 300, 'AbsTol', 5);
            tc.verifyEqual(app.T.E, app.ESlider.Value);
        end

        function theHandoutSlidersReshapeTheTruss(tc)
            app = tc.App;
            tc.type(app.LSlider.Field, 2);
            tc.verifyEqual([app.T.nodes.X], [2 0 0 0]);
            tc.verifyEqual([app.T.nodes.Y], [0 -2 0 2], 'AbsTol', 1e-12);
            tc.type(app.ThetaSlider.Field, 30);
            tc.verifyEqual(app.T.nodes(4).Y, 2 * tand(30), 'AbsTol', 1e-12);
            tc.verifyTrue(app.HandoutLive);
            tc.verifyEqual(app.PresetName, 'Three-rod truss (handout)');
        end

        function theDeformationScaleChangesTheDrawingOnly(tc)
            app = tc.App;
            forces = app.Solution.forces;
            tc.type(app.ScaleSlider.Field, 1000);
            tc.verifyEqual(app.Deformed, app.Solution.coordinates + 1000 * reshape(app.Solution.q, 2, [])', 'AbsTol', 1e-12);
            tc.verifyEqual(app.Solution.forces, forces);
            tc.verifyEqual(app.TrussAxes.Title.String, 'Deformed truss, displacements ×1000      rod forces in kN');
            tc.verifyEmpty(app.UndoStack);
        end

        function theToolButtonsSwitchTools(tc)
            app = tc.App;
            p = trussui.palette();
            tc.press(app.ToolButtons.rod);
            tc.verifyEqual(app.Tool, 'rod');
            tc.verifyTrue(app.ToolButtons.rod.Value);
            tc.verifyFalse(app.ToolButtons.select.Value);
            tc.verifyEqual(app.ToolButtons.rod.BackgroundColor, p.accent);
            tc.verifyEqual(app.ToolButtons.select.BackgroundColor, p.panel);
            tc.verifyEqual(app.HintLabel.Text, 'Click a ringed node, then a second one or an empty spot, to join them.');
            tc.press(app.ToolButtons.rod);                  % pressing the chosen tool again keeps it
            tc.verifyTrue(app.ToolButtons.rod.Value);
            tc.verifyEqual(app.Tool, 'rod');
        end

        function theViewBoxesChangeTheDrawing(tc)
            app = tc.App;
            tc.choose(app.ShowLabels, false);
            tc.verifyEqual(app.TrussAxes.Title.String, 'Deformed truss, displacements ×300');
            tc.choose(app.ShowSweep, false);
            tc.verifyEqual(char(app.SweepPanel.Visible), 'off');
            tc.verifyEqual(app.PlotGrid.ColumnWidth, {'1x', 0});
            tc.choose(app.ShowSweep, true);
            tc.verifyEqual(char(app.SweepPanel.Visible), 'on');
            tc.choose(app.Snap, false);
            tc.verifyEqual(app.CountLabel.Text, '4 nodes   ·   3 rods');
        end

        function thePlotsSitSideBySideOrStacked(tc)
            app = tc.App;
            app.setLayout([900 500]);
            tc.verifyEqual(app.LayoutShape, 'wide');
            tc.verifyEqual([app.SweepPanel.Layout.Row, app.SweepPanel.Layout.Column], [1 2]);
            tc.verifyEqual(app.PlotGrid.ColumnWidth, {'1.45x', '1x'});
            tc.verifyEqual(app.FontSize, 9);                % a small plot area takes a smaller font
            app.setLayout([500 700]);
            tc.verifyEqual(app.LayoutShape, 'tall');
            tc.verifyEqual([app.SweepPanel.Layout.Row, app.SweepPanel.Layout.Column], [2 1]);
            tc.verifyEqual(app.PlotGrid.RowHeight, {'1.45x', '1x'});
            app.setLayout([900 700]);
            tc.verifyEqual(app.LayoutShape, 'wide');
            tc.verifyEqual(app.FontSize, 10);
        end

        function aPresetChangeCanBeUndoneAndRedone(tc)
            app = tc.App;
            tc.verifyEqual(char(app.UndoButton.Enable), 'off');
            app.loadPreset('Cantilever');
            tc.verifyEqual(char(app.UndoButton.Enable), 'on');
            app.undo();
            tc.verifyEqual(app.PresetName, 'Three-rod truss (handout)');
            tc.verifySize(app.T.nodes, [4 1]);
            tc.verifyTrue(app.HandoutLive);
            tc.verifyEqual(char(app.RedoButton.Enable), 'on');
            app.redo();
            tc.verifyEqual(app.PresetName, 'Cantilever');
            tc.verifySize(app.T.nodes, [8 1]);
        end

        function oneSliderDragIsOneUndoStep(tc)
            app = tc.App;
            tc.drag(app.ESlider.Slider, 210, 300);
            tc.verifyNumElements(app.UndoStack, 1);
            tc.press(app.UndoButton);
            tc.verifyEqual(app.T.E, 210);
            tc.verifyEqual(app.ESlider.Value, 210);
            tc.press(app.RedoButton);
            tc.verifyEqual(app.T.E, 300, 'AbsTol', 5);
        end

        function undoBringsBackTheHandoutSliders(tc)
            app = tc.App;
            tc.type(app.LSlider.Field, 2);
            app.undo();
            tc.verifyEqual(app.LSlider.Value, 1);
            tc.verifyEqual(app.T.nodes(1).X, 1);
        end

        function undoWithNothingToUndoDoesNothing(tc)
            app = tc.App;
            app.undo();
            app.redo();
            tc.verifySize(app.T.nodes, [4 1]);
            tc.verifyEmpty(app.RedoStack);
        end

        function aNewChangeEmptiesTheRedoStack(tc)
            app = tc.App;
            app.loadPreset('Cantilever');
            app.undo();
            app.loadPreset('Warren bridge');
            tc.verifyEmpty(app.RedoStack);
        end

        function aTrussThatCannotBeSolvedSaysWhy(tc)
            app = tc.App;
            t = truss.handout();
            for k = 2:4
                t.nodes(k).support = 'free';
            end
            app.setTruss(t);
            p = trussui.palette();
            tc.verifyEqual(app.StatusLabel.Text, '●  No supports: pin at least one node.');
            tc.verifyEqual(app.StatusLabel.FontColor, p.hot);
            tc.verifyEqual(app.Deformed, app.Solution.coordinates);
            tc.verifyEqual(app.SummaryLabel.Text, 'No solution yet.');
            tc.verifyEqual(app.RodTable.Data(:, 2)', {'—', '—', '—'});
            tc.verifySize(app.SupportTable.Data, [0 3]);
            tc.verifyEqual(app.TrussAxes.Title.String, 'Truss (not solved)');
            tc.verifyEqual(app.PresetName, 'Custom truss');
            tc.verifyFalse(app.HandoutLive);
        end

        function aNoteAboutALooseNodeIsShownInTheStatus(tc)
            app = tc.App;
            app.setTruss(truss.addNode(truss.handout(), 2, 2));
            tc.verifyEqual(app.StatusLabel.Text, '●  Stable  Node E is not joined to any rod.');
        end
    end
end
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `matlab/run_tests.sh 'EditorTest*'`
Expected: every test errors in its setup with `Unrecognized function or variable 'TrussEditor'`, exit status 1.

- [ ] **Step 3: Write the app**

`matlab/TrussEditor.m`:

```matlab
classdef TrussEditor < handle
    %TRUSSEDITOR Build a 2D truss with the mouse and see the stiffness-method solution live.
    %   Start from the handout's three-rod truss, then change anything: drag nodes, add or delete
    %   nodes and rods, set supports and loads, and adjust E and S. The solution, the deformed
    %   shape and the rod forces update after every change. The solver is in the +truss package.
    %
    %   Run with:  TrussEditor
    %
    %   Tools (keys in brackets):  Select [V]   Add node [N]   Add rod [R]   Delete [X]
    %   Also:  Delete removes the selection, Esc cancels, Ctrl+Z / Ctrl+Y undo and redo,
    %          Ctrl+S / Ctrl+O save and open a truss file.

    properties (SetAccess = private)
        % ---- the truss and what is shown of it
        T                               % the truss: a struct, see the +truss package
        Solution
        Deformed = zeros(0, 2)          % where the nodes are drawn: [X Y] rows in m
        PresetName = 'Three-rod truss (handout)'
        HandoutLive = true              % L and θ reshape the truss until its geometry is edited by hand
        CurrentFile = ''
        UndoStack = {}
        RedoStack = {}

        % ---- editing state
        Tool = 'select'
        SelKind = 'node'                % the selection: '', 'node' or 'rod'
        SelIndex = 1
        RodStart = 0                    % first node picked with the rod tool
        Hover = 0                       % node under the mouse while the rod tool is active
        Cursor = []                     % mouse position [X Y] in m
        Drag = []                       % the node drag in progress: node, start, press, moved
        FrozenView = []                 % the view is held still while a node is dragged
        GridStep = 0.05
        MetresPerPixel = 0.01
        ViewLimits = struct('x', [0 1], 'y', [0 1])     % the truss plot's limits in m
        LayoutShape = ''                % 'wide' or 'tall'
        FontSize = 10

        % ---- widgets
        Figure
        Sidebar
        PlotGrid
        TrussAxes
        SweepPanel
        SweepAxes
        ToolButtons = struct()
        UndoButton
        RedoButton
        HintLabel
        StatusLabel
        CountLabel
        PresetDropDown
        OpenButton
        SaveButton
        ClearButton
        TrussCard
        HandoutGrid
        LSlider
        ThetaSlider
        ESlider
        SSlider
        ScaleSlider
        ShowLabels
        ShowSweep
        Snap
        ResultsGrid
        SummaryLabel
        RodTable
        SupportTable
    end

    properties (Access = private)
        Pending = false                 % a change is waiting to be shown
        Updating = false                % an update is running
        LayoutKey = ''
        HandoutShown = true
        TableStates = {}
    end

    methods
        function app = TrussEditor()
            app.T = truss.handout();
            app.Solution = truss.solve(app.T);
            app.buildWindow();
            drawnow;                    % the layout must settle before the plots are fitted to it
            app.setLayout();
            app.requestUpdate();
            if nargout == 0
                clear app
            end
        end

        function delete(app)
            if ~isempty(app.Figure) && isvalid(app.Figure)
                delete(app.Figure);
            end
        end

        % ------------------------------------------------------------ updating

        function requestUpdate(app)
            % Slider drags, mouse moves and window resizes fire many events. A request that
            % arrives while an update runs is only noted, and the running update goes round again.
            app.Pending = true;
            if app.Updating
                return
            end
            app.Updating = true;
            try
                while app.Pending && isvalid(app.Figure)
                    app.Pending = false;
                    app.refresh();
                    drawnow limitrate
                end
            catch problem
                app.Updating = false;
                rethrow(problem);
            end
            app.Updating = false;
        end

        function refresh(app)
            app.solveNow();
            app.draw();
            if ~app.dragging()          % the tables are refilled when a drag ends
                app.showResults();
            end
            app.showStatus();
        end

        function solveNow(app)
            % A selection can outlive what it pointed at (undo, delete): drop it if so
            if (strcmp(app.SelKind, 'node') && app.SelIndex > numel(app.T.nodes)) || ...
                    (strcmp(app.SelKind, 'rod') && app.SelIndex > size(app.T.rods, 1))
                app.SelKind = '';
                app.SelIndex = 0;
            end
            app.Solution = truss.solve(app.T);
            app.Deformed = app.Solution.coordinates;
            if app.Solution.ok
                app.Deformed = app.Deformed + app.ScaleSlider.Value * reshape(app.Solution.q, 2, [])';
            end
        end

        function yes = dragging(app)
            % True once a pressed node has moved. A press that has not moved yet is still a click.
            yes = ~isempty(app.Drag) && app.Drag.moved;
        end

        function draw(app)
            v = struct('deformed', app.Deformed, 'scale', app.ScaleSlider.Value, ...
                'selKind', app.SelKind, 'selIndex', app.SelIndex, 'tool', app.Tool, ...
                'rodStart', app.RodStart, 'hover', app.Hover, 'cursor', app.Cursor, ...
                'showLabels', app.ShowLabels.Value, 'frozen', app.FrozenView, ...
                'fontSize', app.FontSize, 'dragging', app.dragging());
            info = trussui.drawTruss(app.TrussAxes, app.T, app.Solution, v);
            app.GridStep = info.gridStep;
            app.MetresPerPixel = info.mpp;
            app.ViewLimits = struct('x', info.limitsX, 'y', info.limitsY);
            if app.ShowSweep.Value
                trussui.drawSweep(app.SweepAxes, app.T, app.Solution, v);
            end
        end

        function showResults(app)
            p = trussui.palette();
            t = app.T;
            solution = app.Solution;
            forces = solution.forces;
            largest = max([abs(forces); 0]);
            numberOfRods = size(t.rods, 1);

            if solution.ok
                movement = hypot(solution.q(1:2:end), solution.q(2:2:end));
                [most, mover] = max(movement);
                lines = cell(3, 1);
                [top, rod] = max(forces);
                if strcmp(trussui.stateOf(top, largest), 'tension')
                    lines{1} = sprintf('%-16s %+8.3f kN  rod %d', 'Most tension', top / 1e3, rod);
                else
                    lines{1} = sprintf('%-16s     none', 'Most tension');
                end
                [bottom, rod] = min(forces);
                if strcmp(trussui.stateOf(bottom, largest), 'compression')
                    lines{2} = sprintf('%-16s %+8.3f kN  rod %d', 'Most compression', bottom / 1e3, rod);
                else
                    lines{2} = sprintf('%-16s     none', 'Most compression');
                end
                lines{3} = sprintf('Largest movement %8.4f mm  node %s', most * 1e3, t.nodes(mover).name);
                app.SummaryLabel.Text = lines;
            else
                app.SummaryLabel.Text = 'No solution yet.';
            end

            % One row per rod, coloured by its state
            data = cell(numberOfRods, 4);
            states = cell(numberOfRods, 1);
            for rod = 1:numberOfRods
                name = sprintf('%d %s%s', rod, t.nodes(t.rods(rod, 1)).name, t.nodes(t.rods(rod, 2)).name);
                if solution.ok
                    states{rod} = trussui.stateOf(forces(rod), largest);
                    shown = states{rod};
                    if strcmp(shown, 'zero')
                        shown = '—';
                    end
                    data(rod, :) = {name, sprintf('%+.3f', forces(rod) / 1e3), ...
                        sprintf('%+.2f', solution.stresses(rod) / 1e6), shown};
                else
                    states{rod} = 'zero';
                    data(rod, :) = {name, '—', '—', '—'};
                end
            end
            if ~isequal(app.RodTable.Data, data)
                app.RodTable.Data = data;
            end
            if ~isequal(app.TableStates, states)
                app.TableStates = states;
                removeStyle(app.RodTable);
                colours = struct('tension', p.tension, 'compression', p.compression, 'zero', p.soft);
                kinds = fieldnames(colours);
                for k = 1:numel(kinds)
                    rows = find(strcmp(states, kinds{k}));
                    if ~isempty(rows)
                        addStyle(app.RodTable, uistyle('FontColor', colours.(kinds{k})), 'row', rows);
                    end
                end
            end
            if strcmp(app.SelKind, 'rod')
                app.RodTable.Selection = app.SelIndex;
            else
                app.RodTable.Selection = [];
            end

            % One row per support, with the reaction in each fixed direction
            supported = find(~strcmp({t.nodes.support}, 'free'));
            data = cell(numel(supported), 3);
            for row = 1:numel(supported)
                n = supported(row);
                fixed = truss.supports(t.nodes(n).support);
                cells = {'—', '—'};
                for i = 1:2
                    if fixed(i) && solution.ok
                        cells{i} = sprintf('%+.3f', solution.R(2 * n - 2 + i) / 1e3);
                    end
                end
                data(row, :) = [{t.nodes(n).name}, cells];
            end
            if ~isequal(app.SupportTable.Data, data)
                app.SupportTable.Data = data;
            end

            % The tables grow with their rows
            heights = {54, 34 + 28 * min(max(numberOfRods, 1), 30), 34 + 28 * min(max(numel(supported), 1), 8), 34};
            if ~isequal(app.ResultsGrid.RowHeight, heights)
                app.ResultsGrid.RowHeight = heights;
            end
        end

        function showStatus(app)
            p = trussui.palette();
            solution = app.Solution;
            if solution.ok
                app.StatusLabel.Text = strtrim(['●  Stable  ' strjoin(solution.notes, '  ')]);
                app.StatusLabel.FontColor = p.result;
            else
                app.StatusLabel.Text = ['●  ' solution.message];
                app.StatusLabel.FontColor = p.hot;
            end
            count = sprintf('%d nodes   ·   %d rods', numel(app.T.nodes), size(app.T.rods, 1));
            if app.Snap.Value
                count = sprintf('%s   ·   grid %g m', count, app.GridStep);
            end
            app.CountLabel.Text = count;

            list = trussui.tools();
            app.HintLabel.Text = list{strcmp(list(:, 1), app.Tool), 4};
            for k = 1:size(list, 1)
                chosen = strcmp(list{k, 1}, app.Tool);
                app.ToolButtons.(list{k, 1}).Value = chosen;
                app.paint(app.ToolButtons.(list{k, 1}), chosen);
            end
            app.UndoButton.Enable = ~isempty(app.UndoStack);
            app.RedoButton.Enable = ~isempty(app.RedoStack);
            app.ESlider.Value = app.T.E;
            app.SSlider.Value = app.T.S;
            app.PresetDropDown.Value = app.PresetName;
            if app.HandoutShown ~= app.HandoutLive
                app.HandoutShown = app.HandoutLive;
                app.HandoutGrid.Visible = app.HandoutLive;
                if app.HandoutLive
                    app.TrussCard.RowHeight{3} = 'fit';
                else
                    app.TrussCard.RowHeight{3} = 0;
                end
            end
        end

        function paint(~, button, chosen)
            % A state button filled with the accent colour when it is the chosen one
            p = trussui.palette();
            if chosen
                button.BackgroundColor = p.accent;
                button.FontColor = [1 1 1];
            else
                button.BackgroundColor = p.panel;
                button.FontColor = p.ink;
            end
        end

        % ------------------------------------------------------------ layout

        function setLayout(app, area)
            % Pick the plot arrangement from the shape of the plot area, and the font size from
            % its size. area is [width height] in pixels, taken from the window when left out.
            if nargin < 2
                area = app.Figure.Position(3:4) - [354 92];     % without the sidebar, toolbar and status line
            end
            shape = 'tall';
            if area(1) >= 1.25 * area(2)
                shape = 'wide';
            end
            app.LayoutShape = shape;
            app.FontSize = 10;
            if min(area) < 520
                app.FontSize = 9;
            end
            key = shape;
            if ~app.ShowSweep.Value
                key = 'single';
            end
            if strcmp(key, app.LayoutKey)
                return
            end
            app.LayoutKey = key;
            grid = app.PlotGrid;
            switch key
                case 'wide'             % side by side
                    app.SweepPanel.Layout.Row = 1;
                    app.SweepPanel.Layout.Column = 2;
                    grid.ColumnWidth = {'1.45x', '1x'};
                    grid.RowHeight = {'1x', 0};
                    grid.ColumnSpacing = 10;
                    grid.RowSpacing = 0;
                case 'tall'             % one above the other
                    app.SweepPanel.Layout.Row = 2;
                    app.SweepPanel.Layout.Column = 1;
                    grid.ColumnWidth = {'1x', 0};
                    grid.RowHeight = {'1.45x', '1x'};
                    grid.ColumnSpacing = 0;
                    grid.RowSpacing = 10;
                otherwise               % the load direction plot is hidden
                    grid.ColumnWidth = {'1x', 0};
                    grid.RowHeight = {'1x', 0};
                    grid.ColumnSpacing = 0;
                    grid.RowSpacing = 0;
            end
            app.SweepPanel.Visible = app.ShowSweep.Value;
            drawnow;                    % the axes must have their new size before the truss is fitted
        end

        function resized(app)
            if isempty(app.PlotGrid)
                return
            end
            app.setLayout();
            drawnow;
            app.requestUpdate();
        end

        function viewChanged(app)
            app.setLayout();
            app.requestUpdate();
        end

        % ------------------------------------------------------------ tools

        function setTool(app, tool)
            app.Tool = tool;
            app.RodStart = 0;
            app.Hover = 0;
            app.requestUpdate();
        end

        % ------------------------------------------------------------ undo and presets

        function state = snapshot(app)
            state = struct('truss', app.T, 'live', app.HandoutLive, 'L', app.LSlider.Value, ...
                'theta', app.ThetaSlider.Value, 'preset', app.PresetName);
        end

        function checkpoint(app)
            % Remember the truss as it is now, so the next change can be undone
            state = app.snapshot();
            if isempty(app.UndoStack) || ~isequal(app.UndoStack{end}, state)
                app.UndoStack{end + 1} = state;
                if numel(app.UndoStack) > 200
                    app.UndoStack(1) = [];
                end
            end
            app.RedoStack = {};
        end

        function restore(app, state)
            app.T = state.truss;
            app.LSlider.Value = state.L;
            app.ThetaSlider.Value = state.theta;
            app.PresetName = state.preset;
            app.HandoutLive = state.live;
            app.SelKind = '';
            app.SelIndex = 0;
            app.RodStart = 0;
            app.requestUpdate();
        end

        function undo(app)
            current = app.snapshot();
            while ~isempty(app.UndoStack)
                state = app.UndoStack{end};
                app.UndoStack(end) = [];
                if ~isequal(state, current)         % skip steps that changed nothing
                    app.RedoStack{end + 1} = current;
                    app.restore(state);
                    return
                end
            end
            app.requestUpdate();
        end

        function redo(app)
            if isempty(app.RedoStack)
                return
            end
            app.UndoStack{end + 1} = app.snapshot();
            state = app.RedoStack{end};
            app.RedoStack(end) = [];
            app.restore(state);
        end

        function presetChosen(app, name, previous)
            if strcmp(name, 'Custom truss')         % a label for an edited truss, not a preset to load
                app.PresetDropDown.Value = previous;
                return
            end
            app.loadPreset(name);
        end

        function loadPreset(app, name)
            [names, makers] = truss.presets();
            app.checkpoint();
            app.PresetName = name;
            app.T = makers{strcmp(names, name)}();
            app.HandoutLive = strcmp(name, names{1});
            app.SelKind = '';
            app.SelIndex = 0;
            if app.HandoutLive
                app.LSlider.Value = 1;
                app.ThetaSlider.Value = 45;
                app.SelKind = 'node';
                app.SelIndex = 1;
            end
            app.RodStart = 0;
            app.CurrentFile = '';
            app.fitDeformationScale();
            app.requestUpdate();
        end

        function setTruss(app, t)
            % Replace the truss by one that does not come from a preset (a file, or a test)
            app.checkpoint();
            app.T = t;
            app.SelKind = '';
            app.SelIndex = 0;
            app.RodStart = 0;
            app.geometryEdited();
            app.fitDeformationScale();
            app.requestUpdate();
        end

        function fitDeformationScale(app)
            % Pick a scale that makes the largest movement easy to see: about a twelfth of the truss size
            if app.HandoutLive
                app.ScaleSlider.Value = 300;        % the value used in the report
                return
            end
            solution = truss.solve(app.T);
            if ~solution.ok
                return
            end
            movement = max(abs(solution.q));
            if movement > 0
                extent = max(max(solution.coordinates, [], 1) - min(solution.coordinates, [], 1));
                wanted = extent / 12 / movement;
                nice = [1 2 5 10 20 50 100 200 300 500 1000 2000];
                app.ScaleSlider.Value = max([nice(nice <= wanted), 1]);
            end
        end

        function geometryEdited(app)
            % The shape no longer follows L and θ, so their sliders are put away
            app.HandoutLive = false;
            app.PresetName = 'Custom truss';
        end

        function handoutShapeChanged(app)
            L = app.LSlider.Value;
            halfWidth = L * tand(app.ThetaSlider.Value);
            spots = [L 0; 0 -halfWidth; 0 0; 0 halfWidth];
            for k = 1:min(4, numel(app.T.nodes))
                app.T.nodes(k).X = spots(k, 1);
                app.T.nodes(k).Y = spots(k, 2);
            end
            app.requestUpdate();
        end

        function setMaterial(app, name, value)
            app.T.(name) = value;
            app.requestUpdate();
        end

        function grid = card(~, parent, row, heading, rows)
            % A titled white panel in one row of the sidebar; returns the grid to put widgets in
            p = trussui.palette();
            panel = uipanel(parent, 'Title', heading, 'BackgroundColor', p.panel, ...
                'ForegroundColor', p.accent, 'FontWeight', 'bold');
            panel.Layout.Row = row;
            grid = uigridlayout(panel, [rows 1]);
            grid.RowHeight = repmat({'fit'}, 1, rows);
            grid.Padding = [10 8 10 8];
            grid.RowSpacing = 6;
            grid.BackgroundColor = p.panel;
        end
    end

    methods (Access = private)
        % ------------------------------------------------------------ building the window

        function buildWindow(app)
            p = trussui.palette();
            screen = get(groot, 'ScreenSize');
            % Open at a size that suits the screen
            width = min(1440, round(0.92 * screen(3)));
            height = min(900, round(0.85 * screen(4)));
            app.Figure = uifigure('Name', 'Truss editor: stiffness method', 'Color', p.ground, ...
                'Position', [round((screen(3) - width) / 2), round((screen(4) - height) / 2), width, height]);
            app.Figure.Theme = 'light';             % the palette is made for a light ground
            app.Figure.AutoResizeChildren = 'off';  % SizeChangedFcn only fires with this off

            root = uigridlayout(app.Figure, [1 2]);
            root.ColumnWidth = {340, '1x'};
            root.Padding = [0 0 0 0];
            root.ColumnSpacing = 0;
            root.BackgroundColor = p.ground;
            app.buildSidebar(root);
            app.buildMain(root);

            app.Figure.SizeChangedFcn = @(~, ~) app.resized();
        end

        function buildSidebar(app, root)
            p = trussui.palette();
            side = uigridlayout(root, [6 1]);
            side.RowHeight = {'fit', 'fit', 'fit', 'fit', 'fit', 'fit'};
            side.Padding = [10 10 10 10];
            side.RowSpacing = 8;
            side.Scrollable = 'on';
            side.BackgroundColor = p.ground;
            app.Sidebar = side;
            heading = uilabel(side, 'Text', 'Truss editor', 'FontSize', 18, 'FontWeight', 'bold', 'FontColor', p.ink);
            heading.Layout.Row = 1;

            % ---- Truss: where to start from, and files
            grid = app.card(side, 2, 'Truss', 3);
            app.TrussCard = grid;
            names = truss.presets();
            app.PresetDropDown = uidropdown(grid, 'Items', [names, {'Custom truss'}], 'Value', app.PresetName, ...
                'ValueChangedFcn', @(~, event) app.presetChosen(event.Value, event.PreviousValue));
            files = uigridlayout(grid, [1 3]);
            files.RowHeight = {24};
            files.Padding = [0 0 0 0];
            files.ColumnSpacing = 4;
            files.BackgroundColor = p.panel;
            app.OpenButton = uibutton(files, 'Text', 'Open…');
            app.SaveButton = uibutton(files, 'Text', 'Save…');
            app.ClearButton = uibutton(files, 'Text', 'Clear');
            % The handout's own two shape controls, shown while the truss still has the handout's shape
            app.HandoutGrid = uigridlayout(grid, [2 1]);
            app.HandoutGrid.RowHeight = {'fit', 'fit'};
            app.HandoutGrid.Padding = [0 0 0 0];
            app.HandoutGrid.RowSpacing = 6;
            app.HandoutGrid.BackgroundColor = p.panel;
            app.LSlider = trussui.SliderRow(app.HandoutGrid, 'L   height of A below ceiling', 'm', 0.2, 3.0, 1.0, 2);
            app.ThetaSlider = trussui.SliderRow(app.HandoutGrid, 'θ   rods 1, 3 from vertical', 'deg', 5, 80, 45, 1);
            app.LSlider.OnChange = @(~) app.handoutShapeChanged();
            app.LSlider.BeforeChange = @() app.checkpoint();
            app.ThetaSlider.OnChange = @(~) app.handoutShapeChanged();
            app.ThetaSlider.BeforeChange = @() app.checkpoint();

            % Row 3 of the sidebar is the Selection card, added in buildInspector

            % ---- Material
            grid = app.card(side, 4, 'Material (all rods)', 2);
            app.ESlider = trussui.SliderRow(grid, 'E   Young''s modulus', 'GPa', 10, 400, app.T.E, 0);
            app.SSlider = trussui.SliderRow(grid, 'S   cross-section', 'cm²', 0.1, 10, app.T.S, 2);
            app.ESlider.OnChange = @(value) app.setMaterial('E', value);
            app.ESlider.BeforeChange = @() app.checkpoint();
            app.SSlider.OnChange = @(value) app.setMaterial('S', value);
            app.SSlider.BeforeChange = @() app.checkpoint();

            % ---- View
            grid = app.card(side, 5, 'View', 4);
            app.ScaleSlider = trussui.SliderRow(grid, 'Deformation scale', '×', 1, 2000, 300, 0);
            app.ScaleSlider.OnChange = @(~) app.requestUpdate();
            app.ShowLabels = uicheckbox(grid, 'Text', 'Rod force labels', 'Value', true, ...
                'ValueChangedFcn', @(~, ~) app.viewChanged());
            app.ShowSweep = uicheckbox(grid, 'Text', 'Load direction plot', 'Value', true, ...
                'ValueChangedFcn', @(~, ~) app.viewChanged());
            app.Snap = uicheckbox(grid, 'Text', 'Snap to grid', 'Value', true, ...
                'ValueChangedFcn', @(~, ~) app.viewChanged());

            % ---- Results
            grid = app.card(side, 6, 'Results', 4);
            grid.RowHeight = {54, 118, 118, 34};
            app.ResultsGrid = grid;
            app.SummaryLabel = uilabel(grid, 'FontName', 'Courier New', 'VerticalAlignment', 'top');
            app.RodTable = uitable(grid, 'ColumnName', {'Rod', 'N (kN)', 'σ (MPa)', 'State'}, 'RowName', {}, ...
                'ColumnWidth', {62, 70, 70, '1x'}, 'SelectionType', 'row', 'Multiselect', 'off');
            app.SupportTable = uitable(grid, 'ColumnName', {'Support', 'R_x (kN)', 'R_y (kN)'}, 'RowName', {}, ...
                'ColumnWidth', {80, '1x', '1x'});
            uilabel(grid, 'WordWrap', 'on', 'FontColor', p.soft, ...
                'Text', 'Positive N is tension. X points down and Y points right, as in the handout.');
        end

        function buildMain(app, root)
            p = trussui.palette();
            main = uigridlayout(root, [3 1]);
            main.RowHeight = {30, '1x', 22};
            main.Padding = [4 8 10 10];
            main.BackgroundColor = p.ground;

            % ---- toolbar
            bar = uigridlayout(main, [1 7]);
            bar.ColumnWidth = {100, 100, 100, 100, 70, 70, '1x'};
            bar.Padding = [0 0 0 0];
            bar.ColumnSpacing = 4;
            bar.BackgroundColor = p.ground;
            list = trussui.tools();
            for k = 1:size(list, 1)
                key = list{k, 1};
                app.ToolButtons.(key) = uibutton(bar, 'state', ...
                    'Text', sprintf('%s  %s', list{k, 2}, upper(list{k, 3})), ...
                    'ValueChangedFcn', @(~, ~) app.setTool(key));
            end
            app.UndoButton = uibutton(bar, 'Text', 'Undo', 'ButtonPushedFcn', @(~, ~) app.undo());
            app.RedoButton = uibutton(bar, 'Text', 'Redo', 'ButtonPushedFcn', @(~, ~) app.redo());
            app.HintLabel = uilabel(bar, 'HorizontalAlignment', 'right', 'FontColor', p.soft);

            % ---- plots: the truss, and the rod forces against the load direction
            app.PlotGrid = uigridlayout(main, [2 2]);
            app.PlotGrid.Padding = [0 0 0 0];
            app.PlotGrid.BackgroundColor = p.ground;
            app.TrussAxes = uiaxes(app.PlotGrid);
            app.TrussAxes.Layout.Row = 1;
            app.TrussAxes.Layout.Column = 1;
            % The second plot sits in a panel so that hiding the panel hides everything in it
            app.SweepPanel = uipanel(app.PlotGrid, 'BorderType', 'none', 'BackgroundColor', p.ground);
            holder = uigridlayout(app.SweepPanel, [1 1]);
            holder.Padding = [0 0 0 0];
            holder.BackgroundColor = p.ground;
            app.SweepAxes = uiaxes(holder);
            for ax = [app.TrussAxes, app.SweepAxes]
                ax.Toolbar.Visible = 'off';
                disableDefaultInteractivity(ax);
            end

            % ---- status line
            status = uigridlayout(main, [1 2]);
            status.ColumnWidth = {'1x', 'fit'};
            status.Padding = [0 0 0 0];
            status.BackgroundColor = p.ground;
            app.StatusLabel = uilabel(status, 'FontWeight', 'bold');
            app.CountLabel = uilabel(status, 'FontColor', p.soft, 'HorizontalAlignment', 'right');
        end
    end
end
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `matlab/run_tests.sh 'EditorTest*'`
Expected: 18 tests passed, exit status 0. The run opens and closes the window 18 times, so it takes longer than the earlier test classes.

- [ ] **Step 5: Look at the window**

```bash
dir=$(mktemp -d)
/Applications/MATLAB_R2026b.app/bin/matlab -batch "cd matlab; app = TrussEditor(); drawnow; pause(1); exportapp(app.Figure, '$dir/editor.png'); app.loadPreset('Warren bridge'); drawnow; pause(1); exportapp(app.Figure, '$dir/bridge.png'); delete(app)" > "$dir/out.txt" 2>&1 < /dev/null; cat "$dir/out.txt"; echo "$dir/editor.png $dir/bridge.png"
```

The command prints the paths of two PNG files. Open both with the Read tool and check this list. Where an item fails, adjust the sizes in `buildSidebar`, `buildMain` or `showResults` (row heights and column widths are the likely cause) and rerun the tests.

1. The sidebar shows the heading and the cards Truss, Material, View and Results, with no text cut off.
2. Each slider row shows its label, its value and its unit on one line, with the slider below.
3. The Results tables show all their rows without a scroll bar inside the table: 3 rods and 3 supports for the handout truss, 15 rods and 2 supports for the bridge.
4. Tension rows are blue and compression rows pink in the rod table.
5. The Select button is filled blue with white text; the other tool buttons are white.
6. The window is light, also when macOS is in dark mode.
7. For the bridge, the L and θ sliders are gone and the preset box reads "Warren bridge".

- [ ] **Step 6: Commit**

```bash
git add matlab/TrussEditor.m matlab/tests/EditorTest.m
git commit -m "Add the MATLAB truss editor window with live results, presets and undo

Co-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>"
```

---

### Task 11: Selecting with the mouse, and the Selection card

**Files:**
- Modify: `matlab/TrussEditor.m`
- Modify: `matlab/tests/EditorTest.m`

**Interfaces:**
- Consumes: `trussui.pick(point, shapes, rods, nodeReach, rodReach)` (Task 6); `truss.nodeAt`, `truss.removeNode`, `truss.removeRod` (Task 2); `trussui.SliderRow` (Task 9); from Task 10 the methods `card`, `paint`, `checkpoint`, `geometryEdited`, `requestUpdate`, `solveNow` and the properties `ViewLimits`, `MetresPerPixel`, `Deformed`, `Solution`.
- Produces, on `TrussEditor`:
  - Widgets: `SelectionCard`, `EmptyLabel`, `NodeGrid`, `NodeTitle`, `XField`, `YField`, `SupportButtons` (struct with fields `free`, `pinned`, `slide_y`, `slide_x`), `PSlider`, `AlphaSlider`, `NodeResult`, `DeleteNodeButton`, `RodGrid`, `RodTitle`, `RodResult`, `DeleteRodButton`.
  - Methods: `[point, inside] = pointer()` (mouse position as `[X Y]` in m, and whether it is over the truss plot), `[kind, index] = pickAt(point)`, `catchUp()`, `pressed()`, `showInspector()`, `node = inspected()`, `changeNode(name, value)`, `supportChosen(kind)`, `positionTyped()`, `deleteSelection()`, `rodRowClicked(rows)`.
  - Test helper on `EditorTest`: `tc.click(X, Y, ...)` clicks the truss plot at a point given in m.

The truss plot has Y across and X down, so a point `(X, Y)` of the truss is the point `[Y X]` of the axes. `pointer` and the test helper `click` do that swap, and the rest of the app works in `[X Y]`.

A mouse press anywhere in the window reaches `pressed`. A press outside the truss plot gives a pointer outside `ViewLimits` and is ignored.

The Selection card remembers the name of the node its boxes were last filled for (`InspectedName`). A typed value goes to that node. The name is needed when a click on the plot confirms a typed value: the click can be handled first and change the selection, and the value must still reach the node it was typed for.

- [ ] **Step 1: Write the failing tests**

In `matlab/tests/EditorTest.m`, add this block just before the class's final `end`:

```matlab
    methods
        function click(tc, X, Y, varargin)
            % Click the truss plot at (X, Y) in m. The plot has Y across and X down.
            tc.press(tc.App.TrussAxes, [Y X], varargin{:});
        end
    end
```

Add these tests at the end of the `methods (Test)` block:

```matlab
        % ---------------------------------------------------------- selecting, and the Selection card

        function theSelectionCardStartsOnNodeA(tc)
            app = tc.App;
            p = trussui.palette();
            tc.verifyEqual(char(app.NodeGrid.Visible), 'on');
            tc.verifyEqual(char(app.RodGrid.Visible), 'off');
            tc.verifyEqual(char(app.EmptyLabel.Visible), 'off');
            tc.verifyEqual(app.NodeTitle.Text, 'Node A');
            tc.verifyEqual([app.XField.Value, app.YField.Value], [1 0]);
            tc.verifyTrue(app.SupportButtons.free.Value);
            tc.verifyFalse(app.SupportButtons.pinned.Value);
            tc.verifyEqual(app.SupportButtons.free.BackgroundColor, p.accent);
            tc.verifyEqual(app.PSlider.Value, 10);
            tc.verifyEqual(app.AlphaSlider.Value, 30);
            tc.verifyEqual(app.NodeResult.Text, {'u = +0.2416 mm  (along X)'; 'v = +0.3367 mm  (along Y)'});
        end

        function clickingANodeShowsItsSupportAndReaction(tc)
            app = tc.App;
            tc.click(0, -1);                                % node B
            tc.verifyEqual({app.SelKind, app.SelIndex}, {'node', 2});
            tc.verifyEqual(app.NodeTitle.Text, 'Node B');
            tc.verifyEqual([app.XField.Value, app.YField.Value], [0 -1]);
            tc.verifyTrue(app.SupportButtons.pinned.Value);
            tc.verifyFalse(app.SupportButtons.free.Value);
            tc.verifyEqual(app.PSlider.Value, 0);
            tc.verifyEqual(app.NodeResult.Text, {'u = +0.0000 mm  (along X)'
                'v = +0.0000 mm  (along Y)'; 'R = (-4.294, -4.294) kN'});
        end

        function clickingARodShowsItsForce(tc)
            app = tc.App;
            tc.click(0.5, -0.5);                            % the middle of rod AB
            tc.verifyEqual({app.SelKind, app.SelIndex}, {'rod', 1});
            tc.verifyEqual(char(app.RodGrid.Visible), 'on');
            tc.verifyEqual(char(app.NodeGrid.Visible), 'off');
            tc.verifyEqual(app.RodTitle.Text, 'Rod 1   A–B');
            tc.verifyEqual(app.RodResult.Text, {'length = 1.4142 m'; 'N      = +6.072 kN'
                'σ      = +60.72 MPa'; 'in tension'});
            tc.verifyEqual(app.RodTable.Selection, 1);
        end

        function clickingEmptySpaceClearsTheSelection(tc)
            app = tc.App;
            tc.click(1.4, -0.8);
            tc.verifyEqual(app.SelKind, '');
            tc.verifyEqual(char(app.EmptyLabel.Visible), 'on');
            tc.verifyEqual(char(app.NodeGrid.Visible), 'off');
            tc.verifyEmpty(app.RodTable.Selection);
        end

        function aClickOutsideTheTrussPlotIsIgnored(tc)
            app = tc.App;
            tc.press(app.SweepAxes);
            tc.verifyEqual({app.SelKind, app.SelIndex}, {'node', 1});
        end

        function clickingARowOfTheRodTableSelectsTheRod(tc)
            app = tc.App;
            tc.choose(app.RodTable, [2 1]);
            tc.verifyEqual({app.SelKind, app.SelIndex}, {'rod', 2});
            tc.verifyEqual(app.RodTitle.Text, 'Rod 2   A–C');
        end

        function aTypedPositionMovesTheNode(tc)
            app = tc.App;
            tc.type(app.XField, 1.5);
            tc.verifyEqual([app.T.nodes(1).X, app.T.nodes(1).Y], [1.5 0]);
            tc.verifyEqual(app.PresetName, 'Custom truss');
            tc.verifyFalse(app.HandoutLive);
            tc.type(app.YField, 0.25);
            tc.verifyEqual([app.T.nodes(1).X, app.T.nodes(1).Y], [1.5 0.25]);
            tc.verifyNumElements(app.UndoStack, 2);
            tc.verifyEqual({app.SelKind, app.SelIndex}, {'node', 1});
        end

        function aNodeCannotBeTypedOntoAnother(tc)
            app = tc.App;
            tc.type(app.XField, 0);                         % node C is at (0, 0)
            tc.verifyEqual(app.T.nodes(1).X, 1);
            tc.verifyEqual(app.XField.Value, 1);
            tc.verifyEmpty(app.UndoStack);
            tc.verifyEqual(app.PresetName, 'Three-rod truss (handout)');
        end

        function aSupportButtonSetsTheSupport(tc)
            app = tc.App;
            p = trussui.palette();
            tc.press(app.SupportButtons.slide_x);
            tc.verifyEqual(app.T.nodes(1).support, 'slide_x');
            tc.verifyTrue(app.SupportButtons.slide_x.Value);
            tc.verifyFalse(app.SupportButtons.free.Value);
            tc.verifyEqual(app.SupportButtons.slide_x.BackgroundColor, p.accent);
            tc.verifyEqual(app.SupportButtons.free.BackgroundColor, p.panel);
            tc.verifyEqual(app.NodeResult.Text, {'u = +0.2416 mm  (along X)'
                'v = +0.0000 mm  (along Y)'; 'R = (+0.000, -5.000) kN'});
            tc.verifyTrue(app.HandoutLive);                 % a support is not a change of shape
            tc.verifyNumElements(app.UndoStack, 1);
            tc.press(app.SupportButtons.slide_x);           % pressing the chosen support again keeps it
            tc.verifyTrue(app.SupportButtons.slide_x.Value);
            tc.verifyEqual(app.T.nodes(1).support, 'slide_x');
            tc.verifyNumElements(app.UndoStack, 1);
            app.undo();
            tc.verifyEqual(app.T.nodes(1).support, 'free');
        end

        function theLoadSlidersSetTheLoadOfTheNodeShown(tc)
            app = tc.App;
            tc.type(app.AlphaSlider.Field, 90);             % the load now pulls along Y
            tc.verifyEqual(app.T.nodes(1).load_angle, 90);
            tc.verifyEqual(app.RodTable.Data{1, 2}, '+7.071');
            tc.verifyEqual(app.RodTable.Data{3, 2}, '-7.071');
            tc.verifyEqual(app.RodTable.Data{2, 4}, '—');
            tc.type(app.PSlider.Field, 20);
            tc.verifyEqual(app.T.nodes(1).load, 20);
            tc.verifyEqual(app.RodTable.Data{1, 2}, '+14.142');
            tc.verifyNumElements(app.UndoStack, 2);
            tc.verifyTrue(app.HandoutLive);
            tc.click(0.5, 0);                               % the middle of rod AC, which carries nothing now
            tc.verifyEqual(app.RodResult.Text{4}, 'zero-force rod');
        end

        function theDeleteNodeButtonRemovesTheNodeAndItsRods(tc)
            app = tc.App;
            tc.press(app.DeleteNodeButton);
            tc.verifyEqual({app.T.nodes.name}, {'B', 'C', 'D'});
            tc.verifySize(app.T.rods, [0 2]);
            tc.verifyEqual(app.SelKind, '');
            tc.verifyEqual(app.StatusLabel.Text, '●  Add rods to build a truss.');
            tc.verifyEqual(app.PresetName, 'Custom truss');
            app.undo();
            tc.verifySize(app.T.nodes, [4 1]);
            tc.verifySize(app.T.rods, [3 2]);
        end

        function theDeleteRodButtonRemovesTheRod(tc)
            app = tc.App;
            tc.click(0.5, 0);                               % the middle of rod AC
            tc.verifyEqual({app.SelKind, app.SelIndex}, {'rod', 2});
            tc.press(app.DeleteRodButton);
            tc.verifyEqual(app.T.rods, [1 2; 1 4]);
            tc.verifySize(app.T.nodes, [4 1]);
            tc.verifyEqual(app.RodTable.Data(:, 2)', {'+9.659', '+2.588'});
            tc.verifyEqual(app.SelKind, '');
        end
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `matlab/run_tests.sh 'EditorTest*'`
Expected: the 18 tests of Task 10 pass and 11 of the 12 new tests fail. Most fail with `Unrecognized method, property, or field 'NodeGrid'` (or another new property name). `clickingEmptySpaceClearsTheSelection` fails because the selection is still node A. `aClickOutsideTheTrussPlotIsIgnored` already passes, because no click is handled yet. Exit status 1.

- [ ] **Step 3: Add the properties**

In `matlab/TrussEditor.m`, add to the end of the `properties (SetAccess = private)` block:

```matlab
        % ---- the Selection card
        SelectionCard
        EmptyLabel
        NodeGrid
        NodeTitle
        XField
        YField
        SupportButtons = struct()
        PSlider
        AlphaSlider
        NodeResult
        DeleteNodeButton
        RodGrid
        RodTitle
        RodResult
        DeleteRodButton
```

Add to the end of the `properties (Access = private)` block:

```matlab
        ShownPanel = '?'                % which part of the Selection card is showing: '', 'node' or 'rod'
        InspectedName = ''              % the node the Selection card's boxes were last filled for
```

- [ ] **Step 4: Build the Selection card**

In `buildSidebar`, replace the line

```matlab
            % Row 3 of the sidebar is the Selection card, added in buildInspector
```

with

```matlab
            app.buildInspector(side);
```

Add this method to the `methods (Access = private)` block:

```matlab
        function buildInspector(app, side)
            % The Selection card: one of three parts shows, for nothing, a node or a rod
            p = trussui.palette();
            grid = app.card(side, 3, 'Selection', 3);
            grid.RowHeight = {'fit', 0, 0};
            grid.RowSpacing = 0;
            app.SelectionCard = grid;
            app.EmptyLabel = uilabel(grid, 'WordWrap', 'on', 'FontColor', p.soft, ...
                'Text', ['Nothing selected. Click a node to set its position, support and load, ' ...
                         'or a rod to see its force.']);

            % ---- a node
            panel = uigridlayout(grid, [8 1]);
            panel.RowHeight = {'fit', 24, 'fit', 26, 'fit', 'fit', 'fit', 24};
            panel.Padding = [0 0 0 0];
            panel.RowSpacing = 6;
            panel.BackgroundColor = p.panel;
            panel.Visible = 'off';
            app.NodeGrid = panel;
            app.NodeTitle = uilabel(panel, 'FontWeight', 'bold', 'FontColor', p.ink);
            position = uigridlayout(panel, [1 4]);
            position.ColumnWidth = {'fit', '1x', 'fit', '1x'};
            position.Padding = [0 0 0 0];
            position.BackgroundColor = p.panel;
            uilabel(position, 'Text', 'X (m)');
            app.XField = uieditfield(position, 'numeric', 'ValueDisplayFormat', '%.4g', ...
                'HorizontalAlignment', 'right', 'ValueChangedFcn', @(~, ~) app.positionTyped());
            uilabel(position, 'Text', 'Y (m)');
            app.YField = uieditfield(position, 'numeric', 'ValueDisplayFormat', '%.4g', ...
                'HorizontalAlignment', 'right', 'ValueChangedFcn', @(~, ~) app.positionTyped());
            uilabel(panel, 'Text', 'Support', 'FontColor', p.soft);
            supports = uigridlayout(panel, [1 4]);
            supports.Padding = [0 0 0 0];
            supports.ColumnSpacing = 2;
            supports.BackgroundColor = p.panel;
            labels = {'free', 'Free'; 'pinned', 'Pinned'; 'slide_y', 'Roller ↔'; 'slide_x', 'Roller ↕'};
            for k = 1:size(labels, 1)
                kind = labels{k, 1};
                app.SupportButtons.(kind) = uibutton(supports, 'state', 'Text', labels{k, 2}, ...
                    'ValueChangedFcn', @(~, ~) app.supportChosen(kind));
            end
            app.PSlider = trussui.SliderRow(panel, 'P   load size', 'kN', 0, 50, 0, 1);
            app.PSlider.OnChange = @(value) app.changeNode('load', value);
            app.PSlider.BeforeChange = @() app.checkpoint();
            app.AlphaSlider = trussui.SliderRow(panel, 'α   load direction', 'deg', 0, 360, 0, 1);
            app.AlphaSlider.OnChange = @(value) app.changeNode('load_angle', value);
            app.AlphaSlider.BeforeChange = @() app.checkpoint();
            app.NodeResult = uilabel(panel, 'FontName', 'Courier New', 'VerticalAlignment', 'top');
            app.DeleteNodeButton = uibutton(panel, 'Text', 'Delete node', ...
                'ButtonPushedFcn', @(~, ~) app.deleteSelection());

            % ---- a rod
            panel = uigridlayout(grid, [3 1]);
            panel.RowHeight = {'fit', 'fit', 24};
            panel.Padding = [0 0 0 0];
            panel.RowSpacing = 6;
            panel.BackgroundColor = p.panel;
            panel.Visible = 'off';
            app.RodGrid = panel;
            app.RodTitle = uilabel(panel, 'FontWeight', 'bold', 'FontColor', p.ink);
            app.RodResult = uilabel(panel, 'FontName', 'Courier New', 'VerticalAlignment', 'top');
            app.DeleteRodButton = uibutton(panel, 'Text', 'Delete rod', ...
                'ButtonPushedFcn', @(~, ~) app.deleteSelection());
        end
```

- [ ] **Step 5: Connect the mouse and the table, and show the card on every update**

In `buildWindow`, add these two lines just before the `SizeChangedFcn` line:

```matlab
            app.RodTable.SelectionChangedFcn = @(~, event) app.rodRowClicked(event.Selection);
            app.Figure.WindowButtonDownFcn = @(~, ~) app.pressed();
```

In `refresh`, add a last line after `app.showStatus();`:

```matlab
            app.showInspector();
```

- [ ] **Step 6: Add the methods**

Add these to the public `methods` block of `matlab/TrussEditor.m`, after `setTool`:

```matlab
        % ------------------------------------------------------------ the mouse

        function [point, inside] = pointer(app)
            % The mouse position as [X Y] in m, and whether it is over the truss plot
            spot = app.TrussAxes.CurrentPoint(1, 1:2);      % the plot has Y across and X down
            point = [spot(2), spot(1)];
            limits = app.ViewLimits;
            inside = point(1) >= limits.x(1) && point(1) <= limits.x(2) && ...
                point(2) >= limits.y(1) && point(2) <= limits.y(2);
        end

        function catchUp(app)
            % A mouse or key event can arrive between a change and its redraw. Solve again first,
            % so that the event is handled against the truss as it is now.
            if app.Pending
                app.solveNow();
            end
        end

        function [kind, index] = pickAt(app, point)
            % The node or rod within reach of a point: 13 pixels for a node, 7 for a rod.
            % Both the drawn (deformed) shape and the true shape can be clicked.
            app.catchUp();
            reach = app.MetresPerPixel;
            [kind, index] = trussui.pick(point, {app.Deformed, app.Solution.coordinates}, ...
                app.T.rods, 13 * reach, 7 * reach);
        end

        function pressed(app)
            [point, inside] = app.pointer();
            if ~inside
                return
            end
            [kind, index] = app.pickAt(point);
            if strcmp(app.Tool, 'select')
                app.SelKind = kind;
                app.SelIndex = index;
            end
            app.requestUpdate();
        end

        function rodRowClicked(app, rows)
            if isempty(rows)
                return
            end
            app.SelKind = 'rod';
            app.SelIndex = rows(1);
            app.requestUpdate();
        end

        % ------------------------------------------------------------ the Selection card

        function showInspector(app)
            t = app.T;
            solution = app.Solution;
            kind = app.SelKind;
            index = app.SelIndex;
            if ~strcmp(kind, app.ShownPanel)
                app.ShownPanel = kind;
                app.EmptyLabel.Visible = isempty(kind);
                app.NodeGrid.Visible = strcmp(kind, 'node');
                app.RodGrid.Visible = strcmp(kind, 'rod');
                switch kind
                    case 'node'
                        app.SelectionCard.RowHeight = {0, 'fit', 0};
                    case 'rod'
                        app.SelectionCard.RowHeight = {0, 0, 'fit'};
                    otherwise
                        app.SelectionCard.RowHeight = {'fit', 0, 0};
                end
            end

            if strcmp(kind, 'node')
                node = t.nodes(index);
                app.InspectedName = node.name;
                app.NodeTitle.Text = ['Node ' node.name];
                % A box is only written when its value changed, so a value being typed is kept
                if app.XField.Value ~= node.X
                    app.XField.Value = node.X;
                end
                if app.YField.Value ~= node.Y
                    app.YField.Value = node.Y;
                end
                kinds = fieldnames(app.SupportButtons);
                for k = 1:numel(kinds)
                    chosen = strcmp(kinds{k}, node.support);
                    app.SupportButtons.(kinds{k}).Value = chosen;
                    app.paint(app.SupportButtons.(kinds{k}), chosen);
                end
                app.PSlider.Value = node.load;
                app.AlphaSlider.Value = node.load_angle;
                lines = '';
                if solution.ok
                    lines = {sprintf('u = %+.4f mm  (along X)', solution.q(2 * index - 1) * 1e3)
                             sprintf('v = %+.4f mm  (along Y)', solution.q(2 * index) * 1e3)};
                    if ~strcmp(node.support, 'free')
                        lines{3, 1} = sprintf('R = (%+.3f, %+.3f) kN', ...
                            solution.R(2 * index - 1) / 1e3, solution.R(2 * index) / 1e3);
                    end
                end
                app.NodeResult.Text = lines;

            elseif strcmp(kind, 'rod')
                ends = t.rods(index, :);
                app.RodTitle.Text = sprintf('Rod %d   %s–%s', index, t.nodes(ends(1)).name, t.nodes(ends(2)).name);
                lines = {sprintf('length = %.4f m', solution.lengths(index))};
                if solution.ok
                    force = solution.forces(index);
                    state = trussui.stateOf(force, max(abs(solution.forces)));
                    lines{2, 1} = sprintf('N      = %+.3f kN', force / 1e3);
                    lines{3, 1} = sprintf('σ      = %+.2f MPa', solution.stresses(index) / 1e6);
                    if strcmp(state, 'zero')
                        lines{4, 1} = 'zero-force rod';
                    else
                        lines{4, 1} = ['in ' state];
                    end
                end
                app.RodResult.Text = lines;
            end
        end

        function node = inspected(app)
            % The number of the node the Selection card's boxes were last filled for, or 0 if that
            % node is gone. A value typed in the card belongs to this node, also when the click
            % that confirmed the value selected something else.
            node = find(strcmp({app.T.nodes.name}, app.InspectedName), 1);
            if isempty(node)
                node = 0;
            end
        end

        function changeNode(app, name, value)
            node = app.inspected();
            if node > 0
                app.T.nodes(node).(name) = value;
                app.requestUpdate();
            end
        end

        function supportChosen(app, kind)
            node = app.inspected();
            if node > 0 && ~strcmp(app.T.nodes(node).support, kind)
                app.checkpoint();
                app.T.nodes(node).support = kind;
            end
            app.requestUpdate();        % also presses the button in again if it was the chosen one
        end

        function positionTyped(app)
            node = app.inspected();
            if node == 0
                return
            end
            X = app.XField.Value;
            Y = app.YField.Value;
            current = app.T.nodes(node);
            if (X ~= current.X || Y ~= current.Y) && truss.nodeAt(app.T, X, Y) == 0   % two nodes may not share a point
                app.checkpoint();
                app.T.nodes(node).X = X;
                app.T.nodes(node).Y = Y;
                app.geometryEdited();
            end
            app.XField.Value = app.T.nodes(node).X;
            app.YField.Value = app.T.nodes(node).Y;
            app.requestUpdate();
        end

        function deleteSelection(app)
            app.catchUp();
            if isempty(app.SelKind)
                return
            end
            app.checkpoint();
            if strcmp(app.SelKind, 'node')
                app.T = truss.removeNode(app.T, app.SelIndex);
            else
                app.T = truss.removeRod(app.T, app.SelIndex);
            end
            app.SelKind = '';
            app.SelIndex = 0;
            app.RodStart = 0;
            app.geometryEdited();
            app.requestUpdate();
        end
```

- [ ] **Step 7: Run the tests to verify they pass**

Run: `matlab/run_tests.sh 'EditorTest*'`
Expected: 30 tests passed, exit status 0.

- [ ] **Step 8: Look at the Selection card**

```bash
dir=$(mktemp -d)
/Applications/MATLAB_R2026b.app/bin/matlab -batch "cd matlab; app = TrussEditor(); drawnow; pause(1); exportapp(app.Figure, '$dir/node.png'); app.rodRowClicked(1); drawnow; pause(1); exportapp(app.Figure, '$dir/rod.png'); delete(app)" > "$dir/out.txt" 2>&1 < /dev/null; cat "$dir/out.txt"; echo "$dir/node.png $dir/rod.png"
```

The command prints the paths of two PNG files. Open both with the Read tool and check this list. Where an item fails, adjust the row heights in `buildInspector` and rerun the tests.

1. `node.png`: the Selection card sits between the Truss and Material cards and shows "Node A", the X and Y boxes on one line, four support buttons with "Free" filled blue, the P and α sliders, two result lines in a fixed-width font, and a "Delete node" button. No text is cut off; "Roller ↔" and "Roller ↕" show their arrows.
2. `rod.png`: the card shows "Rod 1   A–B", four result lines and a "Delete rod" button, and takes less height than in `node.png`. Rod AB has a soft blue halo in the drawing, and its row is selected in the rod table.

- [ ] **Step 9: Commit**

```bash
git add matlab/TrussEditor.m matlab/tests/EditorTest.m
git commit -m "Select nodes and rods in the MATLAB editor and edit them in the Selection card

Co-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>"
```

---

### Task 12: The mouse tools: drag a node, add nodes and rods, delete

**Files:**
- Modify: `matlab/TrussEditor.m`
- Modify: `matlab/tests/EditorTest.m`

**Interfaces:**
- Consumes: `truss.addNode` (`[t, index] = truss.addNode(t, X, Y)`), `truss.addRod` (`[t, rod] = truss.addRod(t, a, b)`, `rod` is 0 when refused), `truss.nodeAt` (Task 2); from Tasks 10 and 11 the methods `pointer`, `pickAt`, `checkpoint`, `geometryEdited`, `deleteSelection`, `requestUpdate` and the properties `Drag`, `FrozenView`, `ViewLimits`, `GridStep`, `MetresPerPixel`, `Cursor`, `Hover`, `RodStart`, `Snap`. The tests use the helper `tc.click(X, Y, ...)` that Task 11 added to `EditorTest`: it clicks the truss plot at the point `(X, Y)` given in m.
- Produces, on `TrussEditor`: `pressed()` (replaced), `moved()`, `released()`, `dragTo(point)`, `spot = snapped(point)`.

What each tool does on a press, as in the Python app:

| Tool | Press on a node | Press on a rod | Press on an empty spot |
|---|---|---|---|
| Select | Selects it, and a drag can follow | Selects it | Clears the selection |
| Add node | Selects it | Adds a node at the snapped spot | Adds a node at the snapped spot |
| Add rod | Uses that node | Puts a node at the snapped spot and uses it | Puts a node at the snapped spot and uses it |
| Delete | Removes it and its rods | Removes it | Nothing |

With Add rod, the first node used becomes the start of the rod. The second one ends the rod, unless it is the start itself or the two are already joined. A press on the start itself keeps the start. A press on a node already joined to the start adds no rod, selects that node and drops the start.

A drag starts when the mouse has moved 4 pixels from where it pressed the node. At that moment the app stores one undo step and freezes the view, so the truss does not rescale under the mouse.

The framework's `drag` and `hover` take points in axes coordinates, so the tests that drag or hover write a truss point `(X, Y)` as `[Y X]`. A simulated drag lands within one pixel of its target. One pixel is about 0.005 m in these tests, far less than the 0.05 m grid step, so snapping puts the node on the exact grid point and the tests with "Snap to grid" on can compare exact values.

- [ ] **Step 1: Write the failing tests**

Add these tests at the end of the `methods (Test)` block of `matlab/tests/EditorTest.m`:

```matlab
        % ---------------------------------------------------------- the mouse tools

        function draggingANodeMovesItAndSnaps(tc)
            app = tc.App;
            tc.drag(app.TrussAxes, [0 1], [0.4 1.2]);       % node A: 0.2 m down and 0.4 m to the right
            tc.verifyEqual([app.T.nodes(1).X, app.T.nodes(1).Y], [1.2 0.4], 'AbsTol', 1e-9);
            tc.verifyEqual(app.PresetName, 'Custom truss');
            tc.verifyFalse(app.HandoutLive);
            tc.verifyNumElements(app.UndoStack, 1);         % the whole drag is one undo step
            tc.verifyEmpty(app.Drag);
            tc.verifyEmpty(app.FrozenView);
            tc.verifyEqual({app.SelKind, app.SelIndex}, {'node', 1});
            tc.verifyEqual(app.RodTable.Data{1, 2}, '+4.711');      % the tables are refilled on release
            tc.verifyEqual([app.XField.Value, app.YField.Value], [1.2 0.4], 'AbsTol', 1e-9);
            app.undo();
            tc.verifyEqual([app.T.nodes(1).X, app.T.nodes(1).Y], [1 0]);
            tc.verifyTrue(app.HandoutLive);
        end

        function aClickWithoutMovementIsNotADrag(tc)
            app = tc.App;
            tc.click(1, 0);
            tc.verifyEmpty(app.UndoStack);
            tc.verifyTrue(app.HandoutLive);
            tc.verifyEmpty(app.Drag);
            tc.verifyEqual([app.T.nodes(1).X, app.T.nodes(1).Y], [1 0]);
        end

        function aDraggedNodeCannotLandOnAnother(tc)
            app = tc.App;
            tc.drag(app.TrussAxes, [0 1], [0 0]);           % node A onto node C
            tc.verifyLessThan(app.T.nodes(1).X, 1);         % it went along
            tc.verifyGreaterThan(app.T.nodes(1).X, 0);      % and stopped short of C
            tc.verifyEqual(truss.nodeAt(app.T, 0, 0), 3);
            tc.verifyTrue(app.Solution.ok);
        end

        function withoutSnapANodeGoesWhereItIsDropped(tc)
            app = tc.App;
            tc.choose(app.Snap, false);
            tc.drag(app.TrussAxes, [0 1], [0.325 1.175]);
            % Half-way between grid lines: within 0.02 m of the target, so not on the 0.05 m grid
            tc.verifyEqual([app.T.nodes(1).X, app.T.nodes(1).Y], [1.175 0.325], 'AbsTol', 0.02);
        end

        function theOtherToolsDoNotDrag(tc)
            app = tc.App;
            tc.press(app.ToolButtons.node);
            tc.drag(app.TrussAxes, [0 1], [0.4 1.2]);
            tc.verifyEqual([app.T.nodes(1).X, app.T.nodes(1).Y], [1 0]);
            tc.verifySize(app.T.nodes, [4 1]);
        end

        function theNodeToolAddsANodeOnTheGrid(tc)
            app = tc.App;
            tc.press(app.ToolButtons.node);
            tc.click(0.42, 0.21);
            tc.verifySize(app.T.nodes, [5 1]);
            tc.verifyEqual([app.T.nodes(5).X, app.T.nodes(5).Y], [0.4 0.2], 'AbsTol', 1e-9);
            tc.verifyEqual(app.T.nodes(5).name, 'E');
            tc.verifyEqual({app.SelKind, app.SelIndex}, {'node', 5});
            tc.verifyEqual(app.NodeTitle.Text, 'Node E');
            tc.verifyEqual(app.PresetName, 'Custom truss');
            tc.verifyEqual(app.StatusLabel.Text, '●  Stable  Node E is not joined to any rod.');
            tc.verifyNumElements(app.UndoStack, 1);
            tc.click(0.42, 0.21);                           % a click on a node selects it and adds nothing
            tc.verifySize(app.T.nodes, [5 1]);
            tc.verifyEqual({app.SelKind, app.SelIndex}, {'node', 5});
        end

        function theRodToolJoinsTwoNodes(tc)
            app = tc.App;
            tc.press(app.ToolButtons.rod);
            tc.click(0, -1);                                % node B
            tc.verifyEqual(app.RodStart, 2);
            tc.verifyEqual({app.SelKind, app.SelIndex}, {'node', 2});
            tc.verifySize(app.T.rods, [3 2]);
            tc.click(0, 0);                                 % node C
            tc.verifyEqual(app.T.rods(4, :), [2 3]);
            tc.verifyEqual(app.RodStart, 0);
            tc.verifyEqual({app.SelKind, app.SelIndex}, {'rod', 4});
            tc.verifyEqual(app.RodTitle.Text, 'Rod 4   B–C');
            tc.verifyEqual(app.PresetName, 'Custom truss');
            tc.verifySize(app.T.nodes, [4 1]);
        end

        function theRodToolPutsANodeOnAnEmptySpot(tc)
            app = tc.App;
            tc.press(app.ToolButtons.rod);
            tc.click(1, 0);                                 % node A
            tc.click(1.4, 0.6);                             % nothing there yet
            tc.verifySize(app.T.nodes, [5 1]);
            tc.verifyEqual([app.T.nodes(5).X, app.T.nodes(5).Y], [1.4 0.6], 'AbsTol', 1e-9);
            tc.verifyEqual(app.T.rods(4, :), [1 5]);
            tc.verifyEqual({app.SelKind, app.SelIndex}, {'rod', 4});
            tc.verifyEqual(app.StatusLabel.Text, ...
                '●  Mechanism: node E can move without stretching any rod. Add a rod or a support.');
            tc.verifyNumElements(app.UndoStack, 2);         % the node, then the rod
            app.undo();
            tc.verifySize(app.T.rods, [3 2]);
            tc.verifySize(app.T.nodes, [5 1]);
        end

        function theSameRodIsNotAddedTwice(tc)
            app = tc.App;
            tc.press(app.ToolButtons.rod);
            tc.click(1, 0);                                 % node A
            tc.click(0, -1);                                % node B, already joined to A
            tc.verifySize(app.T.rods, [3 2]);
            tc.verifyEqual({app.SelKind, app.SelIndex}, {'node', 2});
            tc.verifyEqual(app.RodStart, 0);
            tc.verifyEqual(app.PresetName, 'Three-rod truss (handout)');
        end

        function aRightClickCancelsARodThatWasStarted(tc)
            app = tc.App;
            tc.press(app.ToolButtons.rod);
            tc.click(1, 0);
            tc.verifyEqual(app.RodStart, 1);
            tc.click(0.5, 0.6, 'SelectionType', 'alt');
            tc.verifyEqual(app.RodStart, 0);
            tc.verifySize(app.T.nodes, [4 1]);
            tc.verifyEqual(app.Tool, 'rod');
        end

        function theRodToolFollowsTheMouse(tc)
            app = tc.App;
            tc.press(app.ToolButtons.rod);
            tc.hover(app.TrussAxes, [-1 0]);                % over node B
            tc.verifyEqual(app.Hover, 2);
            tc.click(1, 0);                                 % start a rod from A
            tc.hover(app.TrussAxes, [0.6 0.5]);             % X = 0.5, Y = 0.6: empty
            tc.verifyEqual(app.Hover, 0);
            tc.verifyEqual(app.Cursor, [0.5 0.6], 'AbsTol', 1e-9);
            band = findobj(app.TrussAxes, 'Type', 'line', 'LineStyle', '--');
            tc.verifyNumElements(band, 1);                  % the dashed line from A to the mouse
            tc.verifyEqual([band.XData; band.YData], [0 0.6; 1 0.5], 'AbsTol', 1e-9);
        end

        function theDeleteToolRemovesWhatIsClicked(tc)
            app = tc.App;
            tc.press(app.ToolButtons.delete);
            tc.click(1.4, -0.8);                            % empty space: nothing to remove
            tc.verifyEmpty(app.UndoStack);
            tc.verifySize(app.T.nodes, [4 1]);
            tc.click(0.5, 0.5);                             % the middle of rod AD
            tc.verifyEqual(app.T.rods, [1 2; 1 3]);
            tc.verifySize(app.T.nodes, [4 1]);
            tc.click(0, 1);                                 % node D
            tc.verifyEqual({app.T.nodes.name}, {'A', 'B', 'C'});
            tc.verifyEqual(app.SelKind, '');
            tc.verifyNumElements(app.UndoStack, 2);
        end
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `matlab/run_tests.sh 'EditorTest*'`
Expected: 30 earlier tests pass and 10 of the 12 new tests fail, because a press only selects and nothing follows the mouse yet. `aClickWithoutMovementIsNotADrag` and `theOtherToolsDoNotDrag` already pass, because nothing drags yet. Exit status 1.

- [ ] **Step 3: Write the mouse handling**

In `matlab/TrussEditor.m`, replace the whole `pressed` method of Task 11 with this one, and add the four methods after it:

```matlab
        function pressed(app)
            [point, inside] = app.pointer();
            if ~inside
                return
            end
            if strcmp(app.Figure.SelectionType, 'alt')      % a right click cancels a rod that was started
                app.RodStart = 0;
                app.requestUpdate();
                return
            end
            [kind, index] = app.pickAt(point);
            spot = app.snapped(point);

            switch app.Tool
                case 'select'
                    app.SelKind = kind;
                    app.SelIndex = index;
                    if strcmp(kind, 'node')
                        node = app.T.nodes(index);
                        app.Drag = struct('node', index, 'start', [node.X, node.Y], 'press', point, 'moved', false);
                    end

                case 'node'
                    if strcmp(kind, 'node')
                        app.SelKind = 'node';
                        app.SelIndex = index;
                    elseif truss.nodeAt(app.T, spot(1), spot(2)) == 0
                        app.checkpoint();
                        [app.T, added] = truss.addNode(app.T, spot(1), spot(2));
                        app.SelKind = 'node';
                        app.SelIndex = added;
                        app.geometryEdited();
                    end

                case 'rod'
                    if strcmp(kind, 'node')
                        node = index;
                    else                                    % an empty spot: put a node there
                        node = truss.nodeAt(app.T, spot(1), spot(2));
                        if node == 0
                            app.checkpoint();
                            [app.T, node] = truss.addNode(app.T, spot(1), spot(2));
                            app.geometryEdited();
                        end
                    end
                    if app.RodStart == 0 || app.RodStart == node
                        app.RodStart = node;
                        app.SelKind = 'node';
                        app.SelIndex = node;
                    else
                        app.checkpoint();
                        [app.T, rod] = truss.addRod(app.T, app.RodStart, node);
                        if rod > 0
                            app.geometryEdited();
                            app.SelKind = 'rod';
                            app.SelIndex = rod;
                        else                                % the two nodes were already joined
                            app.SelKind = 'node';
                            app.SelIndex = node;
                        end
                        app.RodStart = 0;
                    end

                case 'delete'
                    if ~isempty(kind)
                        app.SelKind = kind;
                        app.SelIndex = index;
                        app.deleteSelection();
                    end
            end
            app.requestUpdate();
        end

        function moved(app)
            [point, inside] = app.pointer();
            if ~inside
                return
            end
            app.Cursor = app.snapped(point);
            if ~isempty(app.Drag)
                app.dragTo(point);
            elseif strcmp(app.Tool, 'rod')
                [kind, index] = app.pickAt(point);
                hover = 0;
                if strcmp(kind, 'node')
                    hover = index;
                end
                if hover ~= app.Hover || app.RodStart > 0
                    app.Hover = hover;
                    app.requestUpdate();    % the dashed line and the hover ring follow the mouse
                end
            end
        end

        function dragTo(app, point)
            % Move the pressed node with the mouse
            drag = app.Drag;
            if ~drag.moved
                if norm(point - drag.press) < 4 * app.MetresPerPixel
                    return                  % a click, not a drag
                end
                app.Drag.moved = true;
                app.checkpoint();
                app.geometryEdited();
                app.FrozenView = app.ViewLimits;
            end
            spot = app.snapped(drag.start + point - drag.press);
            if truss.nodeAt(app.T, spot(1), spot(2)) == 0   % two nodes may not share a point
                app.T.nodes(drag.node).X = spot(1);
                app.T.nodes(drag.node).Y = spot(2);
            end
            app.requestUpdate();
        end

        function released(app)
            if isempty(app.Drag)
                return
            end
            [point, inside] = app.pointer();
            if inside
                app.dragTo(point);          % the node ends where the mouse was let go
            end
            app.Drag = [];
            app.FrozenView = [];
            app.requestUpdate();
        end

        function spot = snapped(app, point)
            % The point moved to the nearest grid crossing, when "Snap to grid" is on
            spot = point;
            if app.Snap.Value
                spot = round(round(point / app.GridStep) * app.GridStep, 9);
            end
        end
```

In `buildWindow`, add these two lines after the `WindowButtonDownFcn` line:

```matlab
            app.Figure.WindowButtonMotionFcn = @(~, ~) app.moved();
            app.Figure.WindowButtonUpFcn = @(~, ~) app.released();
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `matlab/run_tests.sh 'EditorTest*'`
Expected: 42 tests passed, exit status 0.

- [ ] **Step 5: Look at the rod tool**

```bash
dir=$(mktemp -d)
cat > "$dir/RodToolShot.m" <<'EOF'
classdef RodToolShot < matlab.uitest.TestCase
    methods (Test)
        function shoot(tc)
            app = TrussEditor();
            tc.addTeardown(@() delete(app));
            tc.press(app.ToolButtons.rod);
            tc.press(app.TrussAxes, [-1 0]);                % start a rod from B
            tc.hover(app.TrussAxes, [0.6 0.5]);
            drawnow; pause(1);
            exportapp(app.Figure, fullfile(fileparts(mfilename('fullpath')), 'rod_tool.png'));
        end
    end
end
EOF
/Applications/MATLAB_R2026b.app/bin/matlab -batch "addpath(fullfile(pwd, 'matlab')); cd('$dir'); results = runtests('RodToolShot'); disp(table(results));" > "$dir/out.txt" 2>&1 < /dev/null; cat "$dir/out.txt"; echo "$dir/rod_tool.png"
```

The command prints the path of a PNG file. Open that file with the Read tool and check:

1. The "Add rod" button is filled blue, and the hint at the right of the toolbar reads "Click a ringed node, then a second one or an empty spot, to join them."
2. Node B has a soft blue halo. Nodes C and D have a green ring. Node A has none, because it is already joined to B.
3. A dashed line runs from B to a point in the right half of the plot.
4. The Selection card shows "Node B".

- [ ] **Step 6: Commit**

```bash
git add matlab/TrussEditor.m matlab/tests/EditorTest.m
git commit -m "Drag nodes and add or delete nodes and rods with the mouse in the MATLAB editor

Co-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>"
```

---

### Task 13: The keyboard, truss files and Clear

**Files:**
- Modify: `matlab/TrussEditor.m`
- Modify: `matlab/tests/EditorTest.m`

**Interfaces:**
- Consumes: `truss.load(path)`, `truss.save(t, path)` (Task 5); `truss.empty(E, S)` (Task 2); `trussui.tools()` (Task 6); from Tasks 10 to 12 the methods `undo`, `redo`, `setTool`, `setTruss`, `deleteSelection`, `checkpoint`, `geometryEdited` and the widgets `OpenButton`, `SaveButton`, `ClearButton`. The tests use the helper `tc.click(X, Y, ...)` that Task 11 added to `EditorTest`: it clicks the truss plot at the point `(X, Y)` given in m.
- Produces, on `TrussEditor`: `keyPressed(key, modifiers)`, `openDialog()`, `openFile(path)`, `saveDialog()`, `saveFile(path)`, `clearTruss()`.

`keyPressed` takes what a MATLAB key event carries: `key` is a name such as `'z'`, `'escape'`, `'delete'` or `'backspace'`, and `modifiers` is a cell array holding any of `'control'`, `'command'`, `'shift'` and `'alt'`. The test framework cannot press keys on a figure, so the tests call `keyPressed` directly, and one test calls the figure's key callback to check that it is connected.

`keyPressed` handles these keys:

| Key | Action |
|---|---|
| Ctrl or Cmd with Z | Undo. With Shift as well: redo |
| Ctrl or Cmd with Y | Redo |
| Ctrl or Cmd with S, O | Save, open |
| V, N, R, X | The tools Select, Add node, Add rod, Delete |
| Delete, Backspace | Remove the selection |
| Esc | Back to Select. Pressed with Select active and no rod started, it clears the selection |

The keys without Ctrl or Cmd are ignored while a box or the preset list has the focus, because the key then belongs to the value being typed. The app reads the focus from the figure's `CurrentObject`: MATLAB reports the box there from the moment a value is typed in it until something else is clicked. Every key is ignored while a node is being dragged.

The file dialogs cannot be driven by a test. `openDialog` and `saveDialog` therefore only ask for a path and pass it on, and the tests call `openFile` and `saveFile`.

- [ ] **Step 1: Write the failing tests**

Add these tests at the end of the `methods (Test)` block of `matlab/tests/EditorTest.m`:

```matlab
        % ---------------------------------------------------------- the keyboard, files and Clear

        function theToolKeysSwitchTools(tc)
            app = tc.App;
            app.keyPressed('n', {});
            tc.verifyEqual(app.Tool, 'node');
            tc.verifyTrue(app.ToolButtons.node.Value);
            app.keyPressed('r', {});
            tc.verifyEqual(app.Tool, 'rod');
            app.keyPressed('x', {});
            tc.verifyEqual(app.Tool, 'delete');
            app.keyPressed('v', {});
            tc.verifyEqual(app.Tool, 'select');
            app.keyPressed('q', {});                        % not a shortcut
            tc.verifyEqual(app.Tool, 'select');
        end

        function theWindowPassesKeysOn(tc)
            app = tc.App;
            handler = app.Figure.WindowKeyPressFcn;
            handler(app.Figure, struct('Key', 'n', 'Modifier', {{}}));
            tc.verifyEqual(app.Tool, 'node');
        end

        function escapeCancelsThenClearsTheSelection(tc)
            app = tc.App;
            app.keyPressed('r', {});
            tc.click(1, 0);                                 % start a rod from A
            tc.verifyEqual(app.RodStart, 1);
            app.keyPressed('escape', {});
            tc.verifyEqual(app.Tool, 'select');
            tc.verifyEqual(app.RodStart, 0);
            tc.verifyEqual({app.SelKind, app.SelIndex}, {'node', 1});
            app.keyPressed('escape', {});
            tc.verifyEqual(app.SelKind, '');
        end

        function deleteAndBackspaceRemoveTheSelection(tc)
            app = tc.App;
            tc.click(0, -1);                                % node B
            app.keyPressed('delete', {});
            tc.verifyEqual({app.T.nodes.name}, {'A', 'C', 'D'});
            tc.verifyEqual(app.T.rods, [1 2; 1 3]);
            tc.click(0.5, 0);                               % the middle of rod AC
            app.keyPressed('backspace', {});
            tc.verifyEqual(app.T.rods, [1 3]);
            app.keyPressed('delete', {});                   % nothing is selected now
            tc.verifyNumElements(app.UndoStack, 2);
        end

        function controlAndCommandKeysUndoAndRedo(tc)
            app = tc.App;
            app.loadPreset('Cantilever');
            app.keyPressed('z', {'control'});
            tc.verifyEqual(app.PresetName, 'Three-rod truss (handout)');
            app.keyPressed('y', {'control'});
            tc.verifyEqual(app.PresetName, 'Cantilever');
            app.keyPressed('z', {'command'});
            tc.verifyEqual(app.PresetName, 'Three-rod truss (handout)');
            app.keyPressed('z', {'shift', 'command'});
            tc.verifyEqual(app.PresetName, 'Cantilever');
            app.keyPressed('z', {});                        % a plain Z does nothing
            tc.verifyEqual(app.PresetName, 'Cantilever');
        end

        function lettersTypedInABoxAreNotShortcuts(tc)
            app = tc.App;
            tc.type(app.XField, 1.5);                       % the box now has the focus
            app.keyPressed('x', {});
            tc.verifyEqual(app.Tool, 'select');
            app.keyPressed('delete', {});
            tc.verifySize(app.T.nodes, [4 1]);
            app.keyPressed('z', {'control'});               % Ctrl shortcuts still work
            tc.verifyEqual(app.T.nodes(1).X, 1);
            tc.click(0.5, -0.2);                            % a click on the plot takes the focus away
            app.keyPressed('x', {});
            tc.verifyEqual(app.Tool, 'delete');
        end

        function aSavedTrussOpensAgain(tc)
            app = tc.App;
            fixture = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            path = fullfile(fixture.Folder, 'saved.json');
            app.loadPreset('Cantilever');
            app.saveFile(path);
            tc.verifyEqual(app.CurrentFile, path);
            app.loadPreset('Warren bridge');
            tc.verifyEqual(app.CurrentFile, '');
            app.openFile(path);
            tc.verifyEqual(app.T, truss.cantilever());
            tc.verifyEqual(app.PresetName, 'Custom truss');
            tc.verifyFalse(app.HandoutLive);
            tc.verifyEqual(app.CurrentFile, path);
            tc.verifyEqual(app.SelKind, '');
            tc.verifyTrue(app.Solution.ok);
            app.undo();
            tc.verifyEqual(app.PresetName, 'Warren bridge');
        end

        function aFileSavedByThePythonAppOpensInTheEditor(tc)
            app = tc.App;
            here = fileparts(mfilename('fullpath'));
            app.openFile(fullfile(here, 'python_warren_bridge.json'));
            tc.verifySize(app.T.nodes, [9 1]);
            tc.verifySize(app.T.rods, [15 2]);
            tc.verifyTrue(app.Solution.ok);
            tc.verifySize(app.RodTable.Data, [15 4]);
        end

        function aBadFileLeavesTheTrussAloneAndSaysWhy(tc)
            app = tc.App;
            fixture = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            path = fullfile(fixture.Folder, 'broken.json');
            file = fopen(path, 'w');
            fprintf(file, '{"nodes": [{"name": "A", "X": 0, "Y": 0}, {"name": "A", "X": 1, "Y": 0}]}');
            fclose(file);
            app.openFile(path);
            tc.dismissAlertDialog(app.Figure);              % errors if no alert is showing
            tc.verifySize(app.T.nodes, [4 1]);
            tc.verifyEmpty(app.UndoStack);
            tc.verifyEqual(app.PresetName, 'Three-rod truss (handout)');
            tc.verifyEqual(app.CurrentFile, '');
            app.openFile(fullfile(fixture.Folder, 'missing.json'));
            tc.dismissAlertDialog(app.Figure);
            tc.verifySize(app.T.nodes, [4 1]);
            app.saveFile(fullfile(fixture.Folder, 'no such folder', 'truss.json'));
            tc.dismissAlertDialog(app.Figure);
            tc.verifyEqual(app.CurrentFile, '');
        end

        function clearEmptiesTheTrussAndPicksTheRodTool(tc)
            app = tc.App;
            tc.type(app.ESlider.Field, 70);
            tc.press(app.ClearButton);
            tc.verifySize(app.T.nodes, [0 1]);
            tc.verifySize(app.T.rods, [0 2]);
            tc.verifyEqual(app.T.E, 70);                    % the material is kept
            tc.verifyEqual(app.Tool, 'rod');
            tc.verifyEqual(app.SelKind, '');
            tc.verifyEqual(app.PresetName, 'Custom truss');
            tc.verifyEqual(app.StatusLabel.Text, '●  Add rods to build a truss.');
            tc.verifyTrue(startsWith(app.CountLabel.Text, '0 nodes   ·   0 rods'));
            tc.verifySize(app.RodTable.Data, [0 4]);
            app.undo();
            tc.verifySize(app.T.nodes, [4 1]);
        end

        function aTrussCanBeBuiltFromNothing(tc)
            app = tc.App;
            tc.press(app.ClearButton);                      % leaves the rod tool active
            tc.click(0.2, 0.2);
            tc.click(0.6, 0.6);
            tc.verifyEqual({app.T.nodes.name}, {'A', 'B'});
            tc.verifyEqual([app.T.nodes.X; app.T.nodes.Y], [0.2 0.6; 0.2 0.6], 'AbsTol', 1e-9);
            tc.verifyEqual(app.T.rods, [1 2]);
            tc.verifyEqual(app.StatusLabel.Text, '●  No supports: pin at least one node.');
        end
```

- [ ] **Step 2: Run the tests to verify they fail**

Run: `matlab/run_tests.sh 'EditorTest*'`
Expected: 42 earlier tests pass and the 11 new tests fail: eight with `Unrecognized method, property, or field 'keyPressed'` (or `'openFile'`, `'saveFile'`), `theWindowPassesKeysOn` because the figure has no key callback, and the two Clear tests because the button does nothing yet. Exit status 1.

- [ ] **Step 3: Write the keyboard and file methods**

Add these to the public `methods` block of `matlab/TrussEditor.m`, after `snapped`:

```matlab
        % ------------------------------------------------------------ the keyboard

        function keyPressed(app, key, modifiers)
            % key and modifiers as in a key event: 'z', 'escape'; {'control'}, {'shift', 'command'}
            if ~isempty(app.Drag)
                return                  % no key changes the truss under a node that is being dragged
            end
            if any(ismember({'control', 'command'}, modifiers))
                switch key
                    case 'z'
                        if any(strcmp(modifiers, 'shift'))
                            app.redo();
                        else
                            app.undo();
                        end
                    case 'y'
                        app.redo();
                    case 's'
                        app.saveDialog();
                    case 'o'
                        app.openDialog();
                end
                return
            end
            focused = app.Figure.CurrentObject;
            if isa(focused, 'matlab.ui.control.NumericEditField') || isa(focused, 'matlab.ui.control.DropDown')
                return                  % the key belongs to the value being typed
            end
            switch key
                case {'delete', 'backspace'}
                    app.deleteSelection();
                case 'escape'
                    if app.RodStart == 0 && strcmp(app.Tool, 'select')
                        app.SelKind = '';
                        app.SelIndex = 0;
                    end
                    app.setTool('select');
                otherwise
                    list = trussui.tools();
                    match = find(strcmp(list(:, 3), key), 1);
                    if ~isempty(match)
                        app.setTool(list{match, 1});
                    end
            end
        end

        % ------------------------------------------------------------ files

        function openDialog(app)
            [name, folder] = uigetfile({'*.json', 'Truss file (*.json)'; '*.*', 'All files'}, 'Open a truss');
            figure(app.Figure);         % a file dialog leaves the window behind the others
            if isequal(name, 0)
                return
            end
            app.openFile(fullfile(folder, name));
        end

        function openFile(app, path)
            try
                t = truss.load(path);
            catch problem
                uialert(app.Figure, sprintf('%s\n\n%s', path, problem.message), 'Could not open the truss');
                return
            end
            app.setTruss(t);
            app.CurrentFile = path;
        end

        function saveDialog(app)
            suggestion = app.CurrentFile;
            if isempty(suggestion)
                suggestion = 'truss.json';
            end
            [name, folder] = uiputfile({'*.json', 'Truss file (*.json)'}, 'Save the truss', suggestion);
            figure(app.Figure);
            if isequal(name, 0)
                return
            end
            app.saveFile(fullfile(folder, name));
        end

        function saveFile(app, path)
            try
                truss.save(app.T, path);
                app.CurrentFile = path;
            catch problem
                uialert(app.Figure, sprintf('%s\n\n%s', path, problem.message), 'Could not save the truss');
            end
        end

        function clearTruss(app)
            % Start again from nothing, keeping the material
            app.checkpoint();
            app.T = truss.empty(app.T.E, app.T.S);
            app.SelKind = '';
            app.SelIndex = 0;
            app.geometryEdited();
            app.setTool('rod');         % the first thing to do is to draw a rod; this also redraws
        end
```

In `buildWindow`, add these lines after the `WindowButtonUpFcn` line:

```matlab
            app.Figure.WindowKeyPressFcn = @(~, event) app.keyPressed(event.Key, event.Modifier);
            app.OpenButton.ButtonPushedFcn = @(~, ~) app.openDialog();
            app.SaveButton.ButtonPushedFcn = @(~, ~) app.saveDialog();
            app.ClearButton.ButtonPushedFcn = @(~, ~) app.clearTruss();
```

- [ ] **Step 4: Run the tests to verify they pass**

Run: `matlab/run_tests.sh 'EditorTest*'`
Expected: 53 tests passed, exit status 0.

- [ ] **Step 5: Commit**

```bash
git add matlab/TrussEditor.m matlab/tests/EditorTest.m
git commit -m "Add keyboard shortcuts, truss files and Clear to the MATLAB editor

Co-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>"
```

---

### Task 14: Speed check, a last look, and the README

**Files:**
- Modify: `matlab/tests/EditorTest.m`
- Modify: `README.md` (edited, not committed)

**Interfaces:**
- Consumes: `TrussEditor` with everything from Tasks 10 to 13.
- Produces: nothing that other tasks use.

- [ ] **Step 1: Add a speed check**

Each change to the truss redraws both plots from nothing, so one update must stay short for a drag to feel direct. The test below times ten updates of the Warren bridge, which is the largest preset (15 rods). It fails unless one update takes less than half a second on average.

Add this test at the end of the `methods (Test)` block of `matlab/tests/EditorTest.m`:

```matlab
        % ---------------------------------------------------------- speed

        function anUpdateOfTheBridgeTakesLessThanHalfASecond(tc)
            app = tc.App;
            app.loadPreset('Warren bridge');
            app.requestUpdate();                            % the first update after a change does more
            started = tic;
            for k = 1:10
                app.requestUpdate();
            end
            each = toc(started) / 10;
            fprintf('One update of the Warren bridge takes %.0f ms\n', each * 1e3);
            tc.verifyLessThan(each, 0.5);
        end
```

- [ ] **Step 2: Run the whole suite**

Run: `matlab/run_tests.sh`
Expected: 138 tests passed, exit status 0: `RunnerTest` 2, `ModelTest` 12, `SolverTest` 22, `FileTest` 8, `HelperTest` 13, `DrawTest` 19, `SliderRowTest` 8, `EditorTest` 54. The output holds a line `One update of the Warren bridge takes ... ms`; note the number for the final report.

If the speed check fails, do not raise the limit. Put `tic` and `toc` around the five calls in `refresh` (`solveNow`, `draw`, `showResults`, `showStatus`, `showInspector`), run the test again and report the time of each part.

- [ ] **Step 3: Look at the whole app**

```bash
dir=$(mktemp -d)
/Applications/MATLAB_R2026b.app/bin/matlab -batch "cd matlab; app = TrussEditor(); app.loadPreset('Warren bridge'); app.rodRowClicked(5); drawnow; pause(1); exportapp(app.Figure, '$dir/bridge.png'); app.loadPreset('Cantilever'); app.setLayout([500 700]); app.requestUpdate(); drawnow; pause(1); exportapp(app.Figure, '$dir/stacked.png'); app.clearTruss(); drawnow; pause(1); exportapp(app.Figure, '$dir/empty.png'); delete(app)" > "$dir/out.txt" 2>&1 < /dev/null; cat "$dir/out.txt"; echo "$dir/bridge.png $dir/stacked.png $dir/empty.png"
```

Open the three PNG files with the Read tool. Check this list and fix what fails before going on:

1. `bridge.png`: the truss fills its plot with the same scale in both directions (the triangles of the bridge are not stretched). Tension rods are blue, compression rods pink, and thicker rods carry more. Each rod has its force as a label. Rod 5 has a halo, its row is selected in the rod table, and the Selection card shows "Rod 5".
2. `bridge.png`: the pinned support has a triangle, the roller has a triangle on a short rail, and each loaded node has an arrow labelled "10 kN". The legend sits in the lower left corner of the truss plot.
3. `bridge.png`: the right-hand plot shows the 15 curves faint, except the curve of rod 5, which is drawn strong and labelled "Rod 5". A vertical dashed line marks the current load direction.
4. `stacked.png`: the load-direction plot is below the truss plot, and both are readable.
5. `empty.png`: the truss plot shows "Click to place the first node, then click again to draw a rod.", the status line reads "●  Add rods to build a truss." in pink, the "Add rod" button is filled blue, and the Results tables are empty.
6. In all three: no text is cut off in the sidebar, and the status line and the count at its right end are both visible.

- [ ] **Step 4: Commit the speed check**

```bash
git add matlab/tests/EditorTest.m
git commit -m "Check that an update of the largest preset stays under half a second

Co-Authored-By: Claude Fable 5.2 <noreply@anthropic.com>"
```

- [ ] **Step 5: Describe the MATLAB version in the README**

In `README.md`, add this section between the section "The truss editor" and the section "Install on Windows":

````markdown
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
````

Do not commit `README.md`. It already carries the user's own uncommitted edits, and `git add README.md` would commit those too. Leave the new section in the working tree and say so in the final report.

- [ ] **Step 6: Report**

Tell the user:

1. The branch name (`matlab-port`), the number of tests that pass, and the measured update time of the Warren bridge.
2. That `README.md` has a new section that is not committed, and why.
3. What no test can reach, for them to try by hand with `TrussEditor` in MATLAB:
   - Real keys: V, N, R, X, Delete, Esc, and Ctrl or Cmd with Z, Y, S and O.
   - The Open and Save dialogs, and that a truss saved here opens in `truss_gui.py`.
   - Dragging a node with a real mouse: the node should follow without lag.
   - Typing a new X for a node and then, without pressing Enter, clicking another node. The value should go to the node it was typed for. The tests cannot type without confirming, so this order of events is untested.
   - The window with macOS in dark mode: it should stay light.

