function info = drawTruss(ax, t, solution, view)
%DRAWTRUSS Draw the truss in ax, with Y across and X down so the picture matches the handout.
%   view is a struct: deformed, scale, selKind, selIndex, tool, rodStart, hover, cursor,
%   showLabels, frozen, fontSize, dragging. info returns mpp (metres per pixel), gridStep,
%   limitsX and limitsY.
p = trussui.palette();
fontSize = view.fontSize;
original = solution.coordinates;
deformed = view.deformed;
forces = solution.forces;
largest = max([abs(forces); 0]);
numberOfNodes = numel(t.nodes);
numberOfRods = size(t.rods, 1);
rodPicked = strcmp(view.selKind, 'rod') && view.selIndex >= 1 && view.selIndex <= numberOfRods;

% The view is fitted to the truss, with room around it for the load arrows
if numberOfNodes > 1
    points = [original; deformed];
else
    points = [original; 0 0; 1 1];
end
low = min(points, [], 1);
high = max(points, [], 1);
extent = max([high - low, 1e-6]);
margin = 0.32 * extent;
reach = 0.2 * extent;                               % length of the longest load arrow
steps = trussui.gridSteps();
info.gridStep = max(steps(steps <= max(extent / 30, steps(1))));

pixels = max(ax.InnerPosition(3:4), 1);             % width and height of the plot box
if isempty(view.frozen)
    % Widen one direction so that 1 m is the same on both axes and the plot fills its space
    centre = (low + high) / 2;
    half = (high - low) / 2 + margin;               % [half X, half Y]
    shape = pixels(1) / pixels(2);
    halfX = max(half(1), half(2) / shape);
    halfY = max(half(2), half(1) * shape);
    limitsX = centre(1) + [-halfX, halfX];
    limitsY = centre(2) + [-halfY, halfY];
else
    limitsX = view.frozen.x;
    limitsY = view.frozen.y;
end
mpp = diff(limitsY) / pixels(1);
pt = mpp * get(groot, 'ScreenPixelsPerInch') / 72;  % metres in one point
info.mpp = mpp;
info.limitsX = limitsX;
info.limitsY = limitsY;

if ~isempty(ax.Legend)
    delete(ax.Legend);
end
cla(ax);
hold(ax, 'on');

% Colour and width of each rod: thicker rods carry more
colours = repmat(p.soft, numberOfRods, 1);
widths = 2.5 * ones(numberOfRods, 1);
if solution.ok
    for rod = 1:numberOfRods
        colours(rod, :) = p.(trussui.stateOf(forces(rod), largest));
        if largest > 0
            widths(rod) = 2.5 + 3.0 * abs(forces(rod)) / largest;
        end
    end
end

% Layer 1: the rods before loading, dotted
if solution.ok
    for rod = 1:numberOfRods
        ends = original(t.rods(rod, :), :);
        line(ax, ends(:, 2), ends(:, 1), 'Color', p.fill, 'LineStyle', ':', 'LineWidth', 1.2);
    end
end

% Layer 2: a soft halo marks the selected rod
if rodPicked
    ends = deformed(t.rods(view.selIndex, :), :);
    line(ax, ends(:, 2), ends(:, 1), 'Color', trussui.blend(p.ground, p.accent, 0.22), ...
        'LineWidth', widths(view.selIndex) + 9);
end

% Layer 3: the rods
for rod = 1:numberOfRods
    ends = deformed(t.rods(rod, :), :);
    line(ax, ends(:, 2), ends(:, 1), 'Color', colours(rod, :), 'LineWidth', widths(rod));
end

% Layer 4: the rod being drawn follows the mouse, and jumps to a ringed node under it
targets = trussui.rodTargets(t, view.tool, view.rodStart);
if strcmp(view.tool, 'rod') && view.rodStart >= 1 && view.rodStart <= numberOfNodes && ~isempty(view.cursor)
    start = original(view.rodStart, :);
    stop = view.cursor;
    if view.hover >= 1 && view.hover <= numberOfNodes && targets(view.hover)
        stop = original(view.hover, :);
    end
    line(ax, [start(2) stop(2)], [start(1) stop(1)], 'Color', p.accent, 'LineStyle', '--', 'LineWidth', 1.8);
end

% Layer 5: supports. A triangle for a pin, a triangle on a rail for a roller.
for n = 1:numberOfNodes
    X = deformed(n, 1);
    Y = deformed(n, 2);
    switch t.nodes(n).support
        case 'pinned'
            triangle(ax, Y, X + 11 * pt, '^', p);
        case 'slide_y'                              % X fixed: the rail runs along Y, below the node
            triangle(ax, Y, X + 11 * pt, '^', p);
            line(ax, Y + [-9 9] * pt, [1 1] * (X + 19 * pt), 'Color', p.edge, 'LineWidth', 1.3);
        case 'slide_x'                              % Y fixed: the rail runs along X, beside the node
            triangle(ax, Y - 11 * pt, X, '>', p);
            line(ax, [1 1] * (Y - 19 * pt), X + [-9 9] * pt, 'Color', p.edge, 'LineWidth', 1.3);
    end
end

% Layer 6: nodes. With the rod tool, every node that can be clicked gets a green ring,
% and the one under the mouse is filled in.
for n = 1:numberOfNodes
    X = deformed(n, 1);
    Y = deformed(n, 2);
    picked = (strcmp(view.selKind, 'node') && view.selIndex == n) || ...
        (strcmp(view.tool, 'rod') && view.rodStart == n);
    if picked
        scatter(ax, Y, X, 22^2, p.accent, 'filled', 'MarkerFaceAlpha', 0.22);
    end
    if targets(n)
        if n == view.hover
            scatter(ax, Y, X, 21^2, p.result, 'filled', 'MarkerFaceAlpha', 0.35, ...
                'MarkerEdgeColor', p.result, 'MarkerEdgeAlpha', 0.35, 'LineWidth', 1.6);
        else
            line(ax, Y, X, 'Marker', 'o', 'MarkerSize', 21, 'MarkerFaceColor', 'none', ...
                'MarkerEdgeColor', p.result, 'LineWidth', 1.6, 'LineStyle', 'none');
        end
    end
    face = [1 1 1];
    if strcmp(t.nodes(n).support, 'free')
        face = p.fill;
    end
    edge = p.edge;
    if picked
        edge = p.accent;
    end
    line(ax, Y, X, 'Marker', 'o', 'MarkerSize', 9, 'MarkerFaceColor', face, 'MarkerEdgeColor', edge, ...
        'LineWidth', 1.8, 'LineStyle', 'none');
end

% Layer 7: the force in each rod, written at its middle
if solution.ok && view.showLabels
    for rod = 1:numberOfRods
        middle = mean(deformed(t.rods(rod, :), :), 1);
        colour = colours(rod, :);
        if isequal(colour, p.zero)
            colour = p.ink;
        end
        weight = 'normal';
        if rodPicked && view.selIndex == rod
            weight = 'bold';
        end
        text(ax, middle(2), middle(1), sprintf('%+.2f', forces(rod) / 1e3), ...
            'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', 'FontSize', fontSize - 1, ...
            'Color', colour, 'FontWeight', weight, 'BackgroundColor', 'w', 'EdgeColor', p.line, ...
            'LineWidth', 0.8, 'Margin', 2, 'Clipping', 'on');
    end
end

% Layer 8: load arrows. They grow with the load, but the smallest stays visible.
heaviest = max([t.nodes.load, 0]);
for n = 1:numberOfNodes
    P = t.nodes(n).load;
    if P <= 0
        continue
    end
    len = reach * (0.5 + 0.5 * P / heaviest);
    direction = [cosd(t.nodes(n).load_angle), sind(t.nodes(n).load_angle)];     % [along X, along Y]
    tail = deformed(n, :);
    tip = tail + len * direction;
    arrow(ax, tail + 6 * pt * direction, tip, p.ink, pt);
    spot = tail + (len + 0.045 * extent) * direction;
    text(ax, spot(2), spot(1), sprintf('%g kN', P), 'Color', p.ink, 'FontSize', fontSize, ...
        'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', 'BackgroundColor', p.ground, ...
        'Margin', 1, 'Clipping', 'on');
end

% Layer 9: node names, up and to the right of each node
for n = 1:numberOfNodes
    text(ax, deformed(n, 2) + 9 * pt, deformed(n, 1) - 9 * pt, t.nodes(n).name, 'FontSize', fontSize, ...
        'Color', p.ink, 'FontWeight', 'bold', 'VerticalAlignment', 'bottom', 'Interpreter', 'none', ...
        'Clipping', 'on');
end

if numberOfNodes == 0
    text(ax, 0.5, 0.5, 'Click to place the first node, then click again to draw a rod.', ...
        'Units', 'normalized', 'HorizontalAlignment', 'center', 'Color', p.soft, 'FontSize', fontSize + 1);
end

ax.YDir = 'reverse';                                % X points down
ax.XLim = limitsY;
ax.YLim = limitsX;
grid(ax, 'on');
box(ax, 'on');
ax.Layer = 'bottom';
ax.GridColor = p.line;
ax.GridAlpha = 0.7;
xlabel(ax, 'Y (m)');
ylabel(ax, 'X (m)');
if solution.ok
    heading = sprintf('Deformed truss, displacements ×%.0f', view.scale);
    if view.showLabels
        heading = [heading '      rod forces in kN'];
    end
else
    heading = 'Truss (not solved)';
end
trussui.styleAxes(ax, heading, fontSize);

% The legend costs about 35 ms, so it is left out while a node is dragged
if solution.ok && ~view.dragging
    entries = [line(ax, NaN, NaN, 'Color', p.tension, 'LineWidth', 3.5)
               line(ax, NaN, NaN, 'Color', p.compression, 'LineWidth', 3.5)
               line(ax, NaN, NaN, 'Color', p.zero, 'LineWidth', 3.5)
               line(ax, NaN, NaN, 'Color', p.fill, 'LineStyle', ':', 'LineWidth', 1.2)];
    legend(ax, entries, {'Tension', 'Compression', 'No force', 'Before loading'}, 'Location', 'southwest', ...
        'NumColumns', 2, 'FontSize', fontSize - 1, 'TextColor', p.soft, 'Color', 'w', 'EdgeColor', p.line, ...
        'AutoUpdate', 'off');
end

% Clicks belong to the axes, which stays. A redraw replaces everything drawn here, and a press on
% an object that has just been deleted is lost, so nothing drawn here can be picked.
set(ax.Children, 'PickableParts', 'none');
if ~isempty(ax.Legend)
    ax.Legend.PickableParts = 'none';
end
end

function triangle(ax, x, y, marker, p)
% A support triangle, drawn as a marker so it keeps its size when the view changes
line(ax, x, y, 'Marker', marker, 'MarkerSize', 13, 'MarkerFaceColor', p.line, 'MarkerEdgeColor', p.edge, ...
    'LineWidth', 1.3, 'LineStyle', 'none');
end

function arrow(ax, tail, tip, colour, pt)
% A line from tail to tip with a filled head. tail and tip are [X Y]; pt is the metres in one point.
direction = (tip - tail) / max(norm(tip - tail), eps);
across = [-direction(2), direction(1)];
base = tip - 9 * pt * direction;
line(ax, [tail(2) base(2)], [tail(1) base(1)], 'Color', colour, 'LineWidth', 2);
corners = [tip; base + 4.5 * pt * across; base - 4.5 * pt * across];
patch(ax, corners(:, 2), corners(:, 1), colour, 'EdgeColor', 'none');
end
