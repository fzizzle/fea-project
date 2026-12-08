"""A 2D pin-jointed truss and its solution by the direct stiffness method.

The truss is described in practical units (m, GPa, cm², kN, degrees) so that a saved file is
easy to read and edit by hand. `solve_truss` converts to SI, then follows the same steps as
truss_fea_simple.ipynb: rod lengths and angles, element matrices, assembly, supports, solution,
reactions and rod forces.

Axes follow the handout: X points down, Y points right. A load angle is measured from X towards Y.
A positive rod force is tension.

Run this file on its own to print the solution of the handout truss:  python truss_solver.py
"""
import json
from dataclasses import asdict, dataclass, field

import numpy as np

# support kind -> (X displacement fixed, Y displacement fixed)
SUPPORTS = {
    "free":    (False, False),
    "pinned":  (True,  True),
    "slide_y": (True,  False),    # roller: X fixed, free to slide along Y
    "slide_x": (False, True),     # roller: Y fixed, free to slide along X
}


# ---------------------------------------------------------------- the model

@dataclass
class Node:
    name: str
    X: float                 # m, down
    Y: float                 # m, right
    support: str = "free"    # a key of SUPPORTS
    load: float = 0.0        # kN
    load_angle: float = 0.0  # degrees, from X towards Y


@dataclass
class Truss:
    nodes: list = field(default_factory=list)
    rods: list = field(default_factory=list)    # pairs of node indices [start, end]
    E: float = 210.0                            # GPa, all rods
    S: float = 1.0                              # cm², all rods

    # ---- editing

    def next_name(self):
        used = {node.name for node in self.nodes}
        for letter in "ABCDEFGHIJKLMNOPQRSTUVWXYZ":
            if letter not in used:
                return letter
        number = len(self.nodes) + 1
        while f"N{number}" in used:
            number += 1
        return f"N{number}"

    def node_at(self, X, Y, tolerance=1e-9):
        """Index of the node at (X, Y), or None."""
        for index, node in enumerate(self.nodes):
            if abs(node.X - X) <= tolerance and abs(node.Y - Y) <= tolerance:
                return index
        return None

    def add_node(self, X, Y, **properties):
        self.nodes.append(Node(self.next_name(), float(X), float(Y), **properties))
        return len(self.nodes) - 1

    def add_rod(self, a, b):
        """Join nodes a and b. Returns the rod index, or None if the rod is not allowed."""
        if a == b or [a, b] in self.rods or [b, a] in self.rods:
            return None
        self.rods.append([a, b])
        return len(self.rods) - 1

    def remove_rod(self, rod):
        del self.rods[rod]

    def remove_node(self, node):
        """Remove a node and every rod attached to it."""
        del self.nodes[node]
        kept = [[a, b] for a, b in self.rods if node not in (a, b)]
        self.rods = [[a - (a > node), b - (b > node)] for a, b in kept]

    # ---- saving and loading

    def to_dict(self):
        return dict(E_GPa=self.E, S_cm2=self.S,
                    nodes=[asdict(node) for node in self.nodes],
                    rods=[[self.nodes[a].name, self.nodes[b].name] for a, b in self.rods])

    @classmethod
    def from_dict(cls, data):
        nodes = [Node(**node) for node in data["nodes"]]
        names = [node.name for node in nodes]
        if len(set(names)) != len(names):
            raise ValueError("two nodes have the same name")
        for node in nodes:
            if node.support not in SUPPORTS:
                raise ValueError(f"node {node.name}: unknown support '{node.support}'")
        truss = cls(nodes=nodes, E=float(data.get("E_GPa", 210.0)), S=float(data.get("S_cm2", 1.0)))
        for a, b in data.get("rods", []):
            if a not in names or b not in names:
                raise ValueError(f"rod {a}-{b} names a node that does not exist")
            truss.add_rod(names.index(a), names.index(b))
        return truss

    def copy(self):
        return Truss.from_dict(self.to_dict())

    def save(self, path):
        with open(path, "w", encoding="utf-8") as file:
            json.dump(self.to_dict(), file, indent=2)

    @classmethod
    def load(cls, path):
        with open(path, encoding="utf-8") as file:
            return cls.from_dict(json.load(file))


# ---------------------------------------------------------------- the solver

@dataclass
class Solution:
    coordinates: np.ndarray    # (nodes, 2): X, Y in m
    lengths: np.ndarray        # m
    angles: np.ndarray         # rad, direction of each rod from its start node
    K: np.ndarray              # global stiffness matrix, N/m
    free_dofs: list
    q: np.ndarray              # displacements, m
    R: np.ndarray              # support reactions, N
    forces: np.ndarray         # axial force in each rod, N
    stresses: np.ndarray       # Pa
    ok: bool                   # False if the truss could not be solved
    message: str               # why not, in plain words
    notes: list                # things worth telling the user that do not stop the solution


def dofs_of_node(node):
    return [2 * node, 2 * node + 1]


def rod_stiffness_matrix(EA, length, angle):
    c, s = np.cos(angle), np.sin(angle)
    return EA / length * np.array([
        [ c*c,  c*s, -c*c, -c*s],
        [ c*s,  s*s, -c*s, -s*s],
        [-c*c, -c*s,  c*c,  c*s],
        [-c*s, -s*s,  c*s,  s*s],
    ])


def rod_forces(truss, lengths, angles, q):
    """Axial force in each rod for the displacement vector q (or one column per load case)."""
    EA = truss.E * 1e9 * truss.S * 1e-4
    forces = np.zeros((len(truss.rods),) + q.shape[1:])
    for rod, (a, b) in enumerate(truss.rods):
        c, s = np.cos(angles[rod]), np.sin(angles[rod])
        elongation = c * (q[2 * b] - q[2 * a]) + s * (q[2 * b + 1] - q[2 * a + 1])
        forces[rod] = EA / lengths[rod] * elongation
    return forces


def load_vector(truss, skip_node=None):
    F = np.zeros(2 * len(truss.nodes))
    for index, node in enumerate(truss.nodes):
        if index != skip_node:
            angle = np.radians(node.load_angle)
            F[dofs_of_node(index)] = node.load * 1e3 * np.array([np.cos(angle), np.sin(angle)])
    return F


def solve_truss(truss):
    number_of_nodes, number_of_rods = len(truss.nodes), len(truss.rods)
    EA = truss.E * 1e9 * truss.S * 1e-4
    coordinates = np.array([[node.X, node.Y] for node in truss.nodes], dtype=float).reshape(number_of_nodes, 2)

    # Lengths and angles
    lengths, angles = np.zeros(number_of_rods), np.zeros(number_of_rods)
    for rod, (a, b) in enumerate(truss.rods):
        dX, dY = coordinates[b] - coordinates[a]
        lengths[rod], angles[rod] = np.hypot(dX, dY), np.arctan2(dY, dX)

    # Assembly
    K = np.zeros((2 * number_of_nodes, 2 * number_of_nodes))
    for rod, (a, b) in enumerate(truss.rods):
        if lengths[rod] > 0:
            rod_dofs = dofs_of_node(a) + dofs_of_node(b)
            K[np.ix_(rod_dofs, rod_dofs)] += rod_stiffness_matrix(EA, lengths[rod], angles[rod])

    # Supports. A node with no rod carries nothing, so it is left out of the solution.
    connected = {node for rod in truss.rods for node in rod}
    notes, free_dofs = [], []
    for index, node in enumerate(truss.nodes):
        if index not in connected:
            notes.append(f"Node {node.name} is not joined to any rod.")
            continue
        fixed = SUPPORTS[node.support]
        free_dofs += [dof for dof, is_fixed in zip(dofs_of_node(index), fixed) if not is_fixed]

    F = load_vector(truss)
    q = np.zeros(2 * number_of_nodes)
    solution = Solution(coordinates, lengths, angles, K, free_dofs, q, np.zeros_like(q),
                        np.zeros(number_of_rods), np.zeros(number_of_rods), False, "", notes)

    if number_of_rods == 0:
        solution.message = "Add rods to build a truss."
        return solution
    if np.any(lengths == 0):
        solution.message = "Two joined nodes sit at the same point."
        return solution
    if not any(SUPPORTS[node.support][0] or SUPPORTS[node.support][1]
               for index, node in enumerate(truss.nodes) if index in connected):
        solution.message = "No supports: pin at least one node."
        return solution

    if free_dofs:
        K_reduced = K[np.ix_(free_dofs, free_dofs)]
        stiffnesses, shapes = np.linalg.eigh(K_reduced)
        if stiffnesses[0] <= 1e-9 * stiffnesses[-1]:
            # The shape with no stiffness shows which node is loose
            loose_dof = free_dofs[int(np.argmax(np.abs(shapes[:, 0])))]
            name = truss.nodes[loose_dof // 2].name
            solution.message = (f"Mechanism: node {name} can move without stretching any rod. "
                                "Add a rod or a support.")
            return solution
        q[free_dofs] = np.linalg.solve(K_reduced, F[free_dofs])

    solution.R = K @ q - F
    solution.R[free_dofs] = 0.0                       # rounding error only
    for index in set(range(number_of_nodes)) - connected:
        solution.R[dofs_of_node(index)] = 0.0         # an unjoined node has no reaction
    solution.forces = rod_forces(truss, lengths, angles, q)
    solution.stresses = solution.forces / (truss.S * 1e-4)
    solution.ok = True
    return solution


def forces_against_load_angle(truss, solution, node, load_angles):
    """Rod forces (rods x angles) as the load on one node turns through `load_angles` (rad).

    The problem is linear: solve once for the other loads, once for a unit load along X and once
    along Y on the chosen node. Every direction is then a mix of the three.
    """
    cases = np.zeros((2 * len(truss.nodes), 3))
    free = solution.free_dofs
    if free:
        loads = np.zeros((2 * len(truss.nodes), 3))
        loads[:, 0] = load_vector(truss, skip_node=node)
        loads[2 * node, 1] = 1.0
        loads[2 * node + 1, 2] = 1.0
        cases[free] = np.linalg.solve(solution.K[np.ix_(free, free)], loads[free])
    others, unit_X, unit_Y = rod_forces(truss, solution.lengths, solution.angles, cases).T
    P = truss.nodes[node].load * 1e3
    return (others[:, None] + P * np.cos(load_angles) * unit_X[:, None]
            + P * np.sin(load_angles) * unit_Y[:, None])


# ---------------------------------------------------------------- ready-made trusses

def handout_truss(L=1.0, theta=45.0, E=210.0, S=1.0, P=10.0, alpha=30.0):
    """Tutorial 4, Exercise 1: A hangs on three rods from the pinned supports B, C and D."""
    half_width = L * np.tan(np.radians(theta))
    nodes = [Node("A", L, 0.0, load=P, load_angle=alpha),
             Node("B", 0.0, -half_width, support="pinned"),
             Node("C", 0.0, 0.0, support="pinned"),
             Node("D", 0.0, half_width, support="pinned")]
    return Truss(nodes, [[0, 1], [0, 2], [0, 3]], E, S)


def two_rod_bracket():
    nodes = [Node("A", 1.0, 1.0, load=10.0),
             Node("B", 0.0, 0.0, support="pinned"),
             Node("C", 1.0, 0.0, support="pinned")]
    return Truss(nodes, [[0, 1], [0, 2]])


def warren_bridge():
    truss = Truss()
    for i in range(5):                                    # bottom chord
        truss.add_node(1.0, float(i))
    for i in range(4):                                    # top chord
        truss.add_node(0.0, i + 0.5)
    truss.nodes[0].support = "pinned"
    truss.nodes[4].support = "slide_y"
    for i in (1, 2, 3):
        truss.nodes[i].load = 10.0
    for i in range(4):
        truss.add_rod(i, i + 1)                           # bottom chord
        truss.add_rod(i, 5 + i)                           # diagonal up
        truss.add_rod(5 + i, i + 1)                       # diagonal down
    for i in range(3):
        truss.add_rod(5 + i, 6 + i)                       # top chord
    return truss


def cantilever():
    truss = Truss()
    truss.add_node(0.0, 0.0, support="pinned")
    truss.add_node(1.0, 0.0, support="pinned")
    for i in (1, 2, 3):
        truss.add_node(0.0, float(i))
        truss.add_node(1.0, float(i))
    truss.nodes[7].load = 5.0
    for i in range(3):
        top, bottom = 2 * i, 2 * i + 1
        truss.add_rod(top, top + 2)
        truss.add_rod(bottom, bottom + 2)
        truss.add_rod(top + 2, bottom + 2)
        truss.add_rod(top, bottom + 2)
    return truss


PRESETS = {
    "Three-rod truss (handout)": handout_truss,
    "Two-rod bracket": two_rod_bracket,
    "Warren bridge": warren_bridge,
    "Cantilever": cantilever,
}


if __name__ == "__main__":
    truss = handout_truss()
    solution = solve_truss(truss)
    print(f"u_A = {solution.q[0] * 1e3:+.4f} mm   v_A = {solution.q[1] * 1e3:+.4f} mm")
    for rod, (a, b) in enumerate(truss.rods):
        print(f"Rod {rod + 1} ({truss.nodes[a].name}{truss.nodes[b].name}): "
              f"N = {solution.forces[rod] / 1e3:+.3f} kN   sigma = {solution.stresses[rod] / 1e6:+.2f} MPa")
