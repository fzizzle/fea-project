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
        DrawnBox = [0 0]                % the truss plot's size in pixels when it was last drawn
        ViewLimits = struct('x', [0 1], 'y', [0 1])     % the truss plot's limits in m
        LayoutShape = ''                % 'wide' or 'tall'
        FontSize = 10

        % ---- widgets
        Figure
        Sidebar
        PlotGrid
        Toolbar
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
    end

    properties (Access = private)
        Pending = false                 % a change is waiting to be shown
        Updating = false                % an update is running
        LayoutKey = ''
        HandoutShown = true
        TableStates = {}
        ShownPanel = '?'                % which part of the Selection card is showing: '', 'node' or 'rod'
        InspectedName = ''              % the node the Selection card's boxes were last filled for
        ToolbarFit = ''                 % how the toolbar's columns are set: 'fixed' or 'shared'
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
            extra = 0;                  % redraws made because the plot changed size under its drawing
            try
                while app.Pending && isvalid(app.Figure)
                    app.Pending = false;
                    app.refresh();
                    drawnow limitrate
                    if isvalid(app.Figure)
                        % A value typed in the Selection card and confirmed by a click on the
                        % plot arrives after that click. The card is refilled only here, after
                        % the waiting events have run, so the value still finds its node.
                        app.catchUp();
                        app.showInspector();
                    end
                    if isvalid(app.Figure) && ~app.Pending && extra < 3
                        % The requests have stopped. The drawing was fitted to the truss plot's
                        % size in pixels. The layout, the title and the axis labels can change
                        % that size afterwards, so finish the screen update and draw once more
                        % if they did: three times at most, so this cannot go round for ever.
                        drawnow;
                        if isvalid(app.Figure) && app.plotResized()
                            extra = extra + 1;
                            app.Pending = true;
                        end
                    end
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
            app.DrawnBox = app.TrussAxes.InnerPosition(3:4);
            info = trussui.drawTruss(app.TrussAxes, app.T, app.Solution, v);
            app.GridStep = info.gridStep;
            app.MetresPerPixel = info.mpp;
            app.ViewLimits = struct('x', info.limitsX, 'y', info.limitsY);
            if app.ShowSweep.Value
                trussui.drawSweep(app.SweepAxes, app.T, app.Solution, v);
            end
        end

        function yes = plotResized(app)
            % True when the truss plot is no longer the size its drawing was fitted to.
            yes = any(abs(app.TrussAxes.InnerPosition(3:4) - app.DrawnBox) > 1);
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
            heights = {54, 30 + 24 * min(max(numberOfRods, 1), 30), 30 + 24 * min(max(numel(supported), 1), 8), 34};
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
            % The six toolbar buttons need 564 px. In a narrower window they share the bar in the
            % same proportions and the hint gets no room. The bar is as wide as the plot area.
            fit = 'fixed';
            if area(1) < 564
                fit = 'shared';
            end
            if ~strcmp(fit, app.ToolbarFit)
                app.ToolbarFit = fit;
                if strcmp(fit, 'fixed')
                    app.Toolbar.ColumnWidth = {100, 100, 100, 100, 70, 70, '1x'};
                else
                    app.Toolbar.ColumnWidth = {'10x', '10x', '10x', '10x', '7x', '7x', 0};
                end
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
            app.Drag = [];
            app.FrozenView = [];
            app.requestUpdate();
        end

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
            app.Drag = [];              % a drag whose release never came ends here
            app.FrozenView = [];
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
                        % Hold the view from the press: if it moved before the release (a value
                        % typed in the Selection card lands after this click), the mouse would
                        % point at another spot and the click would become a drag.
                        app.FrozenView = app.ViewLimits;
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
            cursor = app.Cursor;
            app.Cursor = app.snapped(point);
            if ~isempty(app.Drag)
                if app.dragTo(point)
                    app.requestUpdate();
                end
            elseif strcmp(app.Tool, 'rod')
                [kind, index] = app.pickAt(point);
                hover = 0;
                if strcmp(kind, 'node')
                    hover = index;
                end
                if hover ~= app.Hover || (app.RodStart > 0 && ~isequal(cursor, app.Cursor))
                    app.Hover = hover;
                    app.requestUpdate();    % the dashed line and the hover ring follow the mouse
                end
            end
        end

        function changed = dragTo(app, point)
            % Move the pressed node with the mouse. True when anything changed, so that the
            % caller asks for an update only then.
            changed = false;
            drag = app.Drag;
            if drag.node > numel(app.T.nodes)  % the truss was replaced under the drag
                app.Drag = [];
                app.FrozenView = [];
                return
            end
            if ~drag.moved
                if norm(point - drag.press) < 4 * app.MetresPerPixel
                    return                  % a click, not a drag
                end
                app.Drag.moved = true;
                app.checkpoint();
                app.geometryEdited();
                app.FrozenView = app.ViewLimits;
                changed = true;
            end
            spot = app.snapped(drag.start + point - drag.press);
            node = app.T.nodes(drag.node);
            if ~isequal(spot, [node.X, node.Y]) && ...
                    truss.nodeAt(app.T, spot(1), spot(2)) == 0  % two nodes may not share a point
                app.T.nodes(drag.node).X = spot(1);
                app.T.nodes(drag.node).Y = spot(2);
                changed = true;
            end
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
            app.requestUpdate();            % one update, which also refills the tables
        end

        function spot = snapped(app, point)
            % The point moved to the nearest grid crossing, when "Snap to grid" is on
            spot = point;
            if app.Snap.Value
                spot = round(round(point / app.GridStep) * app.GridStep, 9);
            end
        end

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
            path = fullfile(folder, name);
            [~, ~, extension] = fileparts(path);
            if isempty(extension)
                path = [path '.json'];
            end
            app.saveFile(path);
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
            app.resetEditing();
            app.geometryEdited();
            app.setTool('rod');         % the first thing to do is to draw a rod; this also redraws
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
            if ~isfinite(X) || ~isfinite(Y)    % a box can hand over Inf or NaN
                app.XField.Value = current.X;
                app.YField.Value = current.Y;
                return
            end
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
            app.Drag = [];
            app.FrozenView = [];
            app.geometryEdited();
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
            app.resetEditing();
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
            app.resetEditing();
            if app.HandoutLive
                app.LSlider.Value = 1;
                app.ThetaSlider.Value = 45;
                app.SelKind = 'node';
                app.SelIndex = 1;
            end
            app.CurrentFile = '';
            app.fitDeformationScale();
            app.requestUpdate();
        end

        function setTruss(app, t)
            % Replace the truss by one that does not come from a preset (a file, or a test)
            app.checkpoint();
            app.T = t;
            app.resetEditing();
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
        function resetEditing(app)
            % The whole truss was replaced: nothing stays selected, started, hovered or dragged
            app.SelKind = '';
            app.SelIndex = 0;
            app.RodStart = 0;
            app.Hover = 0;
            app.Drag = [];
            app.FrozenView = [];
        end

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

            app.RodTable.SelectionChangedFcn = @(~, event) app.rodRowClicked(event.Selection);
            app.Figure.WindowButtonDownFcn = @(~, ~) app.pressed();
            app.Figure.WindowButtonMotionFcn = @(~, ~) app.moved();
            app.Figure.WindowButtonUpFcn = @(~, ~) app.released();
            app.Figure.WindowKeyPressFcn = @(~, event) app.keyPressed(event.Key, event.Modifier);
            app.OpenButton.ButtonPushedFcn = @(~, ~) app.openDialog();
            app.SaveButton.ButtonPushedFcn = @(~, ~) app.saveDialog();
            app.ClearButton.ButtonPushedFcn = @(~, ~) app.clearTruss();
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

            app.buildInspector(side);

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
            grid.RowHeight = {54, 102, 102, 34};
            app.ResultsGrid = grid;
            app.SummaryLabel = uilabel(grid, 'FontName', 'Courier New', 'VerticalAlignment', 'top');
            app.RodTable = uitable(grid, 'ColumnName', {'Rod', 'N (kN)', 'σ (MPa)', 'State'}, 'RowName', {}, ...
                'ColumnWidth', {62, 70, 70, '1x'}, 'SelectionType', 'row', 'Multiselect', 'off');
            app.SupportTable = uitable(grid, 'ColumnName', {'Support', 'R_x (kN)', 'R_y (kN)'}, 'RowName', {}, ...
                'ColumnWidth', {80, '1x', '1x'});
            uilabel(grid, 'WordWrap', 'on', 'FontColor', p.soft, ...
                'Text', 'Positive N is tension. X points down and Y points right, as in the handout.');
        end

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
            app.Toolbar = bar;                      % setLayout fits its columns to the window
            list = trussui.tools();
            for k = 1:size(list, 1)
                key = list{k, 1};
                % A narrow window clips the text of a button: the tooltip says what the tool does
                app.ToolButtons.(key) = uibutton(bar, 'state', ...
                    'Text', sprintf('%s  %s', list{k, 2}, upper(list{k, 3})), 'Tooltip', list{k, 4}, ...
                    'ValueChangedFcn', @(~, ~) app.setTool(key));
            end
            app.UndoButton = uibutton(bar, 'Text', 'Undo', 'Tooltip', 'Undo', 'ButtonPushedFcn', @(~, ~) app.undo());
            app.RedoButton = uibutton(bar, 'Text', 'Redo', 'Tooltip', 'Redo', 'ButtonPushedFcn', @(~, ~) app.redo());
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
