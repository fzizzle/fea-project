"""Three-rod truss: live GUI for the stiffness-method solution in truss_fea_simple.ipynb.

Move a slider (or type a value) and the solution and both plots update straight away.
The window adapts to its size: the plots sit side by side when there is room and stack
when the window is narrow, and the control sidebar scrolls when the window is short.
Run with:  python3 truss_gui.py
"""
import sys
import tkinter as tk
import tkinter.font as tkfont
from tkinter import ttk

import numpy as np
from matplotlib.figure import Figure
from matplotlib.patches import Rectangle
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


# ---------------------------------------------------------------- look

# Same palette as the report, so the app and the report read as one piece of work
PALETTE = dict(ground="#f7f8fb", panel="#ffffff", ink="#2b3040", soft="#5c6579",
               edge="#525b71", line="#d4d9e4", fill="#b7bfd0",
               accent="#3f7ee8", hot="#c2548a", result="#2f9466")

# One colour, line style and marker per rod (rod 1 blue solid, rod 2 pink dashed, rod 3 green dash-dot)
ROD_STYLES = [
    dict(color=PALETTE["accent"], linestyle="-"),
    dict(color=PALETTE["hot"], linestyle=(0, (6, 2.5))),
    dict(color=PALETTE["result"], linestyle=(0, (6, 2, 1.5, 2))),
]
ROD_MARKERS = [
    dict(marker="o", markerfacecolor=PALETTE["accent"]),     # filled circle
    dict(marker="o", markerfacecolor="white"),               # open circle
    dict(marker="s", markerfacecolor=PALETTE["result"]),     # square
]

SIDEBAR_WIDTH = 330          # px
WIDE_LAYOUT_RATIO = 1.25     # plot area wider than this (width / height): plots side by side

# group, then: name, label, unit, low, high, start value, number of decimals shown
CONTROL_GROUPS = [
    ("Geometry", [("L",     "L   height of A below ceiling", "m",   0.2, 3.0,  1.0,  2),
                  ("theta", "θ   rods 1, 3 from vertical",   "deg", 5.0, 80.0, 45.0, 1)]),
    ("Material", [("E",     "E   Young's modulus",           "GPa", 10,  400,  210,  0),
                  ("S",     "S   cross-section",             "cm²", 0.1, 10.0, 1.0,  2)]),
    ("Load",     [("P",     "P   load size",                 "kN",  0.0, 50.0, 10.0, 1),
                  ("alpha", "α   load direction",            "deg", 0.0, 360.0, 30.0, 1)]),
    ("View",     [("scale", "Deformation scale",             "×",   1,   2000, 300,  0)]),
]
SLIDERS = [slider for _group, sliders in CONTROL_GROUPS for slider in sliders]


def slider_limit(name):
    return next(high for slider, _label, _unit, _low, high, *_ in SLIDERS if slider == name)


def apply_style(root):
    """Light theme for the ttk widgets, built on 'clam' so it looks the same on every platform."""
    p = PALETTE
    base = tkfont.nametofont("TkDefaultFont")
    family, size = base.actual("family"), abs(base.actual("size"))
    fonts = dict(normal=(family, size), small=(family, size - 1), bold=(family, size, "bold"),
                 title=(family, size + 1, "bold"), mono=("Menlo" if sys.platform == "darwin" else "Consolas", size - 1))

    style = ttk.Style(root)
    style.theme_use("clam")
    root.configure(background=p["ground"])

    style.configure(".", background=p["ground"], foreground=p["ink"], font=fonts["normal"],
                    bordercolor=p["line"], lightcolor=p["line"], darkcolor=p["line"], focuscolor=p["accent"])
    style.configure("Card.TFrame", background=p["panel"], relief="solid", borderwidth=1)
    style.configure("CardTitle.TLabel", background=p["ground"], foreground=p["accent"], font=fonts["bold"])
    style.configure("Card.TLabel", background=p["panel"], foreground=p["ink"])
    style.configure("Soft.TLabel", background=p["panel"], foreground=p["soft"], font=fonts["small"])
    style.configure("Title.TLabel", background=p["ground"], foreground=p["ink"], font=fonts["title"])
    style.configure("Value.TLabel", background=p["panel"], foreground=p["ink"], font=fonts["mono"])
    style.configure("TEntry", fieldbackground="white", foreground=p["ink"], padding=(4, 1))
    style.configure("Horizontal.TScale", background=p["accent"], troughcolor=p["line"],
                    lightcolor=p["accent"], darkcolor=p["accent"], bordercolor=p["line"], gripcount=0)
    style.map("Horizontal.TScale", background=[("active", p["accent"])])
    style.configure("TButton", background=p["panel"], foreground=p["ink"], padding=(10, 4))
    style.map("TButton", background=[("active", p["line"])])
    style.configure("Treeview", background=p["panel"], fieldbackground=p["panel"], foreground=p["ink"],
                    font=fonts["mono"], rowheight=int(size * 1.9), borderwidth=0)
    style.configure("Treeview.Heading", background=p["ground"], foreground=p["soft"],
                    font=fonts["small"], relief="flat", borderwidth=0)
    style.map("Treeview", background=[("selected", p["panel"])], foreground=[("selected", p["ink"])])
    style.map("Treeview.Heading", background=[("active", p["ground"])])
    style.configure("Vertical.TScrollbar", background=p["line"], troughcolor=p["ground"], arrowsize=0)
    return fonts


# ---------------------------------------------------------------- GUI

class ScrollableFrame(ttk.Frame):
    """A frame whose content scrolls vertically when the window is too short to show it all."""

    def __init__(self, parent, width):
        super().__init__(parent)
        self.canvas = tk.Canvas(self, width=width, highlightthickness=0, background=PALETTE["ground"])
        self.scrollbar = ttk.Scrollbar(self, orient="vertical", command=self.canvas.yview)
        self.content = ttk.Frame(self.canvas)
        self.window = self.canvas.create_window(0, 0, window=self.content, anchor="nw")
        self.canvas.configure(yscrollcommand=self.scrollbar.set)

        self.canvas.grid(row=0, column=0, sticky="nsew")
        self.scrollbar.grid(row=0, column=1, sticky="ns")
        self.rowconfigure(0, weight=1)

        self.content.bind("<Configure>", self._refresh)
        self.canvas.bind("<Configure>", self._refresh)
        # Scroll with the mouse wheel only while the pointer is over the sidebar
        self.bind("<Enter>", lambda _e: self.bind_all("<MouseWheel>", self._on_wheel))
        self.bind("<Leave>", lambda _e: self.unbind_all("<MouseWheel>"))

    def _refresh(self, _event=None):
        # Wait until Tk has finished laying out the window, then measure
        if not getattr(self, "_refresh_pending", False):
            self._refresh_pending = True
            self.after_idle(self._sync)

    def _sync(self):
        self._refresh_pending = False
        self.canvas.itemconfigure(self.window, width=self.canvas.winfo_width())
        self.canvas.configure(scrollregion=self.canvas.bbox("all"))
        # Show the scrollbar only when the content is taller than the visible area
        if self.content.winfo_reqheight() > self.canvas.winfo_height():
            self.scrollbar.grid()
        else:
            self.scrollbar.grid_remove()
            self.canvas.yview_moveto(0)

    def _on_wheel(self, event):
        if self.content.winfo_reqheight() <= self.canvas.winfo_height():
            return
        step = event.delta if sys.platform == "darwin" else event.delta // 120
        self.canvas.yview_scroll(-step, "units")


class TrussApp:
    def __init__(self, root):
        self.root = root
        root.title("Three-rod truss: stiffness method")
        self.fonts = apply_style(root)

        # Open at a size that suits the screen, and allow shrinking down to a small window
        width = min(1440, int(root.winfo_screenwidth() * 0.92))
        height = min(880, int(root.winfo_screenheight() * 0.85))
        root.geometry(f"{width}x{height}")
        root.minsize(780, 520)

        root.columnconfigure(1, weight=1)
        root.rowconfigure(0, weight=1)

        sidebar = ScrollableFrame(root, SIDEBAR_WIDTH)
        sidebar.grid(row=0, column=0, sticky="ns")
        self.build_sidebar(sidebar.content)

        plot_area = ttk.Frame(root, padding=(4, 8, 8, 8))
        plot_area.grid(row=0, column=1, sticky="nsew")
        # Let the window decide the plot size; otherwise the canvas keeps asking for its old size
        plot_area.pack_propagate(False)
        self.figure = Figure(facecolor=PALETTE["ground"], layout="constrained")
        self.canvas = FigureCanvasTkAgg(self.figure, master=plot_area)
        self.canvas.get_tk_widget().configure(background=PALETTE["ground"], highlightthickness=0)
        self.canvas.get_tk_widget().pack(fill=tk.BOTH, expand=True)
        self.canvas.get_tk_widget().bind("<Configure>", self.on_resize, add="+")

        self.layout = None
        self.font_size = 10
        self.pending_update = None
        self.set_layout("wide")
        self.update()

    # ------------------------------------------------------------ sidebar

    def build_sidebar(self, parent):
        parent.columnconfigure(0, weight=1)
        ttk.Label(parent, text="Three-rod truss", style="Title.TLabel").grid(
            row=0, column=0, sticky="w", padx=12, pady=(12, 2))

        self.values = {}
        self.entries = {}
        row = 1
        for group, sliders in CONTROL_GROUPS:
            card = self.make_card(parent, row, group)
            for i, slider in enumerate(sliders):
                self.add_slider(card, 2 * i, *slider)
            row += 1

        ttk.Button(parent, text="Reset all", command=self.reset).grid(row=row, column=0, sticky="ew", padx=10, pady=(4, 6))
        row += 1

        results = self.make_card(parent, row, "Results")

        self.displacement_label = ttk.Label(results, style="Value.TLabel", justify="left")
        self.displacement_label.grid(row=0, column=0, sticky="w", pady=(2, 6))

        self.rod_table = self.make_table(results, 1, [("rod", "Rod", 48), ("N", "N (kN)", 74),
                                                      ("sigma", "σ (MPa)", 74), ("state", "State", 92)])
        for rod in range(number_of_rods):
            self.rod_table.tag_configure(f"rod{rod}", foreground=ROD_STYLES[rod]["color"])

        self.support_table = self.make_table(results, 2, [("node", "Support", 78), ("Rx", "R_x (kN)", 96),
                                                          ("Ry", "R_y (kN)", 96)])

        ttk.Label(results, style="Soft.TLabel", wraplength=SIDEBAR_WIDTH - 50, justify="left",
                  text="Positive N is tension. L, E and S change the displacements but not "
                       "the rod forces.").grid(row=3, column=0, sticky="w", pady=(6, 0))

    def make_card(self, parent, row, title):
        """A titled white panel; returns the frame to put widgets in."""
        holder = ttk.Frame(parent)
        holder.grid(row=row, column=0, sticky="ew", padx=10, pady=(6, 4))
        holder.columnconfigure(0, weight=1)
        ttk.Label(holder, text=title, style="CardTitle.TLabel").grid(row=0, column=0, sticky="w", pady=(0, 3))
        card = ttk.Frame(holder, style="Card.TFrame", padding=(10, 4, 10, 8))
        card.grid(row=1, column=0, sticky="ew")
        card.columnconfigure(0, weight=1)
        return card

    def add_slider(self, card, row, name, label, unit, low, high, start, decimals):
        variable = tk.DoubleVar(value=start)
        self.values[name] = variable

        ttk.Label(card, text=label, style="Card.TLabel").grid(row=row, column=0, sticky="w", pady=(6, 0))
        text = tk.StringVar(value=f"{start:.{decimals}f}")
        entry = ttk.Entry(card, textvariable=text, width=7, justify="right")
        entry.grid(row=row, column=1, sticky="e", pady=(6, 0))
        ttk.Label(card, text=unit, style="Soft.TLabel", width=4).grid(row=row, column=2, sticky="w", padx=(4, 0), pady=(6, 0))
        self.entries[name] = (text, decimals)

        def slider_moved(_value):
            text.set(f"{variable.get():.{decimals}f}")
            self.schedule_update()

        def entry_committed(_event=None):
            # Typed value: clamp it to the slider range; anything unreadable goes back to the slider value
            try:
                value = min(max(float(text.get().replace(",", ".")), low), high)
                variable.set(value)
            except ValueError:
                pass
            text.set(f"{variable.get():.{decimals}f}")
            self.schedule_update()

        entry.bind("<Return>", entry_committed)
        entry.bind("<FocusOut>", entry_committed)
        ttk.Scale(card, from_=low, to=high, variable=variable, command=slider_moved).grid(
            row=row + 1, column=0, columnspan=3, sticky="ew", pady=(2, 0))

    def make_table(self, parent, row, columns):
        table = ttk.Treeview(parent, columns=[key for key, _title, _width in columns], show="headings",
                             height=number_of_rods, selectmode="none")
        for key, title, width in columns:
            table.heading(key, text=title, anchor="e" if key not in ("rod", "node", "state") else "w")
            table.column(key, width=width, minwidth=width, stretch=False,
                         anchor="e" if key not in ("rod", "node", "state") else "w")
        table.grid(row=row, column=0, sticky="w", pady=(4, 2))
        return table

    def reset(self):
        for name, *_rest, start, decimals in SLIDERS:
            self.values[name].set(start)
            self.entries[name][0].set(f"{start:.{decimals}f}")
        self.schedule_update()

    # ------------------------------------------------------------ layout

    def on_resize(self, event):
        # Pick the plot arrangement from the shape of the plot area, and the font size from its size
        self.font_size = 9 if min(event.width, event.height) < 520 else 10
        self.set_layout("wide" if event.width >= WIDE_LAYOUT_RATIO * event.height else "tall")
        self.schedule_update()

    def set_layout(self, layout):
        if layout == self.layout:
            return
        self.layout = layout
        self.figure.clear()
        if layout == "wide":    # side by side
            grid = self.figure.add_gridspec(1, 2, width_ratios=[1.35, 1])
            self.truss_axes = self.figure.add_subplot(grid[0, 0])
            self.angle_axes = self.figure.add_subplot(grid[0, 1])
        else:                   # stacked
            grid = self.figure.add_gridspec(2, 1, height_ratios=[1.3, 1])
            self.truss_axes = self.figure.add_subplot(grid[0, 0])
            self.angle_axes = self.figure.add_subplot(grid[1, 0])

    # ------------------------------------------------------------ updating

    def schedule_update(self):
        # Slider drags and window resizes fire many events: redraw once they pause for a moment
        if self.pending_update is None:
            self.pending_update = self.root.after(15, self.update)

    def read_inputs(self):
        v = {name: variable.get() for name, variable in self.values.items()}
        # Convert to SI units
        return dict(L=v["L"], theta=np.radians(v["theta"]), E=v["E"] * 1e9, S=v["S"] * 1e-4,
                    P=v["P"] * 1e3, alpha=np.radians(v["alpha"]), scale=v["scale"])

    def update(self):
        self.pending_update = None
        inputs = self.read_inputs()
        solution = solve(inputs["L"], inputs["theta"], inputs["E"], inputs["S"], inputs["P"], inputs["alpha"])
        self.show_results(inputs, solution)
        self.draw_truss(inputs, solution)
        self.draw_forces_against_angle(inputs, solution)
        self.canvas.draw_idle()

    def show_results(self, inputs, solution):
        q, R, forces = solution["q"], solution["R"], solution["forces"]
        self.displacement_label.config(text=f"u_A = {q[0] * 1e3:+.4f} mm  (along X)\n"
                                            f"v_A = {q[1] * 1e3:+.4f} mm  (along Y)")

        self.rod_table.delete(*self.rod_table.get_children())
        for rod, (a, b) in enumerate(rod_end_nodes):
            N = forces[rod]
            state = "tension" if N > 0 else "compression" if N < 0 else "—"
            self.rod_table.insert("", tk.END, tags=(f"rod{rod}",), values=(
                f"{rod + 1} {node_names[a]}{node_names[b]}", f"{N / 1e3:+.3f}",
                f"{N / inputs['S'] / 1e6:+.2f}", state))

        self.support_table.delete(*self.support_table.get_children())
        for node in [1, 2, 3]:
            Rx, Ry = R[dofs_of_node(node)]
            self.support_table.insert("", tk.END, values=(node_names[node], f"{Rx / 1e3:+.3f}", f"{Ry / 1e3:+.3f}"))

    def style_axes(self, ax, title):
        p, size = PALETTE, self.font_size
        ax.set_facecolor(p["ground"])
        for spine in ax.spines.values():
            spine.set_color(p["line"])
        ax.tick_params(colors=p["soft"], labelsize=size - 1)
        ax.xaxis.label.set_color(p["soft"])
        ax.yaxis.label.set_color(p["soft"])
        ax.xaxis.label.set_size(size)
        ax.yaxis.label.set_size(size)
        ax.set_title(title, color=p["ink"], fontsize=size + 1, loc="left")

    def draw_truss(self, inputs, solution):
        p, size = PALETTE, self.font_size
        ax = self.truss_axes
        ax.clear()
        coordinates = solution["coordinates"]
        deformed = coordinates + inputs["scale"] * solution["q"].reshape(number_of_nodes, 2)

        # View fitted to the current truss, with room around it for the load arrow
        L = inputs["L"]
        half_width = L * np.tan(inputs["theta"])
        reach = 0.35 * max(2 * half_width, L)
        margin = 1.3 * reach

        # Ceiling, drawn as a hatched strip above the Y axis
        ceiling = Rectangle((-half_width - margin, -0.06 * L), 2 * (half_width + margin), 0.06 * L,
                            facecolor=p["line"], edgecolor=p["edge"], hatch="////", linewidth=0)
        ax.add_patch(ceiling)
        ax.axhline(0, color=p["edge"], linewidth=1.2)

        # Plot Y horizontally and X vertically, so the picture matches the handout
        for rod, (a, b) in enumerate(rod_end_nodes):
            ax.plot(coordinates[[a, b], 1], coordinates[[a, b], 0], color=p["soft"], linestyle=":", linewidth=1.2,
                    label="Undeformed" if rod == 0 else None)
            ax.plot(deformed[[a, b], 1], deformed[[a, b], 0], linewidth=3, solid_capstyle="round",
                    label=f"Rod {rod + 1}: {solution['forces'][rod] / 1e3:+.2f} kN", **ROD_STYLES[rod])

        # Supports (pins) and node A
        ax.plot(coordinates[1:, 1], coordinates[1:, 0], "o", markersize=7, markerfacecolor="white",
                markeredgecolor=p["edge"], markeredgewidth=1.5, linestyle="none", zorder=5)
        ax.plot(deformed[0, 1], deformed[0, 0], "o", markersize=8, markerfacecolor=p["fill"],
                markeredgecolor=p["edge"], markeredgewidth=1.5, zorder=6)
        label_offsets = [(-16, -4), (-14, -16), (7, -16), (7, -16)]    # A left; B, C, D just below the pins
        for node in range(number_of_nodes):
            ax.annotate(node_names[node], (coordinates[node, 1], coordinates[node, 0]), textcoords="offset points",
                        xytext=label_offsets[node], fontsize=size, color=p["ink"], fontweight="bold")

        # Load arrow at the deformed A, pointing the way the load acts; it grows with P but stays visible
        P_max = slider_limit("P")
        arrow_length = reach * (0.5 + 0.5 * (inputs["P"] / 1e3) / P_max) if inputs["P"] > 0 else 0.0
        dX, dY = arrow_length * np.cos(inputs["alpha"]), arrow_length * np.sin(inputs["alpha"])
        A = deformed[0]
        if arrow_length > 0:
            ax.annotate("", xy=(A[1] + dY, A[0] + dX), xytext=(A[1], A[0]),
                        arrowprops=dict(arrowstyle="-|>", color=p["ink"], linewidth=2, mutation_scale=16))
        label_offset = max(arrow_length, 0.05 * L) + 0.12 * reach
        ax.text(A[1] + label_offset * np.sin(inputs["alpha"]), A[0] + label_offset * np.cos(inputs["alpha"]),
                f"P = {inputs['P'] / 1e3:.1f} kN", color=p["ink"], fontsize=size, ha="center", va="center",
                bbox=dict(boxstyle="round,pad=0.2", facecolor=p["ground"], edgecolor="none", alpha=0.85))

        ax.set_xlim(-half_width - margin, half_width + margin)
        ax.set_ylim(L + margin, -0.06 * L - 0.15 * margin)    # X points down
        ax.set_aspect("equal", adjustable="box")
        ax.set_xlabel("Y (m)")
        ax.set_ylabel("X (m)")
        self.style_axes(ax, f"Deformed truss (displacements ×{inputs['scale']:.0f})")
        ax.legend(loc="lower left", fontsize=size - 1, frameon=True, facecolor="white", edgecolor=p["line"],
                  handlelength=3)

    def draw_forces_against_angle(self, inputs, solution):
        p, size = PALETTE, self.font_size
        ax = self.angle_axes
        ax.clear()
        load_angles = np.linspace(0, 2 * np.pi, 361)
        forces = forces_against_load_angle(solution, inputs["E"], inputs["S"], inputs["P"], load_angles)

        ax.axhline(0, color=p["edge"], linewidth=1)
        ax.axvline(np.degrees(inputs["alpha"]), color=p["soft"], linestyle="--", linewidth=1)
        for rod, (a, b) in enumerate(rod_end_nodes):
            ax.plot(np.degrees(load_angles), forces[rod] / 1e3, linewidth=2,
                    label=f"Rod {rod + 1} ({node_names[a]}{node_names[b]})", **ROD_STYLES[rod])
            ax.plot(np.degrees(inputs["alpha"]), solution["forces"][rod] / 1e3, markersize=7, linestyle="none",
                    markeredgecolor=ROD_STYLES[rod]["color"], markeredgewidth=1.5, zorder=5, **ROD_MARKERS[rod])

        # Label each curve at its peak instead of using a legend, so nothing covers the curves
        peak = max(np.abs(forces).max() / 1e3, 1e-9)
        if inputs["P"] > 0:
            for rod in range(number_of_rods):
                i = int(np.argmax(forces[rod]))
                angle = np.degrees(load_angles[i])
                ha = "left" if angle < 20 else "right" if angle > 340 else "center"
                ax.annotate(f"Rod {rod + 1}", (angle, forces[rod, i] / 1e3), textcoords="offset points",
                            xytext=(0, 5), ha=ha, va="bottom", fontsize=size, fontweight="bold",
                            color=ROD_STYLES[rod]["color"])

        ax.set_xlim(0, 360)
        ax.set_ylim(-1.15 * peak, 1.25 * peak)
        ax.set_xticks(np.arange(0, 361, 45))
        ax.grid(True, color=p["line"], linewidth=0.8)
        ax.set_xlabel("Load angle α (deg, from X towards Y)")
        ax.set_ylabel("Axial force N (kN), + = tension")
        self.style_axes(ax, "Rod forces as the load turns (markers: current α)")


if __name__ == "__main__":
    root = tk.Tk()
    TrussApp(root)
    root.mainloop()
