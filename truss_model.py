"""Stiffness-method solver for any plane truss of pin-jointed rods.

Same steps as truss_fea_simple.ipynb, written for any number of nodes and rods:
geometry, element matrices, assembly, supports, solve, reactions and rod forces.
Axes follow the handout: X down, Y right. Node n owns DOFs 2n (u, along X) and 2n+1 (v, along Y).
"""
from dataclasses import dataclass, field

import numpy as np

# Which of (u, v) each support type holds at zero
SUPPORT_TYPES = {
    "free":       (False, False),
    "pinned":     (True, True),
    "fix X only": (True, False),    # roller: slides along Y
    "fix Y only": (False, True),    # roller: slides along X
}

UNSTABLE_MESSAGE = ("The structure can move freely, so it has no unique solution: "
                    "add a rod or a support.")


@dataclass
class Structure:
    names: list = field(default_factory=list)
    coordinates: np.ndarray = field(default_factory=lambda: np.zeros((0, 2)))
    supports: list = field(default_factory=list)
    rods: np.ndarray = field(default_factory=lambda: np.zeros((0, 2), dtype=int))

    @property
    def number_of_nodes(self):
        return len(self.names)

    @property
    def number_of_rods(self):
        return len(self.rods)

    def add_node(self, name, X, Y, support="free"):
        if support not in SUPPORT_TYPES:
            raise ValueError(f"unknown support type {support!r}")
        self.names.append(name)
        self.coordinates = np.vstack([self.coordinates, [X, Y]])
        self.supports.append(support)

    def remove_node(self, node):
        """Remove a node and every rod attached to it; later nodes move down one number."""
        keep = ~np.any(self.rods == node, axis=1)
        rods = self.rods[keep]
        rods[rods > node] -= 1
        self.rods = rods
        del self.names[node]
        del self.supports[node]
        self.coordinates = np.delete(self.coordinates, node, axis=0)

    def add_rod(self, a, b):
        if a == b:
            raise ValueError("a rod needs two different nodes")
        if not (0 <= a < self.number_of_nodes and 0 <= b < self.number_of_nodes):
            raise ValueError("rod end is not a node")
        self.rods = np.vstack([self.rods, [a, b]]).astype(int)

    def remove_rod(self, rod):
        self.rods = np.delete(self.rods, rod, axis=0)

    def copy(self):
        return Structure(list(self.names), self.coordinates.copy(), list(self.supports), self.rods.copy())


def default_structure(L=1.0, theta=np.radians(45)):
    """The handout truss: A hangs on rods AB, AC, AD from supports B, C, D on the ceiling."""
    structure = Structure()
    structure.add_node("A", L, 0.0, "free")
    structure.add_node("B", 0.0, -L * np.tan(theta), "pinned")
    structure.add_node("C", 0.0, 0.0, "pinned")
    structure.add_node("D", 0.0, L * np.tan(theta), "pinned")
    for end in (1, 2, 3):
        structure.add_rod(0, end)
    return structure


def dofs_of_node(node):
    return [2 * node, 2 * node + 1]


def free_dofs_of(structure):
    return [dof for node, support in enumerate(structure.supports)
            for dof, held in zip(dofs_of_node(node), SUPPORT_TYPES[support]) if not held]


def load_vector(structure, node, P, alpha):
    """Load P at angle alpha (from X towards Y) on one node."""
    F = np.zeros(2 * structure.number_of_nodes)
    F[dofs_of_node(node)] = [P * np.cos(alpha), P * np.sin(alpha)]
    return F


def rod_lengths_and_angles(structure):
    d = structure.coordinates[structure.rods[:, 1]] - structure.coordinates[structure.rods[:, 0]]
    return np.hypot(d[:, 0], d[:, 1]), np.arctan2(d[:, 1], d[:, 0])


def global_stiffness_matrix(structure, E, S, lengths, angles):
    K = np.zeros((2 * structure.number_of_nodes, 2 * structure.number_of_nodes))
    for rod, (a, b) in enumerate(structure.rods):
        c, s = np.cos(angles[rod]), np.sin(angles[rod])
        B = np.array([-c, -s, c, s])
        rod_dofs = dofs_of_node(a) + dofs_of_node(b)
        K[np.ix_(rod_dofs, rod_dofs)] += E * S / lengths[rod] * np.outer(B, B)
    return K


def rod_forces(structure, E, S, lengths, angles, q):
    a, b = structure.rods[:, 0], structure.rods[:, 1]
    du = q[2 * b] - q[2 * a]
    dv = q[2 * b + 1] - q[2 * a + 1]
    return E * S / lengths * (np.cos(angles) * du + np.sin(angles) * dv)


def is_stable(K_reduced):
    if K_reduced.size == 0:
        return True
    scale = np.abs(K_reduced).max()
    if scale == 0:
        return False
    return np.linalg.matrix_rank(K_reduced, tol=1e-9 * scale) == len(K_reduced)


def solve_structure(structure, E, S, F):
    """Solve K q = F + R. Returns a dict; 'stable' is False when the structure can move freely."""
    n_dofs = 2 * structure.number_of_nodes
    lengths, angles = rod_lengths_and_angles(structure)
    if np.any(lengths == 0):
        raise ValueError("two rod ends are at the same point")
    K = global_stiffness_matrix(structure, E, S, lengths, angles)
    free = free_dofs_of(structure)
    K_reduced = K[np.ix_(free, free)]

    solution = dict(coordinates=structure.coordinates, lengths=lengths, angles=angles, K=K,
                    free_dofs=free, q=np.zeros(n_dofs), R=np.zeros(n_dofs),
                    forces=np.zeros(structure.number_of_rods), stable=True, message="")
    if not is_stable(K_reduced):
        solution.update(stable=False, message=UNSTABLE_MESSAGE)
        return solution

    q = np.zeros(n_dofs)
    q[free] = np.linalg.solve(K_reduced, F[free])
    R = K @ q - F
    R[free] = 0.0    # free DOFs carry no reaction; clear rounding noise
    solution.update(q=q, R=R, forces=rod_forces(structure, E, S, lengths, angles, q))
    return solution


def forces_against_load_angle(structure, solution, E, S, P, node, load_angles):
    """Rod forces (rods x angles) as a load P on one node turns through load_angles.

    The problem is linear: solve once for a unit load along X and once along Y,
    then every load direction is a mix of the two.
    """
    if not solution["stable"]:
        return np.zeros((structure.number_of_rods, len(load_angles)))
    free = solution["free_dofs"]
    K_reduced = solution["K"][np.ix_(free, free)]
    unit_forces = []
    for alpha in (0.0, np.pi / 2):
        q = np.zeros(2 * structure.number_of_nodes)
        q[free] = np.linalg.solve(K_reduced, load_vector(structure, node, 1.0, alpha)[free])
        unit_forces.append(rod_forces(structure, E, S, solution["lengths"], solution["angles"], q))
    unit_forces = np.column_stack(unit_forces)                         # rods x 2
    loads = P * np.vstack([np.cos(load_angles), np.sin(load_angles)])  # 2 x angles
    return unit_forces @ loads
