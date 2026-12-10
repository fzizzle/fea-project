"""Figures and numbers for truss_report_general.tex, made with the solver the truss editor uses.

Writes figures/general_*.tex and prints the numbers quoted in the report, with two checks that
do not use the stiffness method.

Run from the project folder:  python report/general_figures.py
"""
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from truss_solver import forces_against_load_angle, handout_truss, load_vector, solve_truss, warren_bridge

FIGURES = Path(__file__).resolve().parent / "figures"


def example_truss():
    """The handout truss with one more node: E hangs on rods AE and ED and rests on a roller."""
    truss = handout_truss()
    E = truss.add_node(1.5, 0.5, support="slide_y")
    truss.add_rod(0, E)
    truss.add_rod(E, 3)
    return truss


# ---------------------------------------------------------------- drawing

def point(X, Y):
    """Model (X down, Y right) to TikZ (x right, y up)."""
    return f"({Y:.4f},{-X:.4f})"


def support_symbol(node, where, side=-1):
    """The support drawn on the side away from the node's rods: side=-1 below the node, +1 above it."""
    if node.support in ("pinned", "slide_y"):
        lines = [rf"\draw[edge, fill=fillc, line width=0.8pt] {where} ++(0,{3 * side}pt) -- ++(-5pt,{8 * side}pt) -- ++(10pt,0) -- cycle;"]
        if node.support == "slide_y":
            lines.append(rf"\draw[edge, line width=0.8pt] {where} ++(-7pt,{13.5 * side}pt) -- ++(14pt,0);")
        return lines
    if node.support == "slide_x":
        return [rf"\draw[edge, fill=fillc, line width=0.8pt] {where} ++(-3pt,0) -- ++(-8pt,5pt) -- ++(0,-10pt) -- cycle;",
                rf"\draw[edge, line width=0.8pt] {where} ++(-13.5pt,-7pt) -- ++(0,14pt);"]
    return []


def draw(truss, name, unit, solution=None, scale=1.0, label_at=None, name_at=None, arrow=0.45, note=None):
    """Write one TikZ picture. Without a solution: the truss as described, with rod numbers.
    With one: the deformed truss, coloured by tension and compression, with the rod forces in kN."""
    true = np.array([[node.X, node.Y] for node in truss.nodes])
    drawn = true + scale * solution.q.reshape(-1, 2) if solution else true
    label_at, name_at = label_at or {}, name_at or {}
    out = [rf"\begin{{tikzpicture}}[x={unit}cm,y={unit}cm,fig]"]

    for rod, (a, b) in enumerate(truss.rods):
        if solution:
            out.append(rf"\draw[soft, line width=0.7pt, dotted] {point(*true[a])} -- {point(*true[b])};")
    for rod, (a, b) in enumerate(truss.rods):
        if solution:
            style = "pulled" if solution.forces[rod] > 0 else "pushed"
        else:
            style = "edge, line width=2.2pt"
        out.append(rf"\draw[{style}] {point(*drawn[a])} -- {point(*drawn[b])};")
    for rod, (a, b) in enumerate(truss.rods):
        middle = drawn[a] + label_at.get(rod, 0.5) * (drawn[b] - drawn[a])
        if solution:
            colour = "accent" if solution.forces[rod] > 0 else "hot"
            out.append(rf"\node[value={colour}] at {point(*middle)} {{${solution.forces[rod] / 1e3:+.2f}$}};")
        else:
            out.append(rf"\node[tag=edge] at {point(*middle)} {{{rod + 1}}};")

    heaviest = max(node.load for node in truss.nodes)
    for index, node in enumerate(truss.nodes):
        where = point(*drawn[index])
        # Rods that leave the node downwards (towards +X) hang from it, so its support goes above
        rods_down = sum(true[b if a == index else a][0] - true[index][0] for a, b in truss.rods if index in (a, b))
        out += support_symbol(node, where, side=+1 if rods_down > 0 else -1)
        if node.load > 0:
            length = arrow * (0.5 + 0.5 * node.load / heaviest)
            angle = np.radians(node.load_angle)
            tip = drawn[index] + length * np.array([np.cos(angle), np.sin(angle)])
            text = f"{node.load:g} kN"
            out.append(rf"\draw[force, ink, line width=1.6pt] {where} -- {point(*tip)} node[lbl, {name_at.get('load', 'right')}] {{{text}}};")
        out.append(rf"\node[{'pin' if node.support != 'free' else 'node A'}] at {where} {{}};")
        out.append(rf"\node[lbl, {name_at.get(node.name, 'above right=1pt')}] at {where} {{${node.name}$}};")
    if note:
        out.append(note)
    out.append(r"\end{tikzpicture}")
    (FIGURES / f"{name}.tex").write_text("\n".join(out) + "\n", encoding="utf-8")


def matrix_rows(matrix, digits=2):
    def cell(value):
        return "0" if abs(value) < 5 * 10 ** (-digits - 1) else f"{value:.{digits}f}"
    return " \\\\\n".join(" & ".join(cell(value) for value in row) for row in matrix)


def write_K(truss, solution):
    """The global stiffness matrix of the example in MN/m, with its DOF names around it."""
    names = [f"{axis}_{node.name}" for node in truss.nodes for axis in "uv"]
    columns = "".join(r"w{c}{2.55em}" for _ in names)
    text = "\n".join([
        r"{\footnotesize\[K=",
        r"\begin{array}{@{}r@{\;}l@{}}",
        rf" & \begin{{array}}{{{columns}}} {' & '.join(names)} \end{{array}}\\",
        rf"\begin{{array}}{{r}} {' \\\\ '.join(names)} \end{{array}} & \left[\begin{{array}}{{{columns}}}",
        matrix_rows(solution.K / 1e6),
        r"\end{array}\right]",
        r"\end{array}",
        r"\]}",
    ])
    (FIGURES / "general_K.tex").write_text(text + "\n", encoding="utf-8")


# ---------------------------------------------------------------- numbers and checks

def report(title, truss, solution):
    np.set_printoptions(precision=4, suppress=True, linewidth=200)
    free = solution.free_dofs
    print(f"\n== {title}: {len(truss.nodes)} nodes, {len(truss.rods)} rods, {len(free)} free DOFs")
    print("lengths (m)     ", solution.lengths)
    print("angles (deg)    ", np.degrees(solution.angles))
    print("ES/L (MN/m)     ", truss.E * 1e9 * truss.S * 1e-4 / solution.lengths / 1e6)
    print("free DOFs       ", free)
    if len(free) <= 4:
        K_ff = solution.K[np.ix_(free, free)]
        print("K_ff (MN/m)\n", K_ff / 1e6)
        print("eigenvalues of K_ff (MN/m)", np.linalg.eigvalsh(K_ff) / 1e6)
    print("q (mm)          ", solution.q * 1e3)
    print("R (kN)          ", solution.R / 1e3)
    print("N (kN)          ", solution.forces / 1e3)
    print("sigma (MPa)     ", solution.stresses / 1e6)
    # Check 1: the loads and the reactions balance, in force and in moment about the origin
    total = (load_vector(truss) + solution.R).reshape(-1, 2)
    moment = np.sum(solution.coordinates[:, 0] * total[:, 1] - solution.coordinates[:, 1] * total[:, 0])
    print(f"check: sum of forces = {total.sum(axis=0)} N, moment = {moment:.1e} N m")
    assert np.abs(total.sum(axis=0)).max() < 1e-6 and abs(moment) < 1e-6


if __name__ == "__main__":
    example = example_truss()
    solved = solve_truss(example)
    report("Example truss", example, solved)
    coefficients = forces_against_load_angle(example, solved, 0, np.array([0.0, np.pi / 2])) / (example.nodes[0].load * 1e3)
    print("sweep a, b per rod\n", coefficients)
    print("peak |N| (kN)   ", example.nodes[0].load * np.hypot(*coefficients.T))
    print("peak tension at ", np.degrees(np.arctan2(coefficients[:, 1], coefficients[:, 0])) % 360)

    names = {"A": "left=5pt", "B": "left=7pt", "C": "left=7pt", "D": "right=7pt", "E": "right=5pt", "load": "left=2pt"}
    draw(example, "general_truss", 2.6, name_at=names, label_at={2: 0.45, 3: 0.72, 4: 0.55})
    draw(example, "general_solved", 2.6, solved, scale=300, name_at=names, label_at={2: 0.4, 3: 0.72, 4: 0.6},
         note=r"\node[note, anchor=west, align=left] at (0.82,-0.95) {displacements\\drawn $\times300$;\\dotted: before\\loading};")
    write_K(example, solved)

    bridge = warren_bridge()
    solved_bridge = solve_truss(bridge)
    report("Warren bridge", bridge, solved_bridge)
    # Check 2: method of sections at mid-span. Each support carries 15 kN, so the bending moment
    # there is 15 x 2 - 10 x 1 = 20 kN m; the truss is 1 m deep, so the top chord GH carries -20 kN.
    GH = bridge.rods.index([6, 7])
    print(f"check: N_GH = {solved_bridge.forces[GH] / 1e3:.4f} kN, method of sections gives -20 kN")
    assert abs(solved_bridge.forces[GH] / 1e3 + 20) < 1e-9
    below = ({name: "below left=3pt" for name in "BCD"} | {"A": "left=5pt", "E": "right=5pt"}
             | {"F": "above left=1pt", "G": "above=4pt", "H": "above=4pt", "I": "above right=1pt"})
    draw(bridge, "general_bridge", 2.45, solved_bridge, scale=50, name_at=below | {"load": "below"}, arrow=0.5)
    print("\nfigures written to", FIGURES)
