function drawSweep(ax, t, solution, view)
%DRAWSWEEP Plot the force in each rod as the load on one node turns through 360 degrees.
%   view is the struct that drawTruss takes; selKind, selIndex and fontSize are used.
p = trussui.palette();
fontSize = view.fontSize;
if ~isempty(ax.Legend)
    delete(ax.Legend);
end
cla(ax);
hold(ax, 'on');

node = 0;
if solution.ok
    node = trussui.sweptNode(t, view.selKind, view.selIndex);
end
if node == 0
    if solution.ok
        message = {'Put a load on a node to see how', 'the rod forces change as it turns.'};
    else
        message = {'The rod forces appear here', 'once the truss is stable.'};
    end
    axis(ax, 'off');
    title(ax, '');
    text(ax, 0.5, 0.5, message, 'Units', 'normalized', 'HorizontalAlignment', 'center', ...
        'Color', p.soft, 'FontSize', fontSize + 1);
    return
end
axis(ax, 'on');

loadAngles = linspace(0, 2 * pi, 361);
degrees = rad2deg(loadAngles);
forces = truss.forcesAgainstLoadAngle(t, solution, node, loadAngles) / 1e3;      % kN
loadDirection = t.nodes(node).load_angle;
largest = max(abs(solution.forces));
numberOfRods = size(t.rods, 1);
few = numberOfRods <= 8;
pickedRod = 0;
if strcmp(view.selKind, 'rod')
    pickedRod = view.selIndex;
end
peak = max(max(abs(forces(:))), 1e-9);
limits = [-1.15 * peak, 1.25 * peak];

line(ax, [0 360], [0 0], 'Color', p.edge, 'LineWidth', 1);
line(ax, [loadDirection loadDirection], limits, 'Color', p.soft, 'LineStyle', '--', 'LineWidth', 1);

% Each curve is blue while the rod is in tension and pink while it is in compression
for rod = 1:numberOfRods
    picked = rod == pickedRod;
    strong = few || picked;
    width = 1;
    fade = 0.45;
    if picked
        width = 3;
        fade = 1;
    elseif strong
        width = 2;
        fade = 1;
    end
    tension = forces(rod, :);
    tension(tension < 0) = NaN;
    compression = forces(rod, :);
    compression(compression > 0) = NaN;
    line(ax, degrees, tension, 'Color', trussui.blend(p.ground, p.tension, fade), 'LineWidth', width);
    line(ax, degrees, compression, 'Color', trussui.blend(p.ground, p.compression, fade), 'LineWidth', width);
end

% A marker at the current direction, and each curve named at its peak instead of in a legend,
% so nothing covers the curves
for rod = 1:numberOfRods
    picked = rod == pickedRod;
    if ~(few || picked)
        continue
    end
    colour = p.(trussui.stateOf(solution.forces(rod), largest));
    if isequal(colour, p.zero)
        colour = p.ink;
    end
    line(ax, loadDirection, solution.forces(rod) / 1e3, 'Marker', 'o', 'MarkerSize', 7, 'MarkerFaceColor', 'w', ...
        'MarkerEdgeColor', colour, 'LineWidth', 1.8, 'LineStyle', 'none');
    [top, i] = max(forces(rod, :));
    align = 'center';
    if degrees(i) < 20
        align = 'left';
    elseif degrees(i) > 340
        align = 'right';
    end
    weight = 'normal';
    if picked
        weight = 'bold';
    end
    text(ax, degrees(i), top, sprintf('Rod %d', rod), 'HorizontalAlignment', align, ...
        'VerticalAlignment', 'bottom', 'FontSize', fontSize, 'Color', p.ink, 'FontWeight', weight, ...
        'Clipping', 'on');
end

ax.YDir = 'normal';
ax.XLim = [0 360];
ax.YLim = limits;
ax.XTick = 0:45:360;
grid(ax, 'on');
box(ax, 'on');
ax.Layer = 'bottom';
ax.GridColor = p.line;
ax.GridAlpha = 1;
name = t.nodes(node).name;
xlabel(ax, sprintf('Direction α of the load on %s (deg, from X towards Y)', name), 'Interpreter', 'none');
ylabel(ax, 'Axial force N (kN), + = tension');
trussui.styleAxes(ax, sprintf('Rod forces as the load on %s turns', name), fontSize);
end
