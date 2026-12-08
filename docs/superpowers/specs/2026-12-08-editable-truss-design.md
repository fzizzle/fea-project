# Editable truss structure in the GUI

Date: 2026-12-08 · Status: approved; solver done, GUI in progress

## Goal

Let the user change the structure in `truss_gui.py` instead of only the dimensions of the fixed
three-rod truss: add and remove nodes, add and remove rods, and choose the supports. Any plane
truss of pin-jointed rods should solve and draw.

## Design

### 1. Solver (`truss_model.py`)

- Works for any plane truss. Input: node names and coordinates, a support type per node, a rod
  list (start node, end node), E and S (shared by all rods), and a load vector.
- Output as before: K, q, R and the rod forces N, plus `stable` and `message`.
- Support types: `free`, `pinned`, `fix X only` (roller sliding along Y), `fix Y only` (roller
  sliding along X).
- A structure that can move freely (reduced stiffness matrix rank-deficient) is not solved:
  `stable` is False and the message reads "The structure can move freely ... add a rod or a
  support." The GUI then shows that message and draws the undeformed shape only.
- Rods of zero length are rejected with a `ValueError`.
- Removing a node removes every rod attached to it and renumbers the later nodes.
- The load-angle sweep stays a superposition: one solve for a unit load along X and one along Y
  at the loaded node, then every direction is a mix of the two.

### 2. Structure card in the GUI (replaces the L and θ sliders)

- **Nodes** table: name, X, Y, support.
- **Rods** table: start node, end node.
- Buttons: Add node, Remove node (also removes its rods), Add rod, Remove rod.
- Double-click a cell to edit it: an entry box for numbers, a dropdown for supports and nodes.
- "Reset to handout truss" restores the A–B–C–D example.

### 3. Kept from today

- E, S, P and α sliders, and the deformation scale.
- New "Load at node" dropdown chooses where P acts (default A).

### 4. Plots

- Any shape drawn with pin and roller symbols, node names, and the load arrow at the loaded node;
  the view fits itself to the structure.
- Rods 1–3 keep their current colours and line styles; further rods cycle through more styles.
- The force against load angle plot shows every rod.

### 5. Results

- Tables grow to fit: displacements of the free nodes, N and σ per rod, reactions per support.

### 6. Testing

- `tests/test_truss_model.py` (pytest):
  - the default truss gives the report values (u_A = 0.242 mm, v_A = 0.337 mm,
    N = 6.07, 5.07, −0.999 kN, and the reactions);
  - supported DOFs do not move;
  - an extra node with extra rods still balances the load (forces and moment);
  - a roller fixes one direction only;
  - a structure that can move freely is reported, not solved;
  - removing a node removes its rods and renumbers;
  - a zero-length rod is rejected;
  - the sweep matches a direct solve at every angle.
- Manual check: launch the GUI, add and remove a node, take a screenshot.

### Out of scope

- Adding nodes by clicking on the plot.
- Different E and S per rod.
- Changes to the report; the README gets one line saying the structure can be edited.
