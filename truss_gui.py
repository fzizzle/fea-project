"""Truss editor: build a 2D truss with the mouse and see the stiffness-method solution live.

Start from the handout's three-rod truss, then change anything: drag nodes, add or delete nodes
and rods, set supports and loads, and adjust E and S. The solution, the deformed shape and the
rod forces update after every change. The solver is in truss_solver.py.

Run with:  python truss_gui.py

Tools (keys in brackets):  Select [V]   Add node [N]   Add rod [R]   Delete [X]
Also:  Delete removes the selection, Esc cancels, Ctrl+Z / Ctrl+Y undo and redo,
       Ctrl+S / Ctrl+O save and open a truss file.
"""
import sys
import tkinter as tk
import tkinter.font as tkfont
from tkinter import filedialog, messagebox, ttk

import numpy as np
from matplotlib.backends.backend_tkagg import FigureCanvasTkAgg
from matplotlib.figure import Figure
from matplotlib.lines import Line2D
from matplotlib.transforms import offset_copy

from truss_solver import PRESETS, SUPPORTS, Truss, forces_against_load_angle, handout_truss, solve_truss

HANDOUT = "Three-rod truss (handout)"


def solve(L, theta, E, S, P, alpha):
    """The handout truss in SI units and radians, as in the report: runs Steps 1-8."""
    truss = handout_truss(L, np.degrees(theta), E / 1e9, S * 1e4, P / 1e3, np.degrees(alpha))
    solution = solve_truss(truss)
    return dict(coordinates=solution.coordinates, lengths=solution.lengths, angles=solution.angles,
                K=solution.K, q=solution.q, R=solution.R, forces=solution.forces)


# ---------------------------------------------------------------- look

# Same palette as the report, so the app and the report read as one piece of work
PALETTE = dict(ground="#f7f8fb", panel="#ffffff", ink="#2b3040", soft="#5c6579",
               edge="#525b71", line="#d4d9e4", fill="#b7bfd0",
               accent="#3f7ee8", hot="#c2548a", result="#2f9466", tint="#e6eefc")

# Colour always means the same thing: blue is tension, pink is compression, grey carries nothing
TENSION, COMPRESSION, ZERO = PALETTE["accent"], PALETTE["hot"], PALETTE["fill"]

SIDEBAR_WIDTH = 340          # px
WIDE_LAYOUT_RATIO = 1.25     # plot area wider than this (width / height): plots side by side
NODE_REACH, ROD_REACH = 13, 7    # px: how close a click must be to pick a node or a rod
GRID_STEPS = [0.001, 0.002, 0.005, 0.01, 0.02, 0.05, 0.1, 0.2, 0.5, 1.0, 2.0, 5.0]

TOOLS = [    # key, button text, shortcut, hint
    ("select", "Select",   "v", "Click a node or a rod to edit it. Drag a node to move it."),
    ("node",   "Add node", "n", "Click anywhere to add a node."),
    ("rod",    "Add rod",  "r", "Click a ringed node, then a second one or an empty spot, to join them."),
    ("delete", "Delete",   "x", "Click a node or a rod to remove it."),
]
SUPPORT_LABELS = [("free", "Free"), ("pinned", "Pinned"), ("slide_y", "Roller ↔"), ("slide_x", "Roller ↕")]


def state_of(force, largest):
    """'tension', 'compression' or 'zero', treating rounding error as zero."""
    if abs(force) <= 1e-9 * max(largest, 1e-30):
        return "zero"
    return "tension" if force > 0 else "compression"


STATE_COLOURS = dict(tension=TENSION, compression=COMPRESSION, zero=ZERO)


def apply_style(root):
    """Light theme for the ttk widgets, built on 'clam' so it looks the same on every platform."""
    p = PALETTE
    # The first installed family of each list is used; all of them have θ, α, σ and the arrows
    base = tkfont.nametofont("TkDefaultFont")
    installed = set(tkfont.families(root))
    family = next((name for name in ("Segoe UI", "Helvetica Neue", "Inter", "Noto Sans", "Cantarell", "DejaVu Sans",
                                     "Liberation Sans") if name in installed), base.actual("family"))
    mono = next((name for name in ("Cascadia Mono", "Consolas", "Menlo", "JetBrains Mono", "DejaVu Sans Mono",
                                   "Noto Sans Mono", "Liberation Mono") if name in installed), "Courier")
    size = max(abs(base.actual("size")), 10)
    for name in ("TkDefaultFont", "TkTextFont", "TkMenuFont", "TkHeadingFont"):
        tkfont.nametofont(name).configure(family=family, size=size)
    fonts = dict(normal=(family, size), small=(family, size - 1), bold=(family, size, "bold"),
                 title=(family, size + 4, "bold"), mono=(mono, size - 1))

    style = ttk.Style(root)
    style.theme_use("clam")
    root.configure(background=p["ground"])

    style.configure(".", background=p["ground"], foreground=p["ink"], font=fonts["normal"],
                    bordercolor=p["line"], lightcolor=p["line"], darkcolor=p["line"], focuscolor=p["accent"])
    style.configure("Card.TFrame", background=p["panel"], relief="solid", borderwidth=1)
    style.configure("Inner.TFrame", background=p["panel"])
    style.configure("CardTitle.TLabel", background=p["ground"], foreground=p["accent"], font=fonts["bold"])
    style.configure("Card.TLabel", background=p["panel"], foreground=p["ink"])
    style.configure("Head.TLabel", background=p["panel"], foreground=p["ink"], font=fonts["bold"])
    style.configure("Soft.TLabel", background=p["panel"], foreground=p["soft"], font=fonts["small"])
    style.configure("Title.TLabel", background=p["ground"], foreground=p["ink"], font=fonts["title"])
    style.configure("Hint.TLabel", background=p["ground"], foreground=p["soft"])
    style.configure("Good.TLabel", background=p["ground"], foreground=p["result"], font=fonts["bold"])
    style.configure("Bad.TLabel", background=p["ground"], foreground=p["hot"], font=fonts["bold"])
    style.configure("Value.TLabel", background=p["panel"], foreground=p["ink"], font=fonts["mono"])
    style.configure("TEntry", fieldbackground="white", foreground=p["ink"], padding=(4, 1))
    style.configure("TCombobox", fieldbackground="white", background=p["panel"], foreground=p["ink"],
                    arrowcolor=p["soft"], padding=(4, 2))
    style.map("TCombobox", fieldbackground=[("readonly", "white")], selectbackground=[("readonly", "white")],
              selectforeground=[("readonly", p["ink"])])
    style.configure("TButton", background=p["panel"], foreground=p["ink"], padding=(10, 4))
    style.map("TButton", background=[("active", p["line"])], foreground=[("disabled", p["fill"])])
    # Tool and support choices: flat buttons, the chosen one filled with the accent colour
    style.configure("Toolbutton", background=p["panel"], foreground=p["ink"], padding=(12, 5),
                    relief="solid", borderwidth=1, anchor="center")
    style.map("Toolbutton", background=[("selected", p["accent"]), ("active", p["line"])],
              foreground=[("selected", "white")])
    style.configure("Card.TCheckbutton", background=p["panel"], foreground=p["ink"],
                    indicatorbackground="white", indicatorforeground=p["accent"])
    style.map("Card.TCheckbutton", background=[("active", p["panel"])])
    style.configure("Treeview", background=p["panel"], fieldbackground=p["panel"], foreground=p["ink"],
                    font=fonts["mono"], rowheight=int(size * 1.9), borderwidth=0)
    style.configure("Treeview.Heading", background=p["ground"], foreground=p["soft"],
                    font=fonts["small"], relief="flat", borderwidth=0)
    style.map("Treeview", background=[("selected", p["panel"])], foreground=[("selected", p["ink"])])
    style.map("Treeview.Heading", background=[("active", p["ground"])])
    style.configure("Vertical.TScrollbar", background=p["line"], troughcolor=p["ground"], arrowsize=0)
    root.option_add("*TCombobox*Listbox.background", "white")
    root.option_add("*TCombobox*Listbox.selectBackground", p["accent"])
    return fonts


# ---------------------------------------------------------------- small widgets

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


class Track(tk.Canvas):
    """The sliding part of a slider: a thin line, filled up to a round knob."""

    HEIGHT, PAD, KNOB = 22, 9, 7

    def __init__(self, parent, low, high, variable, on_move, on_press):
        super().__init__(parent, height=self.HEIGHT, highlightthickness=0, background=PALETTE["panel"],
                         cursor="hand2", takefocus=1)
        self.low, self.high, self.variable, self.on_move, self.on_press = low, high, variable, on_move, on_press
        self.bind("<Configure>", self.redraw)
        self.bind("<ButtonPress-1>", self._pressed)
        self.bind("<B1-Motion>", self._dragged)
        self.bind("<Left>", lambda _e: self._nudge(-1))
        self.bind("<Right>", lambda _e: self._nudge(+1))
        variable.trace_add("write", self.redraw)

    def redraw(self, *_):
        self.delete("all")
        width, y = self.winfo_width(), self.HEIGHT // 2
        share = min(max((self.variable.get() - self.low) / (self.high - self.low), 0.0), 1.0)
        x = self.PAD + share * (width - 2 * self.PAD)
        self.create_line(self.PAD, y, width - self.PAD, y, fill=PALETTE["line"], width=4, capstyle="round")
        self.create_line(self.PAD, y, x, y, fill=PALETTE["accent"], width=4, capstyle="round")
        self.create_oval(x - self.KNOB, y - self.KNOB, x + self.KNOB, y + self.KNOB,
                         fill="white", outline=PALETTE["accent"], width=2)

    def _pressed(self, event):
        self.focus_set()
        self.on_press()
        self._dragged(event)

    def _dragged(self, event):
        share = (event.x - self.PAD) / max(self.winfo_width() - 2 * self.PAD, 1)
        self.variable.set(self.low + min(max(share, 0.0), 1.0) * (self.high - self.low))
        self.on_move()

    def _nudge(self, direction):
        self.on_press()
        value = self.variable.get() + direction * (self.high - self.low) / 100
        self.variable.set(min(max(value, self.low), self.high))
        self.on_move()


class Slider:
    """A labelled slider with a box to type the value in. Takes two grid rows of its card."""

    def __init__(self, card, row, label, unit, low, high, start, decimals, on_change, before_change):
        self.low, self.high, self.decimals, self.on_change = low, high, decimals, on_change
        self.variable = tk.DoubleVar(value=start)
        self.text = tk.StringVar(value=f"{start:.{decimals}f}")

        ttk.Label(card, text=label, style="Card.TLabel").grid(row=row, column=0, sticky="w", pady=(6, 0))
        entry = ttk.Entry(card, textvariable=self.text, width=7, justify="right")
        entry.grid(row=row, column=1, sticky="e", pady=(6, 0))
        ttk.Label(card, text=unit, style="Soft.TLabel", width=4).grid(row=row, column=2, sticky="w", padx=(4, 0), pady=(6, 0))
        track = Track(card, low, high, self.variable, self._moved, before_change)    # one undo step per drag
        track.grid(row=row + 1, column=0, columnspan=3, sticky="ew", pady=(1, 0))

        entry.bind("<Return>", self._typed)
        entry.bind("<FocusOut>", self._typed)
        self.before_change = before_change

    def get(self):
        return self.variable.get()

    def set(self, value):
        """Show a value without reporting a change."""
        self.variable.set(value)
        self.text.set(f"{value:.{self.decimals}f}")

    def _moved(self):
        self.text.set(f"{self.variable.get():.{self.decimals}f}")
        self.on_change(self.variable.get())

    def _typed(self, _event=None):
        # Typed value: clamp it to the slider range; anything unreadable goes back to the slider value
        try:
            value = min(max(float(self.text.get().replace(",", ".")), self.low), self.high)
        except ValueError:
            value = self.variable.get()
        changed = abs(value - self.variable.get()) > 1e-12
        if changed:
            self.before_change()
        self.set(value)
        if changed:
            self.on_change(value)


# ---------------------------------------------------------------- the app

class TrussApp:
    def __init__(self, root):
        self.root = root
        root.title("Truss editor: stiffness method")
        self.fonts = apply_style(root)

        self.truss = handout_truss()
        self.solution = solve_truss(self.truss)
        self.handout_sliders_live = True    # L and θ reshape the truss until its geometry is edited by hand
        self.selection = ("node", 0)        # ("node", index), ("rod", index) or None
        self.tool = "select"
        self.rod_start = None               # first node picked with the rod tool
        self.hover = None                   # node under the mouse while the rod tool is active
        self.cursor = None                  # mouse position in model coordinates (X, Y)
        self.drag = None
        self.frozen_view = None             # the view is held still while a node is dragged
        self.grid_step = 0.05
        self.undo_stack, self.redo_stack = [], []
        self.current_file = None
        self.preset_name = HANDOUT

        # Open at a size that suits the screen, and allow shrinking down to a small window
        width = min(1440, int(root.winfo_screenwidth() * 0.92))
        height = min(900, int(root.winfo_screenheight() * 0.85))
        root.geometry(f"{width}x{height}")
        root.minsize(820, 540)
        root.columnconfigure(1, weight=1)
        root.rowconfigure(0, weight=1)

        sidebar = ScrollableFrame(root, SIDEBAR_WIDTH)
        sidebar.grid(row=0, column=0, sticky="ns")
        self.build_sidebar(sidebar.content)

        main = ttk.Frame(root, padding=(4, 10, 10, 8))
        main.grid(row=0, column=1, sticky="nsew")
        main.columnconfigure(0, weight=1)
        main.rowconfigure(1, weight=1)
        self.build_toolbar(main)

        plot_area = ttk.Frame(main)
        plot_area.grid(row=1, column=0, sticky="nsew", pady=(8, 4))
        # Let the window decide the plot size; otherwise the canvas keeps asking for its old size
        plot_area.pack_propagate(False)
        self.figure = Figure(facecolor=PALETTE["ground"], layout="constrained")
        self.canvas = FigureCanvasTkAgg(self.figure, master=plot_area)
        widget = self.canvas.get_tk_widget()
        widget.configure(background=PALETTE["ground"], highlightthickness=0)
        widget.pack(fill=tk.BOTH, expand=True)
        widget.bind("<Configure>", self.on_resize, add="+")
        self.canvas.mpl_connect("button_press_event", self.on_press)
        self.canvas.mpl_connect("motion_notify_event", self.on_motion)
        self.canvas.mpl_connect("button_release_event", self.on_release)

        status = ttk.Frame(main)
        status.grid(row=2, column=0, sticky="ew")
        status.columnconfigure(0, weight=1)
        self.status_label = ttk.Label(status, style="Good.TLabel")
        self.status_label.grid(row=0, column=0, sticky="w")
        self.count_label = ttk.Label(status, style="Hint.TLabel")
        self.count_label.grid(row=0, column=1, sticky="e")

        root.bind("<Key>", self.on_key)
        for keys, action in [("<Control-z>", self.undo), ("<Control-y>", self.redo), ("<Control-Z>", self.redo),
                             ("<Control-s>", self.save_file), ("<Control-o>", self.open_file)]:
            root.bind(keys, lambda _e, action=action: action())

        self.layout = None
        self.font_size = 10
        self.pending_update = None
        self.set_layout("wide")
        self.update()

    # ------------------------------------------------------------ building the window

    def build_toolbar(self, parent):
        bar = ttk.Frame(parent)
        bar.grid(row=0, column=0, sticky="ew")
        bar.columnconfigure(len(TOOLS) + 2, weight=1)

        self.tool_variable = tk.StringVar(value=self.tool)
        for column, (key, text, shortcut, _hint) in enumerate(TOOLS):
            ttk.Radiobutton(bar, text=f"{text}  {shortcut.upper()}", value=key, variable=self.tool_variable,
                            style="Toolbutton", command=lambda key=key: self.set_tool(key)).grid(
                row=0, column=column, padx=(0, 4))
        self.undo_button = ttk.Button(bar, text="Undo", command=self.undo, width=6)
        self.undo_button.grid(row=0, column=len(TOOLS), padx=(12, 4))
        self.redo_button = ttk.Button(bar, text="Redo", command=self.redo, width=6)
        self.redo_button.grid(row=0, column=len(TOOLS) + 1)
        self.hint_label = ttk.Label(bar, style="Hint.TLabel", anchor="e")
        self.hint_label.grid(row=0, column=len(TOOLS) + 2, sticky="e", padx=(12, 2))

    def build_sidebar(self, parent):
        parent.columnconfigure(0, weight=1)
        ttk.Label(parent, text="Truss editor", style="Title.TLabel").grid(row=0, column=0, sticky="w", padx=12, pady=(12, 2))

        # ---- Truss: where to start from, and files
        card = self.make_card(parent, 1, "Truss")
        self.preset_variable = tk.StringVar(value=HANDOUT)
        presets = ttk.Combobox(card, textvariable=self.preset_variable, values=list(PRESETS), state="readonly")
        presets.grid(row=0, column=0, columnspan=3, sticky="ew", pady=(6, 0))
        presets.bind("<<ComboboxSelected>>", lambda _e: self.load_preset(self.preset_variable.get()))
        files = ttk.Frame(card, style="Inner.TFrame")
        files.grid(row=1, column=0, columnspan=3, sticky="ew", pady=(6, 0))
        for column, (text, command) in enumerate([("Open…", self.open_file), ("Save…", self.save_file), ("Clear", self.clear)]):
            files.columnconfigure(column, weight=1, uniform="files")
            ttk.Button(files, text=text, command=command).grid(row=0, column=column, sticky="ew", padx=(0 if column == 0 else 4, 0))
        # The handout's own two shape controls, shown while the truss still has the handout's shape
        self.handout_frame = ttk.Frame(card, style="Inner.TFrame")
        self.handout_frame.grid(row=2, column=0, columnspan=3, sticky="ew")
        self.handout_frame.columnconfigure(0, weight=1)
        self.L_slider = Slider(self.handout_frame, 0, "L   height of A below ceiling", "m", 0.2, 3.0, 1.0, 2,
                               self.handout_shape_changed, self.checkpoint)
        self.theta_slider = Slider(self.handout_frame, 2, "θ   rods 1, 3 from vertical", "deg", 5.0, 80.0, 45.0, 1,
                                   self.handout_shape_changed, self.checkpoint)

        # ---- Selection: the node or rod that was clicked
        self.selection_card = self.make_card(parent, 2, "Selection")
        self.build_inspector(self.selection_card)

        # ---- Material
        card = self.make_card(parent, 3, "Material (all rods)")
        self.E_slider = Slider(card, 0, "E   Young's modulus", "GPa", 10, 400, self.truss.E, 0,
                               lambda value: self.change(lambda: setattr(self.truss, "E", value)), self.checkpoint)
        self.S_slider = Slider(card, 2, "S   cross-section", "cm²", 0.1, 10.0, self.truss.S, 2,
                               lambda value: self.change(lambda: setattr(self.truss, "S", value)), self.checkpoint)

        # ---- View
        card = self.make_card(parent, 4, "View")
        self.scale_slider = Slider(card, 0, "Deformation scale", "×", 1, 2000, 300, 0,
                                   lambda _value: self.schedule_update(), lambda: None)
        self.show_labels = tk.BooleanVar(value=True)
        self.show_sweep = tk.BooleanVar(value=True)
        self.snap = tk.BooleanVar(value=True)
        for row, (text, variable) in enumerate([("Rod force labels", self.show_labels),
                                                ("Load direction plot", self.show_sweep),
                                                ("Snap to grid", self.snap)], start=2):
            ttk.Checkbutton(card, text=text, variable=variable, style="Card.TCheckbutton",
                            command=self.view_changed).grid(row=row, column=0, columnspan=3, sticky="w", pady=(6 if row == 2 else 2, 0))

        # ---- Results
        results = self.make_card(parent, 5, "Results")
        self.summary_label = ttk.Label(results, style="Value.TLabel", justify="left")
        self.summary_label.grid(row=0, column=0, sticky="w", pady=(4, 6))
        self.rod_table = self.make_table(results, 1, [("rod", "Rod", 62), ("N", "N (kN)", 78),
                                                      ("sigma", "σ (MPa)", 78), ("state", "State", 86)])
        for state, colour in STATE_COLOURS.items():
            self.rod_table.tag_configure(state, foreground=PALETTE["soft"] if state == "zero" else colour)
        self.rod_table.tag_configure("picked", background=PALETTE["tint"])
        self.rod_table.bind("<ButtonRelease-1>", self.on_table_click)
        self.support_table = self.make_table(results, 2, [("node", "Support", 80), ("Rx", "R_x (kN)", 100),
                                                          ("Ry", "R_y (kN)", 100)])
        ttk.Label(results, style="Soft.TLabel", wraplength=SIDEBAR_WIDTH - 50, justify="left",
                  text="Positive N is tension. X points down and Y points right, as in the handout.").grid(
            row=3, column=0, sticky="w", pady=(6, 0))

    def build_inspector(self, card):
        wrap = SIDEBAR_WIDTH - 50
        self.empty_panel = ttk.Label(card, style="Soft.TLabel", wraplength=wrap, justify="left",
                                     text="Nothing selected. Click a node to set its position, support and load, "
                                          "or a rod to see its force.")

        # ---- a node
        self.node_panel = panel = ttk.Frame(card, style="Inner.TFrame")
        panel.columnconfigure(0, weight=1)
        self.node_title = ttk.Label(panel, style="Head.TLabel")
        self.node_title.grid(row=0, column=0, columnspan=3, sticky="w", pady=(4, 0))

        position = ttk.Frame(panel, style="Inner.TFrame")
        position.grid(row=1, column=0, columnspan=3, sticky="ew", pady=(6, 0))
        self.position_texts = {}
        for column, axis in enumerate(("X", "Y")):
            ttk.Label(position, text=f"{axis} (m)", style="Card.TLabel").grid(row=0, column=2 * column, padx=(0 if column == 0 else 14, 6))
            text = tk.StringVar()
            entry = ttk.Entry(position, textvariable=text, width=8, justify="right")
            entry.grid(row=0, column=2 * column + 1)
            entry.bind("<Return>", self.position_typed)
            entry.bind("<FocusOut>", self.position_typed)
            self.position_texts[axis] = (text, entry)

        ttk.Label(panel, text="Support", style="Soft.TLabel").grid(row=2, column=0, columnspan=3, sticky="w", pady=(8, 2))
        supports = ttk.Frame(panel, style="Inner.TFrame")
        supports.grid(row=3, column=0, columnspan=3, sticky="ew")
        self.support_variable = tk.StringVar()
        for column, (key, text) in enumerate(SUPPORT_LABELS):
            supports.columnconfigure(column, weight=1, uniform="supports")
            ttk.Radiobutton(supports, text=text, value=key, variable=self.support_variable, style="Toolbutton",
                            command=self.support_chosen).grid(row=0, column=column, sticky="ew", padx=(0 if column == 0 else 2, 0))

        self.P_slider = Slider(panel, 4, "P   load size", "kN", 0.0, 50.0, 0.0, 1,
                               lambda value: self.change_node(load=value), self.checkpoint)
        self.alpha_slider = Slider(panel, 6, "α   load direction", "deg", 0.0, 360.0, 0.0, 1,
                                   lambda value: self.change_node(load_angle=value), self.checkpoint)
        self.node_result = ttk.Label(panel, style="Value.TLabel", justify="left")
        self.node_result.grid(row=8, column=0, columnspan=3, sticky="w", pady=(8, 0))
        ttk.Button(panel, text="Delete node", command=self.delete_selection).grid(row=9, column=0, columnspan=3, sticky="ew", pady=(8, 0))

        # ---- a rod
        self.rod_panel = panel = ttk.Frame(card, style="Inner.TFrame")
        panel.columnconfigure(0, weight=1)
        self.rod_title = ttk.Label(panel, style="Head.TLabel")
        self.rod_title.grid(row=0, column=0, sticky="w", pady=(4, 0))
        self.rod_result = ttk.Label(panel, style="Value.TLabel", justify="left")
        self.rod_result.grid(row=1, column=0, sticky="w", pady=(6, 0))
        ttk.Button(panel, text="Delete rod", command=self.delete_selection).grid(row=2, column=0, sticky="ew", pady=(8, 0))

        self.shown_panel = None
        self.inspected_node = None

    def make_card(self, parent, row, title):
        """A titled white panel; returns the frame to put widgets in."""
        holder = ttk.Frame(parent)
        holder.grid(row=row, column=0, sticky="ew", padx=10, pady=(6, 4))
        holder.columnconfigure(0, weight=1)
        ttk.Label(holder, text=title, style="CardTitle.TLabel").grid(row=0, column=0, sticky="w", pady=(0, 3))
        card = ttk.Frame(holder, style="Card.TFrame", padding=(10, 4, 10, 10))
        card.grid(row=1, column=0, sticky="ew")
        card.columnconfigure(0, weight=1)
        return card

    def make_table(self, parent, row, columns):
        table = ttk.Treeview(parent, columns=[key for key, _title, _width in columns], show="headings",
                             height=1, selectmode="none")
        for key, title, width in columns:
            table.heading(key, text=title, anchor="e" if key not in ("rod", "node", "state") else "w")
            table.column(key, width=width, minwidth=width, stretch=False,
                         anchor="e" if key not in ("rod", "node", "state") else "w")
        table.grid(row=row, column=0, sticky="w", pady=(4, 2))
        return table

    # ------------------------------------------------------------ undo, files and presets

    def snapshot(self):
        return dict(truss=self.truss.to_dict(), live=self.handout_sliders_live, L=self.L_slider.get(),
                    theta=self.theta_slider.get(), preset=self.preset_name)

    def restore(self, state):
        self.truss = Truss.from_dict(state["truss"])
        self.L_slider.set(state["L"])
        self.theta_slider.set(state["theta"])
        self.show_preset(state["preset"])
        self.handout_sliders_live = state["live"]
        self.selection = self.rod_start = None
        self.schedule_update()

    def show_preset(self, name):
        self.preset_name = name
        self.preset_variable.set(name)

    def checkpoint(self):
        """Remember the truss as it is now, so the next change can be undone."""
        state = self.snapshot()
        if not self.undo_stack or self.undo_stack[-1] != state:
            self.undo_stack.append(state)
            del self.undo_stack[:-200]
        self.redo_stack.clear()

    def undo(self):
        current = self.snapshot()
        while self.undo_stack:
            state = self.undo_stack.pop()
            if state != current:    # skip steps that changed nothing
                self.redo_stack.append(current)
                self.restore(state)
                return

    def redo(self):
        if self.redo_stack:
            self.undo_stack.append(self.snapshot())
            self.restore(self.redo_stack.pop())

    def load_preset(self, name):
        self.checkpoint()
        self.show_preset(name)
        self.truss = PRESETS[name]()
        self.handout_sliders_live = name == HANDOUT
        if self.handout_sliders_live:
            self.L_slider.set(1.0)
            self.theta_slider.set(45.0)
        self.selection = ("node", 0) if self.handout_sliders_live else None
        self.rod_start = None
        self.current_file = None
        self.fit_deformation_scale()
        self.schedule_update()

    def fit_deformation_scale(self):
        """Pick a scale that makes the largest movement easy to see: about a twelfth of the truss size."""
        if self.handout_sliders_live:
            self.scale_slider.set(300)    # the value used in the report
            return
        solution = solve_truss(self.truss)
        movement = np.abs(solution.q).max() if solution.ok else 0.0
        if movement > 0:
            size = np.ptp(solution.coordinates, axis=0).max()
            wanted = size / 12 / movement
            nice = [1, 2, 5, 10, 20, 50, 100, 200, 300, 500, 1000, 2000]
            self.scale_slider.set(max([value for value in nice if value <= wanted], default=1))

    def clear(self):
        self.checkpoint()
        self.truss = Truss(E=self.truss.E, S=self.truss.S)
        self.selection = self.rod_start = None
        self.geometry_edited()
        self.set_tool("rod")
        self.schedule_update()

    def open_file(self):
        path = filedialog.askopenfilename(title="Open a truss", filetypes=[("Truss file", "*.json"), ("All files", "*")])
        if not path:
            return
        try:
            truss = Truss.load(path)
        except (OSError, ValueError, KeyError, TypeError) as error:
            messagebox.showerror("Could not open the truss", f"{path}\n\n{error}")
            return
        self.checkpoint()
        self.truss = truss
        self.selection = self.rod_start = None
        self.current_file = path
        self.geometry_edited()
        self.fit_deformation_scale()
        self.schedule_update()

    def save_file(self):
        path = filedialog.asksaveasfilename(title="Save the truss", defaultextension=".json",
                                            initialfile=self.current_file or "truss.json",
                                            filetypes=[("Truss file", "*.json")])
        if not path:
            return
        try:
            self.truss.save(path)
            self.current_file = path
        except OSError as error:
            messagebox.showerror("Could not save the truss", f"{path}\n\n{error}")

    # ------------------------------------------------------------ changing the truss

    def change(self, action):
        action()
        self.schedule_update()

    def geometry_edited(self):
        """The shape no longer follows L and θ, so their sliders are put away."""
        self.handout_sliders_live = False
        self.show_preset("Custom truss")

    def handout_shape_changed(self, _value=None):
        L, half_width = self.L_slider.get(), self.L_slider.get() * np.tan(np.radians(self.theta_slider.get()))
        for node, (X, Y) in zip(self.truss.nodes, [(L, 0.0), (0.0, -half_width), (0.0, 0.0), (0.0, half_width)]):
            node.X, node.Y = X, Y
        self.schedule_update()

    def selected_node(self):
        if self.selection and self.selection[0] == "node":
            return self.truss.nodes[self.selection[1]]
        return None

    def inspected(self):
        """The node the Selection card is showing. A value typed there belongs to this node,
        even if another node was clicked before the value was confirmed."""
        node = self.inspected_node
        return node if any(node is other for other in self.truss.nodes) else None

    def change_node(self, **properties):
        node = self.inspected()
        if node is not None:
            for name, value in properties.items():
                setattr(node, name, value)
            self.schedule_update()

    def support_chosen(self):
        self.checkpoint()
        self.change_node(support=self.support_variable.get())

    def position_typed(self, _event=None):
        node = self.inspected()
        if node is None:
            return
        try:
            X, Y = (float(self.position_texts[axis][0].get().replace(",", ".")) for axis in ("X", "Y"))
        except ValueError:
            X, Y = node.X, node.Y
        if (X, Y) != (node.X, node.Y) and self.truss.node_at(X, Y) is None:    # two nodes may not share a point
            self.checkpoint()
            node.X, node.Y = X, Y
            self.geometry_edited()
        for axis, value in (("X", node.X), ("Y", node.Y)):
            self.position_texts[axis][0].set(f"{value:.4g}")
        self.schedule_update()

    def delete_selection(self):
        if not self.selection:
            return
        self.checkpoint()
        kind, index = self.selection
        if kind == "node":
            self.truss.remove_node(index)
        else:
            self.truss.remove_rod(index)
        self.selection = self.rod_start = None
        self.geometry_edited()
        self.schedule_update()

    # ------------------------------------------------------------ mouse and keyboard

    def set_tool(self, tool):
        self.tool = tool
        self.tool_variable.set(tool)
        self.rod_start = None
        self.hover = None
        self.schedule_update()

    def on_key(self, event):
        widget_class = event.widget.winfo_class() if hasattr(event.widget, "winfo_class") else ""
        if widget_class in ("TEntry", "TCombobox") or event.state & 0x4:    # typing, or a Ctrl shortcut
            return
        if event.keysym in ("Delete", "BackSpace"):
            self.delete_selection()
        elif event.keysym == "Escape":
            if self.rod_start is None and self.tool == "select":
                self.selection = None
            self.set_tool("select")
        else:
            for key, _text, shortcut, _hint in TOOLS:
                if event.keysym.lower() == shortcut:
                    self.set_tool(key)

    def snapped(self, X, Y):
        if not self.snap.get():
            return float(X), float(Y)
        step = self.grid_step
        return round(round(X / step) * step, 9), round(round(Y / step) * step, 9)

    def pick(self, event):
        """The node or rod under the mouse: ("node", i), ("rod", i) or None. Nodes win over rods."""
        if not self.truss.nodes:
            return None
        mouse = np.array([event.x, event.y])
        to_pixels = self.truss_axes.transData.transform
        best = None
        # Both the drawn (deformed) shape and the true shape can be clicked
        for points in (self.deformed, self.solution.coordinates):
            pixels = to_pixels(points[:, ::-1])    # the plot has Y across and X down
            distances = np.hypot(*(pixels - mouse).T)
            nearest = int(np.argmin(distances))
            if distances[nearest] <= NODE_REACH and (best is None or distances[nearest] < best[0]):
                best = (distances[nearest], ("node", nearest))
        if best:
            return best[1]
        for points in (self.deformed, self.solution.coordinates):
            pixels = to_pixels(points[:, ::-1])
            for rod, (a, b) in enumerate(self.truss.rods):
                start, along = pixels[a], pixels[b] - pixels[a]
                t = np.clip(np.dot(mouse - start, along) / max(np.dot(along, along), 1e-12), 0, 1)
                distance = np.hypot(*(mouse - start - t * along))
                if distance <= ROD_REACH and (best is None or distance < best[0]):
                    best = (distance, ("rod", rod))
        return best[1] if best else None

    def on_press(self, event):
        self.canvas.get_tk_widget().focus_set()    # finishes any value being typed in the sidebar
        if event.inaxes is not self.truss_axes:
            return
        if event.button != 1:                      # right click cancels
            self.rod_start = None
            self.schedule_update()
            return
        hit = self.pick(event)
        X, Y = self.snapped(event.ydata, event.xdata)

        if self.tool == "select":
            self.selection = hit
            if hit and hit[0] == "node":
                node = self.truss.nodes[hit[1]]
                self.drag = dict(node=hit[1], start=(node.X, node.Y), press=(event.ydata, event.xdata),
                                 pixel=(event.x, event.y), moved=False)

        elif self.tool == "node":
            if hit and hit[0] == "node":
                self.selection = hit
            elif self.truss.node_at(X, Y) is None:
                self.checkpoint()
                self.selection = ("node", self.truss.add_node(X, Y))
                self.geometry_edited()

        elif self.tool == "rod":
            if hit and hit[0] == "node":
                node = hit[1]
            else:                                  # an empty spot: put a node there
                node = self.truss.node_at(X, Y)
                if node is None:
                    self.checkpoint()
                    node = self.truss.add_node(X, Y)
                    self.geometry_edited()
            if self.rod_start is None or self.rod_start == node:
                self.rod_start = node
                self.selection = ("node", node)
            else:
                self.checkpoint()
                rod = self.truss.add_rod(self.rod_start, node)
                if rod is not None:
                    self.geometry_edited()
                self.selection = ("rod", rod) if rod is not None else ("node", node)
                self.rod_start = None

        elif self.tool == "delete" and hit:
            self.selection = hit
            self.delete_selection()
        self.schedule_update()

    def on_motion(self, event):
        if event.inaxes is not self.truss_axes:
            return
        self.cursor = self.snapped(event.ydata, event.xdata)
        if self.drag:
            drag = self.drag
            if not drag["moved"]:
                if np.hypot(event.x - drag["pixel"][0], event.y - drag["pixel"][1]) < 4:
                    return                         # a click, not a drag
                drag["moved"] = True
                self.checkpoint()
                self.geometry_edited()
                self.frozen_view = (self.truss_axes.get_xlim(), self.truss_axes.get_ylim())
            X, Y = self.snapped(drag["start"][0] + event.ydata - drag["press"][0],
                                drag["start"][1] + event.xdata - drag["press"][1])
            if self.truss.node_at(X, Y) is None:   # two nodes may not share a point
                node = self.truss.nodes[drag["node"]]
                node.X, node.Y = X, Y
                self.schedule_update()
        elif self.tool == "rod":
            hit = self.pick(event)
            hover = hit[1] if hit and hit[0] == "node" else None
            if hover != self.hover or self.rod_start is not None:
                self.hover = hover
                self.schedule_update()             # the rubber-band line and the hover ring follow the mouse

    def rod_targets(self):
        """The nodes a click with the rod tool can use: any node to start from, then every node
        that is not already joined to the starting node."""
        if self.tool != "rod":
            return set()
        nodes = set(range(len(self.truss.nodes)))
        if self.rod_start is None:
            return nodes
        joined = {a if b == self.rod_start else b for a, b in self.truss.rods if self.rod_start in (a, b)}
        return nodes - joined - {self.rod_start}

    def on_release(self, _event):
        if self.drag:
            self.drag = None
            self.frozen_view = None
            self.schedule_update()

    def on_table_click(self, event):
        row = self.rod_table.identify_row(event.y)
        if row:
            self.selection = ("rod", self.rod_table.index(row))
            self.schedule_update()

    # ------------------------------------------------------------ layout

    def view_changed(self):
        self.set_layout(self.layout_shape)
        self.schedule_update()

    def on_resize(self, event):
        # Pick the plot arrangement from the shape of the plot area, and the font size from its size
        self.font_size = 9 if min(event.width, event.height) < 520 else 10
        self.set_layout("wide" if event.width >= WIDE_LAYOUT_RATIO * event.height else "tall")
        self.schedule_update()

    def set_layout(self, shape):
        self.layout_shape = shape
        layout = (shape, self.show_sweep.get())
        if layout == self.layout:
            return
        self.layout = layout
        self.figure.clear()
        self.sweep_axes = None
        if not self.show_sweep.get():
            self.truss_axes = self.figure.add_subplot()
        elif shape == "wide":    # side by side
            grid = self.figure.add_gridspec(1, 2, width_ratios=[1.45, 1])
            self.truss_axes = self.figure.add_subplot(grid[0, 0])
            self.sweep_axes = self.figure.add_subplot(grid[0, 1])
        else:                    # stacked
            grid = self.figure.add_gridspec(2, 1, height_ratios=[1.45, 1])
            self.truss_axes = self.figure.add_subplot(grid[0, 0])
            self.sweep_axes = self.figure.add_subplot(grid[1, 0])

    # ------------------------------------------------------------ updating

    def schedule_update(self):
        # Slider drags, mouse moves and window resizes fire many events: redraw once they pause for a moment
        if self.pending_update is None:
            self.pending_update = self.root.after(15, self.update)

    def update(self):
        self.pending_update = None
        # A selection can outlive what it pointed at (undo, delete): drop it if so
        if self.selection:
            kind, index = self.selection
            if index >= len(self.truss.nodes if kind == "node" else self.truss.rods):
                self.selection = None
        self.solution = solve_truss(self.truss)
        displacements = self.solution.q.reshape(-1, 2) if self.solution.ok else 0.0
        self.deformed = self.solution.coordinates + self.scale_slider.get() * displacements

        self.show_inspector()
        self.show_results()
        self.show_status()
        self.draw_truss()
        if self.sweep_axes is not None:
            self.draw_sweep()
        self.canvas.draw_idle()

    def show_status(self):
        solution = self.solution
        if solution.ok:
            self.status_label.config(text="●  Stable  " + "  ".join(solution.notes), style="Good.TLabel")
        else:
            self.status_label.config(text="●  " + solution.message, style="Bad.TLabel")
        snap = f"   ·   grid {self.grid_step:g} m" if self.snap.get() else ""
        self.count_label.config(text=f"{len(self.truss.nodes)} nodes   ·   {len(self.truss.rods)} rods{snap}")

        self.hint_label.config(text=next(hint for key, _t, _s, hint in TOOLS if key == self.tool))
        self.undo_button.state(["!disabled"] if self.undo_stack else ["disabled"])
        self.redo_button.state(["!disabled"] if self.redo_stack else ["disabled"])
        self.E_slider.set(self.truss.E)
        self.S_slider.set(self.truss.S)
        if self.handout_sliders_live:
            self.handout_frame.grid()
        else:
            self.handout_frame.grid_remove()

    def show_inspector(self):
        truss, solution = self.truss, self.solution
        kind, index = self.selection or (None, None)
        panel = dict(node=self.node_panel, rod=self.rod_panel).get(kind, self.empty_panel)
        if panel is not self.shown_panel:
            if self.shown_panel is not None:
                self.shown_panel.grid_forget()
            panel.grid(row=0, column=0, sticky="ew", pady=(4, 0) if panel is self.empty_panel else 0)
            self.shown_panel = panel

        self.inspected_node = truss.nodes[index] if kind == "node" else None
        if kind == "node":
            node = truss.nodes[index]
            self.node_title.config(text=f"Node {node.name}")
            for axis, value in (("X", node.X), ("Y", node.Y)):
                text, entry = self.position_texts[axis]
                if self.root.focus_get() is not entry:    # do not overwrite a value being typed
                    text.set(f"{value:.4g}")
            self.support_variable.set(node.support)
            self.P_slider.set(node.load)
            self.alpha_slider.set(node.load_angle)
            lines = []
            if solution.ok:
                u, v = solution.q[2 * index] * 1e3, solution.q[2 * index + 1] * 1e3
                lines += [f"u = {u:+.4f} mm  (along X)", f"v = {v:+.4f} mm  (along Y)"]
                if node.support != "free":
                    Rx, Ry = solution.R[2 * index] / 1e3, solution.R[2 * index + 1] / 1e3
                    lines.append(f"R = ({Rx:+.3f}, {Ry:+.3f}) kN")
            self.node_result.config(text="\n".join(lines))

        elif kind == "rod":
            a, b = truss.rods[index]
            self.rod_title.config(text=f"Rod {index + 1}   {truss.nodes[a].name}–{truss.nodes[b].name}")
            lines = [f"length = {solution.lengths[index]:.4f} m"]
            if solution.ok:
                N = solution.forces[index]
                state = state_of(N, np.abs(solution.forces).max())
                lines += [f"N      = {N / 1e3:+.3f} kN", f"σ      = {solution.stresses[index] / 1e6:+.2f} MPa",
                          "zero-force rod" if state == "zero" else f"in {state}"]
            self.rod_result.config(text="\n".join(lines))

    def show_results(self):
        truss, solution = self.truss, self.solution
        forces = solution.forces
        largest = np.abs(forces).max() if len(forces) else 0.0

        if solution.ok:
            movement = np.hypot(*solution.q.reshape(-1, 2).T)
            mover = int(np.argmax(movement))
            lines = []
            for title, rod in (("Most tension    ", int(np.argmax(forces))), ("Most compression", int(np.argmin(forces)))):
                wanted = "tension" if title.startswith("Most t") else "compression"
                if state_of(forces[rod], largest) == wanted:
                    lines.append(f"{title} {forces[rod] / 1e3:+8.3f} kN  rod {rod + 1}")
                else:
                    lines.append(f"{title}     none")
            lines.append(f"Largest movement {movement[mover] * 1e3:8.4f} mm  node {truss.nodes[mover].name}")
            self.summary_label.config(text="\n".join(lines))
        else:
            self.summary_label.config(text="No solution yet.")

        self.rod_table.delete(*self.rod_table.get_children())
        for rod, (a, b) in enumerate(truss.rods):
            name = f"{rod + 1} {truss.nodes[a].name}{truss.nodes[b].name}"
            if solution.ok:
                state = state_of(forces[rod], largest)
                values = (name, f"{forces[rod] / 1e3:+.3f}", f"{solution.stresses[rod] / 1e6:+.2f}",
                          "—" if state == "zero" else state)
            else:
                state, values = "zero", (name, "—", "—", "—")
            tags = (state, "picked") if self.selection == ("rod", rod) else (state,)
            self.rod_table.insert("", tk.END, tags=tags, values=values)
        self.rod_table.configure(height=min(max(len(truss.rods), 1), 30))

        self.support_table.delete(*self.support_table.get_children())
        supported = [index for index, node in enumerate(truss.nodes) if node.support != "free"]
        for index in supported:
            fixed = SUPPORTS[truss.nodes[index].support]
            cells = [f"{solution.R[2 * index + i] / 1e3:+.3f}" if fixed[i] and solution.ok else "—" for i in (0, 1)]
            self.support_table.insert("", tk.END, values=(truss.nodes[index].name, *cells))
        self.support_table.configure(height=min(max(len(supported), 1), 8))

    # ------------------------------------------------------------ drawing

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

    def draw_truss(self):
        p, size = PALETTE, self.font_size
        ax = self.truss_axes
        ax.clear()
        truss, solution = self.truss, self.solution
        true, deformed = solution.coordinates, self.deformed
        forces = solution.forces
        largest = np.abs(forces).max() if len(forces) else 0.0

        # View fitted to the truss, with room around it for the load arrows
        points = np.vstack([true, deformed]) if len(true) > 1 else np.vstack([true, [[0.0, 0.0], [1.0, 1.0]]])
        low, high = points.min(axis=0), points.max(axis=0)
        extent = max(*(high - low), 1e-6)
        margin = 0.32 * extent
        self.grid_step = max(step for step in GRID_STEPS if step <= max(extent / 30, GRID_STEPS[0]))
        reach = 0.2 * extent    # length of the longest load arrow

        # The plot has Y across and X down, so the picture matches the handout
        for rod, (a, b) in enumerate(truss.rods):
            picked = self.selection == ("rod", rod)
            if solution.ok:
                ax.plot(true[[a, b], 1], true[[a, b], 0], color=p["fill"], linestyle=":", linewidth=1.2, zorder=1)
                colour = STATE_COLOURS[state_of(forces[rod], largest)]
                width = 2.5 + 3.0 * abs(forces[rod]) / largest if largest > 0 else 2.5
            else:
                colour, width = p["soft"], 2.5
            if picked:    # a soft halo marks the selection
                ax.plot(deformed[[a, b], 1], deformed[[a, b], 0], color=p["accent"], alpha=0.22,
                        linewidth=width + 9, solid_capstyle="round", zorder=2)
            ax.plot(deformed[[a, b], 1], deformed[[a, b], 0], color=colour, linewidth=width,
                    solid_capstyle="round", zorder=3)
            if solution.ok and self.show_labels.get():
                middle = deformed[[a, b]].mean(axis=0)
                ax.annotate(f"{forces[rod] / 1e3:+.2f}", (middle[1], middle[0]), ha="center", va="center",
                            fontsize=size - 1, color=p["ink"] if colour == ZERO else colour, zorder=7,
                            fontweight="bold" if picked else "normal",
                            bbox=dict(boxstyle="round,pad=0.25", facecolor="white", edgecolor=p["line"], linewidth=0.8))

        # The rod being drawn follows the mouse
        if self.tool == "rod" and self.rod_start is not None and self.cursor and self.rod_start < len(true):
            start = true[self.rod_start]
            # The line jumps to a ringed node when the mouse is over it
            end = true[self.hover] if self.hover in self.rod_targets() else self.cursor
            ax.plot([start[1], end[1]], [start[0], end[0]], color=p["accent"],
                    linestyle=(0, (4, 3)), linewidth=1.8, zorder=4)

        # Supports: a triangle for a pin, a triangle on a line for a roller
        below = offset_copy(ax.transData, fig=self.figure, x=0, y=-11, units="points")
        beside = offset_copy(ax.transData, fig=self.figure, x=-11, y=0, units="points")
        rail_below = offset_copy(ax.transData, fig=self.figure, x=0, y=-19, units="points")
        rail_beside = offset_copy(ax.transData, fig=self.figure, x=-19, y=0, units="points")
        symbol = dict(markerfacecolor=p["line"], markeredgecolor=p["edge"], markeredgewidth=1.3, linestyle="none", zorder=4)
        for index, node in enumerate(truss.nodes):
            Y, X = deformed[index, 1], deformed[index, 0]
            if node.support in ("pinned", "slide_y"):
                ax.plot(Y, X, marker="^", markersize=13, transform=below, **symbol)
            if node.support == "slide_y":
                ax.plot(Y, X, marker="_", markersize=18, transform=rail_below, **symbol)
            if node.support == "slide_x":
                ax.plot(Y, X, marker=">", markersize=13, transform=beside, **symbol)
                ax.plot(Y, X, marker="|", markersize=18, transform=rail_beside, **symbol)

        # Nodes and their names. With the rod tool, every node that can be clicked gets a green ring,
        # and the one under the mouse is filled in.
        targets = self.rod_targets()
        for index, node in enumerate(truss.nodes):
            Y, X = deformed[index, 1], deformed[index, 0]
            picked = self.selection == ("node", index) or (self.tool == "rod" and self.rod_start == index)
            if picked:
                ax.plot(Y, X, "o", markersize=22, color=p["accent"], alpha=0.22, zorder=5)
            if index in targets:
                hovered = index == self.hover
                ax.plot(Y, X, "o", markersize=21, markerfacecolor=p["result"] if hovered else "none",
                        alpha=0.35 if hovered else 1.0, markeredgecolor=p["result"], markeredgewidth=1.6, zorder=5)
            ax.plot(Y, X, "o", markersize=9, markerfacecolor="white" if node.support != "free" else p["fill"],
                    markeredgecolor=p["accent"] if picked else p["edge"], markeredgewidth=1.8, zorder=6)
            ax.annotate(node.name, (Y, X), textcoords="offset points", xytext=(9, 9), fontsize=size,
                        color=p["ink"], fontweight="bold", zorder=8)

        # Load arrows: they grow with the load but the smallest stays visible
        heaviest = max((node.load for node in truss.nodes), default=0.0)
        for index, node in enumerate(truss.nodes):
            if node.load <= 0:
                continue
            length = reach * (0.5 + 0.5 * node.load / heaviest)
            angle = np.radians(node.load_angle)
            tail = deformed[index]
            tip = tail + length * np.array([np.cos(angle), np.sin(angle)])
            ax.annotate("", xy=(tip[1], tip[0]), xytext=(tail[1], tail[0]), zorder=7,
                        arrowprops=dict(arrowstyle="-|>", color=p["ink"], linewidth=2, mutation_scale=16,
                                        shrinkA=6, shrinkB=0))
            label = tail + (length + 0.045 * extent) * np.array([np.cos(angle), np.sin(angle)])
            ax.text(label[1], label[0], f"{node.load:g} kN", color=p["ink"], fontsize=size, ha="center", va="center",
                    zorder=7, bbox=dict(boxstyle="round,pad=0.2", facecolor=p["ground"], edgecolor="none", alpha=0.85))

        if not truss.nodes:
            ax.text(0.5, 0.5, "Click to place the first node, then click again to draw a rod.",
                    transform=ax.transAxes, ha="center", va="center", color=p["soft"], fontsize=size + 1)

        if self.frozen_view:
            ax.set_xlim(self.frozen_view[0])
            ax.set_ylim(self.frozen_view[1])
        else:
            # Widen one direction so that 1 m is the same on both axes and the plot fills its space
            centre = (low + high) / 2
            half_X, half_Y = (high - low) / 2 + margin
            shape = ax.bbox.width / max(ax.bbox.height, 1.0)
            half_X, half_Y = max(half_X, half_Y / shape), max(half_Y, half_X * shape)
            ax.set_xlim(centre[1] - half_Y, centre[1] + half_Y)
            ax.set_ylim(centre[0] + half_X, centre[0] - half_X)    # X points down
        ax.set_aspect("equal", adjustable="box")
        ax.grid(True, color=p["line"], linewidth=0.6, alpha=0.7)
        ax.set_axisbelow(True)
        ax.set_xlabel("Y (m)")
        ax.set_ylabel("X (m)")
        title = f"Deformed truss, displacements ×{self.scale_slider.get():.0f}" if solution.ok else "Truss (not solved)"
        self.style_axes(ax, title + "      rod forces in kN" * (solution.ok and self.show_labels.get()))
        if solution.ok:
            handles = [Line2D([], [], color=TENSION, linewidth=3.5, label="Tension"),
                       Line2D([], [], color=COMPRESSION, linewidth=3.5, label="Compression"),
                       Line2D([], [], color=ZERO, linewidth=3.5, label="No force"),
                       Line2D([], [], color=p["fill"], linewidth=1.2, linestyle=":", label="Before loading")]
            ax.legend(handles=handles, loc="lower left", ncols=2, fontsize=size - 1, labelcolor=p["soft"],
                      frameon=True, facecolor="white", edgecolor=p["line"], framealpha=0.9,
                      handlelength=2.2, columnspacing=1.4)

    def swept_node(self):
        """The loaded node whose load direction the right-hand plot turns: the selected one if it has a load."""
        node = self.selected_node()
        if node is not None and node.load > 0:
            return self.selection[1]
        return next((index for index, node in enumerate(self.truss.nodes) if node.load > 0), None)

    def draw_sweep(self):
        p, size = PALETTE, self.font_size
        ax = self.sweep_axes
        ax.clear()
        truss, solution = self.truss, self.solution
        node = self.swept_node() if solution.ok else None
        if node is None:
            ax.set_axis_off()
            ax.text(0.5, 0.5, "Put a load on a node to see how\nthe rod forces change as it turns." if solution.ok
                    else "The rod forces appear here\nonce the truss is stable.",
                    transform=ax.transAxes, ha="center", va="center", color=p["soft"], fontsize=size + 1)
            return
        ax.set_axis_on()

        load_angles = np.linspace(0, 2 * np.pi, 361)
        degrees = np.degrees(load_angles)
        forces = forces_against_load_angle(truss, solution, node, load_angles) / 1e3
        now = truss.nodes[node].load_angle
        largest = np.abs(solution.forces).max()
        few = len(truss.rods) <= 8
        picked_rod = self.selection[1] if self.selection and self.selection[0] == "rod" else None

        ax.axhline(0, color=p["edge"], linewidth=1)
        ax.axvline(now, color=p["soft"], linestyle="--", linewidth=1)
        for rod in range(len(truss.rods)):
            picked = rod == picked_rod
            strong = few or picked
            width, alpha = (3.0 if picked else 2.0 if strong else 1.0), (1.0 if strong else 0.45)
            # Each curve is blue while the rod is in tension and pink while it is in compression
            ax.plot(degrees, np.where(forces[rod] >= 0, forces[rod], np.nan), color=TENSION, linewidth=width, alpha=alpha)
            ax.plot(degrees, np.where(forces[rod] <= 0, forces[rod], np.nan), color=COMPRESSION, linewidth=width, alpha=alpha)
            if strong:
                colour = STATE_COLOURS[state_of(solution.forces[rod], largest)]
                ax.plot(now, solution.forces[rod] / 1e3, "o", markersize=7, markerfacecolor="white",
                        markeredgecolor=p["ink"] if colour == ZERO else colour, markeredgewidth=1.8, zorder=5)
                # Name each curve at its peak instead of using a legend, so nothing covers the curves
                i = int(np.argmax(forces[rod]))
                ha = "left" if degrees[i] < 20 else "right" if degrees[i] > 340 else "center"
                ax.annotate(f"Rod {rod + 1}", (degrees[i], forces[rod, i]), textcoords="offset points", xytext=(0, 5),
                            ha=ha, va="bottom", fontsize=size, color=p["ink"], fontweight="bold" if picked else "normal")

        peak = max(np.abs(forces).max(), 1e-9)
        ax.set_xlim(0, 360)
        ax.set_ylim(-1.15 * peak, 1.25 * peak)
        ax.set_xticks(np.arange(0, 361, 45))
        ax.grid(True, color=p["line"], linewidth=0.8)
        ax.set_xlabel(f"Direction α of the load on {truss.nodes[node].name} (deg, from X towards Y)")
        ax.set_ylabel("Axial force N (kN), + = tension")
        self.style_axes(ax, f"Rod forces as the load on {truss.nodes[node].name} turns")


if __name__ == "__main__":
    root = tk.Tk()
    TrussApp(root)
    root.mainloop()
