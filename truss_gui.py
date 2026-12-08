"""Three-rod truss: live GUI for the stiffness-method solution in truss_fea_simple.ipynb.

Move a slider and the solution and both plots update straight away.
Run with:  python3 truss_gui.py
"""
import tkinter as tk
from tkinter import ttk

import numpy as np
from matplotlib.figure import Figure
from matplotlib.backends.backend_tkagg import FigureCanvasTkAgg

node_names = ["A", "B", "C", "D"]

# Each rod is given by its (start node, end node): A -> B, A -> C, A -> D
rod_end_nodes = np.array([[0, 1], [0, 2], [0, 3]])
number_of_nodes = 4
number_of_rods = 3

free_dofs = [0, 1]    # the two DOFs of A; B, C and D are pinned


# ---------------------------------------------------------------- solver (same steps as the notebook)

def dofs_of_node(node):
    return [2 * node, 2 * node + 1]


def node_coordinates_for(L, theta):
    return np.array([
        [L,    0.0],                  # A
        [0.0, -L * np.tan(theta)],    # B
        [0.0,  0.0],                  # C
        [0.0,  L * np.tan(theta)],    # D
    ])


def rod_lengths_and_angles(coordinates):
    lengths = np.zeros(number_of_rods)
    angles = np.zeros(number_of_rods)
    for rod, (a, b) in enumerate(rod_end_nodes):
        dX, dY = coordinates[b] - coordinates[a]
        lengths[rod] = np.hypot(dX, dY)
        angles[rod] = np.arctan2(dY, dX)
    return lengths, angles


def global_stiffness_matrix(E, S, lengths, angles):
    K = np.zeros((2 * number_of_nodes, 2 * number_of_nodes))
    for rod, (a, b) in enumerate(rod_end_nodes):
        c, s = np.cos(angles[rod]), np.sin(angles[rod])
        Ke = E * S / lengths[rod] * np.array([
            [ c*c,  c*s, -c*c, -c*s],
            [ c*s,  s*s, -c*s, -s*s],
            [-c*c, -c*s,  c*c,  c*s],
            [-c*s, -s*s,  c*s,  s*s],
        ])
        rod_dofs = dofs_of_node(a) + dofs_of_node(b)
        K[np.ix_(rod_dofs, rod_dofs)] += Ke
    return K


def solve(L, theta, E, S, P, alpha):
    coordinates = node_coordinates_for(L, theta)
    lengths, angles = rod_lengths_and_angles(coordinates)
    K = global_stiffness_matrix(E, S, lengths, angles)

    F = np.zeros(2 * number_of_nodes)
    F[dofs_of_node(0)] = [P * np.cos(alpha), P * np.sin(alpha)]

    q = np.zeros(2 * number_of_nodes)
    q[free_dofs] = np.linalg.solve(K[np.ix_(free_dofs, free_dofs)], F[free_dofs])
    R = K @ q - F

    forces = np.zeros(number_of_rods)
    for rod, (a, b) in enumerate(rod_end_nodes):
        c, s = np.cos(angles[rod]), np.sin(angles[rod])
        u_a, v_a = q[dofs_of_node(a)]
        u_b, v_b = q[dofs_of_node(b)]
        forces[rod] = E * S / lengths[rod] * (c * (u_b - u_a) + s * (v_b - v_a))

    return dict(coordinates=coordinates, lengths=lengths, angles=angles, K=K, q=q, R=R, forces=forces)


def forces_against_load_angle(solution, E, S, P, load_angles):
    # The problem is linear: find A's displacement for a unit load along X and along Y,
    # then any load direction is a mix of the two.
    K_reduced = solution["K"][np.ix_(free_dofs, free_dofs)]
    unit_displacements = np.linalg.solve(K_reduced, np.eye(2))    # columns: unit Fx, unit Fy

    loads = P * np.vstack([np.cos(load_angles), np.sin(load_angles)])    # 2 x n
    displacements_of_A = unit_displacements @ loads                     # 2 x n

    forces = np.zeros((number_of_rods, len(load_angles)))
    for rod in range(number_of_rods):
        c, s = np.cos(solution["angles"][rod]), np.sin(solution["angles"][rod])
        # A is the start node and the far end is fixed, so the elongation is -(c u_A + s v_A)
        elongation = -(c * displacements_of_A[0] + s * displacements_of_A[1])
        forces[rod] = E * S / solution["lengths"][rod] * elongation
    return forces


# ---------------------------------------------------------------- GUI

ROD_COLOURS = ["tab:blue", "tab:orange", "tab:green"]

# name, label, unit, low, high, start value, number of decimals shown
SLIDERS = [
    ("L",     "L  (A to ceiling)",      "m",   0.2, 3.0,  1.0, 2),
    ("theta", "θ  (rods 1, 3 from vertical)", "deg", 5.0, 80.0, 45.0, 1),
    ("E",     "E  (Young's modulus)",   "GPa", 10,  400,  210, 0),
    ("S",     "S  (cross-section)",     "cm²", 0.1, 10.0, 1.0, 2),
    ("P",     "P  (load size)",         "kN",  0.0, 50.0, 10.0, 1),
    ("alpha", "α  (load direction)",    "deg", 0.0, 360.0, 30.0, 1),
    ("scale", "Deformation scale",      "×",   1,   2000, 300, 0),
]


def slider_limit(name):
    return next(high for slider, _label, _unit, _low, high, *_ in SLIDERS if slider == name)


class TrussApp:
    def __init__(self, root):
        self.root = root
        root.title("Three-rod truss: stiffness method")

        controls = ttk.Frame(root, padding=10)
        controls.pack(side=tk.LEFT, fill=tk.Y)

        self.values = {}
        self.value_labels = {}
        for row, (name, label, unit, low, high, start, decimals) in enumerate(SLIDERS):
            ttk.Label(controls, text=label).grid(row=2 * row, column=0, columnspan=2, sticky="w", pady=(8, 0))
            variable = tk.DoubleVar(value=start)
            self.values[name] = variable
            ttk.Scale(controls, from_=low, to=high, variable=variable, length=260,
                      command=lambda _value: self.update()).grid(row=2 * row + 1, column=0, sticky="we")
            value_label = ttk.Label(controls, width=11, anchor="e")
            value_label.grid(row=2 * row + 1, column=1, sticky="e")
            self.value_labels[name] = (value_label, unit, decimals)

        ttk.Button(controls, text="Reset", command=self.reset).grid(row=2 * len(SLIDERS), column=0,
                                                                     columnspan=2, pady=12, sticky="we")

        self.results = tk.Text(controls, width=42, height=17, font=("Menlo", 11), relief="flat",
                               background=root.cget("background"))
        self.results.grid(row=2 * len(SLIDERS) + 1, column=0, columnspan=2, sticky="nwe")

        self.figure = Figure(figsize=(11, 5.5), layout="constrained")
        self.truss_axes = self.figure.add_subplot(1, 2, 1)
        self.angle_axes = self.figure.add_subplot(1, 2, 2)
        self.canvas = FigureCanvasTkAgg(self.figure, master=root)
        self.canvas.get_tk_widget().pack(side=tk.RIGHT, fill=tk.BOTH, expand=True)

        self.update()

    def reset(self):
        for name, *_rest, start, _decimals in SLIDERS:
            self.values[name].set(start)
        self.update()

    def read_inputs(self):
        v = {name: variable.get() for name, variable in self.values.items()}
        for name, (label, unit, decimals) in self.value_labels.items():
            label.config(text=f"{v[name]:.{decimals}f} {unit}")
        # Convert to SI units
        return dict(L=v["L"], theta=np.radians(v["theta"]), E=v["E"] * 1e9, S=v["S"] * 1e-4,
                    P=v["P"] * 1e3, alpha=np.radians(v["alpha"]), scale=v["scale"])

    def update(self):
        inputs = self.read_inputs()
        solution = solve(inputs["L"], inputs["theta"], inputs["E"], inputs["S"], inputs["P"], inputs["alpha"])
        self.show_results(inputs, solution)
        self.draw_truss(inputs, solution)
        self.draw_forces_against_angle(inputs, solution)
        self.canvas.draw_idle()

    def show_results(self, inputs, solution):
        q, R, forces = solution["q"], solution["R"], solution["forces"]
        lines = [f"u_A = {q[0] * 1e3:+9.4f} mm   (along X)",
                 f"v_A = {q[1] * 1e3:+9.4f} mm   (along Y)",
                 ""]
        for rod in range(number_of_rods):
            state = "tension" if forces[rod] > 0 else "compression" if forces[rod] < 0 else ""
            lines.append(f"Rod {rod + 1}: N = {forces[rod] / 1e3:+8.3f} kN  "
                         f"σ = {forces[rod] / inputs['S'] / 1e6:+8.2f} MPa  {state}")
        lines.append("")
        for node in [1, 2, 3]:
            Rx, Ry = R[dofs_of_node(node)]
            lines.append(f"Support {node_names[node]}: R_x = {Rx / 1e3:+8.3f} kN, R_y = {Ry / 1e3:+8.3f} kN")
        lines += ["", "L scales every rod together: forces don't",
                  "change with L, displacements grow with L."]
        self.results.config(state="normal")
        self.results.delete("1.0", tk.END)
        self.results.insert(tk.END, "\n".join(lines))
        self.results.config(state="disabled")

    def draw_truss(self, inputs, solution):
        ax = self.truss_axes
        ax.clear()
        coordinates = solution["coordinates"]
        deformed = coordinates + inputs["scale"] * solution["q"].reshape(number_of_nodes, 2)

        for rod, (a, b) in enumerate(rod_end_nodes):
            # Plot Y horizontally and X vertically, so the picture matches the handout
            ax.plot(coordinates[[a, b], 1], coordinates[[a, b], 0], "k--", linewidth=1)
            ax.plot(deformed[[a, b], 1], deformed[[a, b], 0], color=ROD_COLOURS[rod], linewidth=3,
                    label=f"Rod {rod + 1}: {solution['forces'][rod] / 1e3:+.2f} kN")

        for node in range(number_of_nodes):
            ax.text(coordinates[node, 1], coordinates[node, 0], "  " + node_names[node], fontsize=11)

        # Load arrow at the deformed A, pointing the way the load acts, length proportional to P
        # Fixed view sized for the largest L, so changing L visibly grows or shrinks the truss
        L_max = slider_limit("L")
        half_width = L_max * np.tan(inputs["theta"])
        reach = 0.35 * max(2 * half_width, L_max)
        P_max = slider_limit("P")
        arrow_length = reach * (inputs["P"] / 1e3) / P_max
        dX = arrow_length * np.cos(inputs["alpha"])
        dY = arrow_length * np.sin(inputs["alpha"])
        A = deformed[0]
        if arrow_length > 0:
            ax.annotate("", xy=(A[1] + dY, A[0] + dX), xytext=(A[1], A[0]),
                        arrowprops=dict(arrowstyle="-|>", color="crimson", linewidth=2))
        label_offset = max(arrow_length, 0.05 * L_max) * 1.15
        ax.text(A[1] + label_offset * np.sin(inputs["alpha"]), A[0] + label_offset * np.cos(inputs["alpha"]),
                f"P = {inputs['P'] / 1e3:.1f} kN", color="crimson", fontsize=11, ha="center", va="center")

        ax.axhline(0, color="grey", linewidth=4, alpha=0.4)    # ceiling
        margin = 1.3 * reach
        ax.set_xlim(-half_width - margin, half_width + margin)
        ax.set_ylim(L_max + margin, -margin)    # X points down
        ax.set_aspect("equal", adjustable="box")
        ax.set_xlabel("Y (m)")
        ax.set_ylabel("X (m)")
        ax.set_title(f"Undeformed (dashed) and deformed, displacements ×{inputs['scale']:.0f}")
        ax.legend(loc="lower left", fontsize=9)

    def draw_forces_against_angle(self, inputs, solution):
        ax = self.angle_axes
        ax.clear()
        load_angles = np.linspace(0, 2 * np.pi, 361)
        forces = forces_against_load_angle(solution, inputs["E"], inputs["S"], inputs["P"], load_angles)

        for rod, (a, b) in enumerate(rod_end_nodes):
            ax.plot(np.degrees(load_angles), forces[rod] / 1e3, color=ROD_COLOURS[rod], linewidth=2,
                    label=f"Rod {rod + 1} ({node_names[a]}{node_names[b]})")
            ax.plot(np.degrees(inputs["alpha"]), solution["forces"][rod] / 1e3, "o", color=ROD_COLOURS[rod])

        ax.axhline(0, color="k", linewidth=1)
        ax.axvline(np.degrees(inputs["alpha"]), color="grey", linestyle="--", linewidth=1)
        ax.set_xlim(0, 360)
        ax.set_xticks(np.arange(0, 361, 45))
        ax.set_xlabel("Load angle α (deg, from X towards Y)")
        ax.set_ylabel("Axial force N (kN)")
        ax.set_title("Axial force against load angle (positive = tension)")
        ax.grid(True, alpha=0.3)
        ax.legend(loc="upper right", fontsize=9)


if __name__ == "__main__":
    root = tk.Tk()
    TrussApp(root)
    root.mainloop()
