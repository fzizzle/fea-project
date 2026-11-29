<img src="assets/icon.svg" width="64" height="64" alt="">

# FEA Project: truss stiffness method

This repository solves the three-rod truss of Tutorial 4, Exercise 1 with the stiffness method from Tutorial 5. It is the Tutorial 5 mini project. The whole solution is one notebook, [`truss_fea.ipynb`](truss_fea.ipynb). It works through the problem step by step, the way a worked solution would, and it checks the result against a calculation by hand.

## The problem

Node A hangs from a ceiling on three pin-jointed rods. Rods 1 and 3 run at θ = π/4 from the vertical to supports B and D, and rod 2 runs straight up to support C, a height L = 1 m above A. All three supports are pinned. A force P acts at A at an angle α from the X axis. The axes follow the handout figure: X points down, Y points right, and a positive axial force N means tension.

The notebook finds the displacement of A, the support reactions at B, C and D, and the axial force and stress in each rod.

## Running it

The project uses [uv](https://docs.astral.sh/uv/) with Python 3.13, numpy, sympy and matplotlib. All versions are pinned in `uv.lock`.

1. Install the dependencies with `uv sync`.
2. Open the notebook with `uv run --with jupyterlab jupyter lab truss_fea.ipynb`. VS Code also works if you choose the project's `.venv` as the kernel.
3. Run all cells.

To run it without opening an editor, for example to check that it still runs from top to bottom:

```sh
uv run --with nbconvert jupyter nbconvert --to notebook --execute truss_fea.ipynb --output /tmp/truss_check.ipynb
```

## Changing the inputs

The handout does not give E, S, P or α, so Step 0 sets default values: steel (E = 210 GPa), a 1 cm² cross-section, and a 10 kN load at α = π/6. Edit the values in Step 0 and run all cells again. Every later step reads its values from Step 0.

## How the solution is built

Each step of the method has its own section in the notebook. Each section explains the step in a markdown cell, then carries it out with a short function.

| Step | What it does |
|---|---|
| 0 | Sets the input data: geometry, material, section and load |
| 1 | Lists the node coordinates and the rod connectivity (handout numbering, from 1) |
| 2 | Computes each rod's length and orientation φ from its end coordinates |
| 3 | Builds the 4 × 4 element stiffness matrix of each rod |
| 4 | Assembles the 8 × 8 global stiffness matrix K |
| 5 | Fills the handout's boundary-condition tables (`BC_U`, `BC_F`, `VAL_`) |
| 6 | Crosses out the fixed rows and columns to get K_red and F_red |
| 7 | Solves for the free displacements and rebuilds the full vector q |
| 8 | Computes the reactions R = Kq − F, the rod forces and the stresses |
| 9 | Solves the equilibrium of node A again with sympy, without matrices |
| 10 | Plots the deformed truss, the rod forces and K |

The handout contains a few errors, and the notebook corrects them in its first cell. Examples are the size of F and the last row of K_e.

## Checks

The notebook checks its inputs before it uses them. Step 2 rejects a connectivity table that names a node that doesn't exist, and a rod of zero length. Step 7 checks the rank of K_red before solving. If the truss is a mechanism, as it is with θ = 0, it stops with an error that says so.

It then checks its results, and stops with an assertion error if a check fails. Step 4 checks that K is symmetric. Step 6 checks that the handout's crossing-out loops give the same K_red as selecting the free DOFs directly. Step 8 checks that the applied loads and the reactions balance in force and in moment about C, and that no residual force remains at the free DOFs. Every tolerance scales with the size of the load, so the checks hold for any sign or size of P. Step 9 solves the problem again by hand, from the equilibrium of node A alone, and compares that answer with the FE displacements of A and the rod forces. The hand derivation assumes 0 < θ < π/2, so outside that range Step 9 prints a note and skips the comparison.

A rod whose force is zero, within the same tolerance, is reported as zero-force and drawn in grey. Loads may be applied at a support as well as at a free node, and they add to that support's reaction.

## Results with the default inputs

A moves by u = 0.2416 mm along X and v = 0.3367 mm along Y.

| Rod | Nodes | L (m) | N (kN) | σ (MPa) | State |
|---|---|---|---|---|---|
| 1 | A–B | 1.4142 | +6.072 | +60.72 | tension |
| 2 | A–C | 1.0000 | +5.073 | +50.73 | tension |
| 3 | A–D | 1.4142 | −0.999 | −9.99 | compression |

| Support | R_x (kN) | R_y (kN) |
|---|---|---|
| B | −4.294 | −4.294 |
| C | −5.073 | 0.000 |
| D | +0.706 | −0.706 |
