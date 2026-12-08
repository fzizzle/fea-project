classdef DrawTest < matlab.unittest.TestCase
    properties
        Axes
    end

    methods (TestMethodSetup)
        function makeAxes(tc)
            window = uifigure('Visible', 'off', 'Position', [100 100 700 500]);
            tc.addTeardown(@() delete(window));
            tc.Axes = uiaxes(window, 'Position', [10 10 680 480]);
            drawnow;
        end
    end

    methods
        function v = viewOf(~, solution, varargin)
            % A plain view of the solved truss; name-value pairs change single fields
            v = struct('deformed', solution.coordinates, 'scale', 300, 'selKind', '', 'selIndex', 0, ...
                'tool', 'select', 'rodStart', 0, 'hover', 0, 'cursor', [], 'showLabels', true, ...
                'frozen', [], 'fontSize', 10, 'dragging', false);
            for k = 1:2:numel(varargin)
                v.(varargin{k}) = varargin{k + 1};
            end
        end

        function n = count(tc, varargin)
            n = numel(findobj(tc.Axes, varargin{:}));
        end
    end

    methods (Test)
        function theViewHasTheSameScaleInBothDirections(tc)
            t = truss.handout();
            solution = truss.solve(t);
            pixels = tc.Axes.InnerPosition(3:4);
            info = trussui.drawTruss(tc.Axes, t, solution, tc.viewOf(solution));
            tc.verifyEqual(diff(tc.Axes.XLim) / pixels(1), diff(tc.Axes.YLim) / pixels(2), 'RelTol', 1e-9);
            tc.verifyEqual(info.mpp, diff(tc.Axes.XLim) / pixels(1), 'RelTol', 1e-9);
            % The title and labels are in place now: the finished plot
            % still has one scale, to within 1 %.
            drawnow;
            box = tc.Axes.InnerPosition(3:4);
            tc.verifyEqual(diff(tc.Axes.XLim) / box(1), diff(tc.Axes.YLim) / box(2), 'RelTol', 0.01);
            tc.verifyEqual(info.limitsY, tc.Axes.XLim);
            tc.verifyEqual(info.limitsX, tc.Axes.YLim);
            tc.verifyEqual(char(tc.Axes.YDir), 'reverse');          % X points down
            tc.verifyEqual(info.gridStep, 0.05);
            Y = solution.coordinates(:, 2);
            X = solution.coordinates(:, 1);
            tc.verifyTrue(all(Y > tc.Axes.XLim(1) & Y < tc.Axes.XLim(2)));
            tc.verifyTrue(all(X > tc.Axes.YLim(1) & X < tc.Axes.YLim(2)));
        end

        function aSolvedTrussShowsBothShapesAndItsForces(tc)
            t = truss.handout();
            solution = truss.solve(t);
            trussui.drawTruss(tc.Axes, t, solution, tc.viewOf(solution));
            tc.verifyEqual(tc.count('Type', 'line', 'LineStyle', ':'), 3 + 1);   % three rods and the legend entry
            tc.verifyEqual(tc.count('Type', 'text'), 3 + 4 + 1);                 % rod forces, node names, the load
            tc.verifyEqual(tc.Axes.Title.String, 'Deformed truss, displacements ×300      rod forces in kN');
            tc.verifyNotEmpty(tc.Axes.Legend);
            labels = get(findobj(tc.Axes, 'Type', 'text'), 'String');
            tc.verifyTrue(all(ismember({'+6.07', '+5.07', '-1.00', 'A', 'B', 'C', 'D', '10 kN'}, labels)));
        end

        function rodsTakeTheColourOfTheirState(tc)
            p = trussui.palette();
            t = truss.handout();
            solution = truss.solve(t);
            trussui.drawTruss(tc.Axes, t, solution, tc.viewOf(solution));
            tc.verifyEqual(tc.count('Type', 'line', 'LineStyle', '-', 'Color', p.tension), 2 + 1);       % rods 1, 2 and the legend
            tc.verifyEqual(tc.count('Type', 'line', 'LineStyle', '-', 'Color', p.compression), 1 + 1);   % rod 3 and the legend
        end

        function theForceLabelsCanBeHidden(tc)
            t = truss.handout();
            solution = truss.solve(t);
            trussui.drawTruss(tc.Axes, t, solution, tc.viewOf(solution, 'showLabels', false));
            tc.verifyEqual(tc.count('Type', 'text'), 4 + 1);
            tc.verifyEqual(tc.Axes.Title.String, 'Deformed truss, displacements ×300');
        end

        function theSelectedRodGetsAHalo(tc)
            t = truss.handout();
            solution = truss.solve(t);
            trussui.drawTruss(tc.Axes, t, solution, tc.viewOf(solution));
            plain = tc.count('Type', 'line');
            trussui.drawTruss(tc.Axes, t, solution, tc.viewOf(solution, 'selKind', 'rod', 'selIndex', 2));
            tc.verifyEqual(tc.count('Type', 'line'), plain + 1);
        end

        function theSelectedNodeGetsAHalo(tc)
            t = truss.handout();
            solution = truss.solve(t);
            trussui.drawTruss(tc.Axes, t, solution, tc.viewOf(solution, 'selKind', 'node', 'selIndex', 1));
            tc.verifyEqual(tc.count('Type', 'scatter'), 1);
        end

        function theLegendIsLeftOutDuringADrag(tc)
            t = truss.handout();
            solution = truss.solve(t);
            trussui.drawTruss(tc.Axes, t, solution, tc.viewOf(solution));
            trussui.drawTruss(tc.Axes, t, solution, tc.viewOf(solution, 'dragging', true));
            tc.verifyEmpty(tc.Axes.Legend);
        end

        function theDrawingCannotBePicked(tc)
            t = truss.handout();
            solution = truss.solve(t);
            trussui.drawTruss(tc.Axes, t, solution, tc.viewOf(solution, 'selKind', 'node', 'selIndex', 1));
            tc.assertNotEmpty(tc.Axes.Children);
            tc.verifyEqual(unique(cellstr(get(tc.Axes.Children, 'PickableParts'))), {'none'});
            tc.assertNotEmpty(tc.Axes.Legend);
            tc.verifyEqual(char(tc.Axes.Legend.PickableParts), 'none');
            tc.verifyNotEqual(char(tc.Axes.PickableParts), 'none');     % the axes itself takes the clicks
        end

        function anUnsolvedTrussIsDrawnWithoutForces(tc)
            t = truss.handout();
            for k = 2:4
                t.nodes(k).support = 'free';
            end
            solution = truss.solve(t);
            trussui.drawTruss(tc.Axes, t, solution, tc.viewOf(solution));
            tc.verifyEqual(tc.Axes.Title.String, 'Truss (not solved)');
            tc.verifyEqual(tc.count('Type', 'line', 'LineStyle', ':'), 0);
            tc.verifyEqual(tc.count('Type', 'text'), 4 + 1);
            tc.verifyEmpty(tc.Axes.Legend);
        end

        function everyKindOfSupportHasItsSymbol(tc)
            t = truss.warrenBridge();                    % node 1 is pinned, node 5 slides along Y
            solution = truss.solve(t);
            trussui.drawTruss(tc.Axes, t, solution, tc.viewOf(solution));
            tc.verifyEqual(tc.count('Type', 'line', 'Marker', '^'), 2);
            tc.verifyEqual(tc.count('Type', 'line', 'Marker', '>'), 0);
            t.nodes(5).support = 'slide_x';
            solution = truss.solve(t);
            trussui.drawTruss(tc.Axes, t, solution, tc.viewOf(solution));
            tc.verifyEqual(tc.count('Type', 'line', 'Marker', '^'), 1);
            tc.verifyEqual(tc.count('Type', 'line', 'Marker', '>'), 1);
        end

        function theRodToolRingsItsTargetsAndFollowsTheMouse(tc)
            t = truss.handout();
            solution = truss.solve(t);
            rings = {'Type', 'line', 'Marker', 'o', 'MarkerSize', 21};
            trussui.drawTruss(tc.Axes, t, solution, tc.viewOf(solution, 'tool', 'rod'));
            tc.verifyEqual(tc.count(rings{:}), 4);
            tc.verifyEqual(tc.count('Type', 'line', 'LineStyle', '--'), 0);

            % Starting from B: C and D can be joined to it, A already is
            trussui.drawTruss(tc.Axes, t, solution, ...
                tc.viewOf(solution, 'tool', 'rod', 'rodStart', 2, 'cursor', [0.5 0.5]));
            tc.verifyEqual(tc.count(rings{:}), 2);
            band = findobj(tc.Axes, 'Type', 'line', 'LineStyle', '--');
            tc.verifyEqual([band.XData; band.YData], [-1 0.5; 0 0.5]);     % from B to the mouse

            % Over C the line jumps to C, and C's ring is filled in
            trussui.drawTruss(tc.Axes, t, solution, ...
                tc.viewOf(solution, 'tool', 'rod', 'rodStart', 2, 'cursor', [0.03 0.02], 'hover', 3));
            band = findobj(tc.Axes, 'Type', 'line', 'LineStyle', '--');
            tc.verifyEqual([band.XData; band.YData], [-1 0; 0 0]);
            tc.verifyEqual(tc.count(rings{:}), 1);
            tc.verifyEqual(tc.count('Type', 'scatter'), 2);                % the start's halo and the filled ring
        end

        function anEmptyTrussShowsAHint(tc)
            t = truss.empty();
            solution = truss.solve(t);
            trussui.drawTruss(tc.Axes, t, solution, tc.viewOf(solution));
            hint = findobj(tc.Axes, 'Type', 'text');
            tc.verifyEqual(hint.String, 'Click to place the first node, then click again to draw a rod.');
        end

        function aFrozenViewIsKept(tc)
            t = truss.handout();
            solution = truss.solve(t);
            frozen = struct('x', [-1 3], 'y', [-2 2]);
            trussui.drawTruss(tc.Axes, t, solution, tc.viewOf(solution, 'frozen', frozen));
            tc.verifyEqual(tc.Axes.XLim, [-2 2]);
            tc.verifyEqual(tc.Axes.YLim, [-1 3]);
        end

        function everyPresetDraws(tc)
            [~, makers] = truss.presets();
            for k = 1:numel(makers)
                t = makers{k}();
                solution = truss.solve(t);
                deformed = solution.coordinates + 100 * reshape(solution.q, 2, [])';
                trussui.drawTruss(tc.Axes, t, solution, tc.viewOf(solution, 'deformed', deformed));
                tc.verifyGreaterThanOrEqual(tc.count('Type', 'line'), 2 * size(t.rods, 1));
            end
        end

        function theSweepPlotsEachRodInTwoColours(tc)
            t = truss.handout();
            solution = truss.solve(t);
            trussui.drawSweep(tc.Axes, t, solution, tc.viewOf(solution));
            tc.verifyEqual(tc.Axes.XLim, [0 360]);
            tc.verifyEqual(char(tc.Axes.YDir), 'normal');
            tc.verifyEqual(tc.count('Type', 'line'), 2 + 2 * 3 + 3);   % zero line, load direction, two per rod, a marker per rod
            labels = get(findobj(tc.Axes, 'Type', 'text'), 'String');
            tc.verifyEqual(sort(labels)', {'Rod 1', 'Rod 2', 'Rod 3'});
            tc.verifyEqual(tc.Axes.Title.String, 'Rod forces as the load on A turns');
            tc.verifyEqual(tc.Axes.XLabel.String, 'Direction α of the load on A (deg, from X towards Y)');
        end

        function theSweepMarksTheForcesAtTheCurrentDirection(tc)
            t = truss.handout();
            solution = truss.solve(t);
            trussui.drawSweep(tc.Axes, t, solution, tc.viewOf(solution));
            markers = findobj(tc.Axes, 'Type', 'line', 'Marker', 'o');
            tc.verifyEqual(sort([markers.YData]), sort(solution.forces' / 1e3), 'RelTol', 1e-9);
            tc.verifyEqual(unique([markers.XData]), 30);
        end

        function theSweepExplainsItselfWhenNoNodeIsLoaded(tc)
            t = truss.handout();
            t.nodes(1).load = 0;
            solution = truss.solve(t);
            trussui.drawSweep(tc.Axes, t, solution, tc.viewOf(solution));
            message = findobj(tc.Axes, 'Type', 'text');
            tc.verifyEqual(strjoin(cellstr(message.String), ' '), ...
                'Put a load on a node to see how the rod forces change as it turns.');
            tc.verifyEqual(char(tc.Axes.Visible), 'off');
            tc.verifyEqual(tc.count('Type', 'line'), 0);
        end

        function theSweepWaitsForAStableTruss(tc)
            t = truss.handout();
            for k = 2:4
                t.nodes(k).support = 'free';
            end
            solution = truss.solve(t);
            trussui.drawSweep(tc.Axes, t, solution, tc.viewOf(solution));
            message = findobj(tc.Axes, 'Type', 'text');
            tc.verifyEqual(strjoin(cellstr(message.String), ' '), ...
                'The rod forces appear here once the truss is stable.');
        end

        function theSweepComesBackAfterAMessage(tc)
            t = truss.handout();
            solution = truss.solve(t);
            unloaded = t;
            unloaded.nodes(1).load = 0;
            trussui.drawSweep(tc.Axes, unloaded, truss.solve(unloaded), tc.viewOf(solution));
            trussui.drawSweep(tc.Axes, t, solution, tc.viewOf(solution));
            tc.verifyEqual(char(tc.Axes.Visible), 'on');
            tc.verifyEqual(tc.count('Type', 'text'), 3);
        end

        function manyRodsAreDrawnFaintExceptTheSelectedOne(tc)
            t = truss.warrenBridge();                    % 15 rods
            solution = truss.solve(t);
            trussui.drawSweep(tc.Axes, t, solution, tc.viewOf(solution));
            tc.verifyEqual(tc.count('Type', 'line', 'Marker', 'o'), 0);
            tc.verifyEqual(tc.count('Type', 'text'), 0);
            trussui.drawSweep(tc.Axes, t, solution, tc.viewOf(solution, 'selKind', 'rod', 'selIndex', 4));
            label = findobj(tc.Axes, 'Type', 'text');
            tc.verifyEqual(label.String, 'Rod 4');
            tc.verifyEqual(tc.count('Type', 'line', 'Marker', 'o'), 1);
            tc.verifyEqual(tc.count('Type', 'line', 'LineWidth', 3), 2);   % its two curves are the thick ones
        end
    end
end
