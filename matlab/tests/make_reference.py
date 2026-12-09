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
