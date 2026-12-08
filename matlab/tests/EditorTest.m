classdef EditorTest < matlab.uitest.TestCase
    properties
        App
    end

    methods (TestMethodSetup)
        function openTheEditor(tc)
            tc.App = TrussEditor();
            tc.addTeardown(@() delete(tc.App));
        end
    end

    methods (Test)
        % ---------------------------------------------------------- window, presets, sliders, undo

        function itOpensOnTheHandoutTruss(tc)
            app = tc.App;
            tc.verifyEqual(app.PresetName, 'Three-rod truss (handout)');
            tc.verifyEqual(app.PresetDropDown.Value, 'Three-rod truss (handout)');
            tc.verifyTrue(app.Solution.ok);
            tc.verifyEqual(app.RodTable.Data, { ...
                '1 AB', '+6.072', '+60.72', 'tension'
                '2 AC', '+5.073', '+50.73', 'tension'
                '3 AD', '-0.999', '-9.99', 'compression'});
            tc.verifyEqual(app.SupportTable.Data(:, 1)', {'B', 'C', 'D'});
            summary = app.SummaryLabel.Text;
            tc.verifyTrue(startsWith(summary{1}, 'Most tension') && endsWith(summary{1}, '+6.072 kN  rod 1'));
            tc.verifyTrue(startsWith(summary{2}, 'Most compression') && endsWith(summary{2}, '-0.999 kN  rod 3'));
            tc.verifyTrue(startsWith(summary{3}, 'Largest movement') && endsWith(summary{3}, 'mm  node A'));
            tc.verifyEqual(app.StatusLabel.Text, '●  Stable');
            tc.verifyEqual(app.CountLabel.Text, '4 nodes   ·   3 rods   ·   grid 0.05 m');
            tc.verifyEqual(app.ScaleSlider.Value, 300);
            tc.verifyEqual(app.Deformed, app.Solution.coordinates + 300 * reshape(app.Solution.q, 2, [])', 'AbsTol', 1e-12);
            tc.verifyEqual(app.Tool, 'select');
            tc.verifyTrue(app.ToolButtons.select.Value);
            tc.verifyEqual(app.TrussAxes.Title.String, 'Deformed truss, displacements ×300      rod forces in kN');
            tc.verifyEqual(app.SweepAxes.Title.String, 'Rod forces as the load on A turns');
            tc.verifyEqual(app.HintLabel.Text, 'Click a node or a rod to edit it. Drag a node to move it.');
        end

        function choosingAPresetLoadsIt(tc)
            app = tc.App;
            tc.choose(app.PresetDropDown, 'Warren bridge');
            tc.verifyEqual(app.PresetName, 'Warren bridge');
            tc.verifySize(app.T.nodes, [9 1]);
            tc.verifySize(app.T.rods, [15 2]);
            tc.verifyFalse(app.HandoutLive);
            tc.verifyEqual(char(app.HandoutGrid.Visible), 'off');
            tc.verifyEqual(app.SelKind, '');
            tc.verifySize(app.RodTable.Data, [15 4]);
            tc.verifyTrue(ismember(app.ScaleSlider.Value, [1 2 5 10 20 50 100 200 300 500 1000 2000]));
            tc.verifyEqual(app.CountLabel.Text, '9 nodes   ·   15 rods   ·   grid 0.1 m');
        end

        function comingBackToTheHandoutTrussBringsItsSlidersBack(tc)
            app = tc.App;
            tc.choose(app.PresetDropDown, 'Cantilever');
            tc.choose(app.PresetDropDown, 'Three-rod truss (handout)');
            tc.verifyTrue(app.HandoutLive);
            tc.verifyEqual(char(app.HandoutGrid.Visible), 'on');
            tc.verifyEqual(app.ScaleSlider.Value, 300);
            tc.verifyEqual({app.SelKind, app.SelIndex}, {'node', 1});
        end

        function choosingCustomTrussKeepsThePreset(tc)
            app = tc.App;
            tc.choose(app.PresetDropDown, 'Custom truss');
            tc.verifyEqual(app.PresetName, 'Three-rod truss (handout)');
            tc.verifyEqual(app.PresetDropDown.Value, 'Three-rod truss (handout)');
            tc.verifyEmpty(app.UndoStack);
        end

        function theMaterialSlidersChangeTheSolution(tc)
            app = tc.App;
            before = app.Solution.q(1);
            tc.type(app.ESlider.Field, 105);
            tc.verifyEqual(app.T.E, 105);
            tc.verifyEqual(app.Solution.q(1), 2 * before, 'RelTol', 1e-9);
            tc.type(app.SSlider.Field, 2);
            tc.verifyEqual(app.T.S, 2);
            tc.verifyEqual(app.Solution.q(1), before, 'RelTol', 1e-9);
        end

        function draggingASliderUpdatesTheTruss(tc)
            app = tc.App;
            tc.drag(app.ESlider.Slider, 210, 300);
            tc.verifyEqual(app.T.E, 300, 'AbsTol', 5);
            tc.verifyEqual(app.T.E, app.ESlider.Value);
        end

        function theHandoutSlidersReshapeTheTruss(tc)
            app = tc.App;
            tc.type(app.LSlider.Field, 2);
            tc.verifyEqual([app.T.nodes.X], [2 0 0 0]);
            tc.verifyEqual([app.T.nodes.Y], [0 -2 0 2], 'AbsTol', 1e-12);
            tc.type(app.ThetaSlider.Field, 30);
            tc.verifyEqual(app.T.nodes(4).Y, 2 * tand(30), 'AbsTol', 1e-12);
            tc.verifyTrue(app.HandoutLive);
            tc.verifyEqual(app.PresetName, 'Three-rod truss (handout)');
        end

        function theDeformationScaleChangesTheDrawingOnly(tc)
            app = tc.App;
            forces = app.Solution.forces;
            tc.type(app.ScaleSlider.Field, 1000);
            tc.verifyEqual(app.Deformed, app.Solution.coordinates + 1000 * reshape(app.Solution.q, 2, [])', 'AbsTol', 1e-12);
            tc.verifyEqual(app.Solution.forces, forces);
            tc.verifyEqual(app.TrussAxes.Title.String, 'Deformed truss, displacements ×1000      rod forces in kN');
            tc.verifyEmpty(app.UndoStack);
        end

        function theToolButtonsSwitchTools(tc)
            app = tc.App;
            p = trussui.palette();
            tc.press(app.ToolButtons.rod);
            tc.verifyEqual(app.Tool, 'rod');
            tc.verifyTrue(app.ToolButtons.rod.Value);
            tc.verifyFalse(app.ToolButtons.select.Value);
            tc.verifyEqual(app.ToolButtons.rod.BackgroundColor, p.accent);
            tc.verifyEqual(app.ToolButtons.select.BackgroundColor, p.panel);
            tc.verifyEqual(app.HintLabel.Text, 'Click a ringed node, then a second one or an empty spot, to join them.');
            tc.press(app.ToolButtons.rod);                  % pressing the chosen tool again keeps it
            tc.verifyTrue(app.ToolButtons.rod.Value);
            tc.verifyEqual(app.Tool, 'rod');
        end

        function theViewBoxesChangeTheDrawing(tc)
            app = tc.App;
            tc.choose(app.ShowLabels, false);
            tc.verifyEqual(app.TrussAxes.Title.String, 'Deformed truss, displacements ×300');
            tc.choose(app.ShowSweep, false);
            tc.verifyEqual(char(app.SweepPanel.Visible), 'off');
            tc.verifyEqual(app.PlotGrid.ColumnWidth, {'1x', 0});
            tc.choose(app.ShowSweep, true);
            tc.verifyEqual(char(app.SweepPanel.Visible), 'on');
            tc.choose(app.Snap, false);
            tc.verifyEqual(app.CountLabel.Text, '4 nodes   ·   3 rods');
        end

        function thePlotsSitSideBySideOrStacked(tc)
            app = tc.App;
            app.setLayout([900 500]);
            tc.verifyEqual(app.LayoutShape, 'wide');
            tc.verifyEqual([app.SweepPanel.Layout.Row, app.SweepPanel.Layout.Column], [1 2]);
            tc.verifyEqual(app.PlotGrid.ColumnWidth, {'1.45x', '1x'});
            tc.verifyEqual(app.FontSize, 9);                % a small plot area takes a smaller font
            app.setLayout([500 700]);
            tc.verifyEqual(app.LayoutShape, 'tall');
            tc.verifyEqual([app.SweepPanel.Layout.Row, app.SweepPanel.Layout.Column], [2 1]);
            tc.verifyEqual(app.PlotGrid.RowHeight, {'1.45x', '1x'});
            app.setLayout([900 700]);
            tc.verifyEqual(app.LayoutShape, 'wide');
            tc.verifyEqual(app.FontSize, 10);
        end

        function theToolbarButtonsAlwaysFit(tc)
            app = tc.App;
            app.setLayout([229 900]);                       % too narrow for the buttons at their own widths
            tc.verifyEqual(app.Toolbar.ColumnWidth, {'10x', '10x', '10x', '10x', '7x', '7x', 0});
            app.setLayout([900 500]);
            tc.verifyEqual(app.Toolbar.ColumnWidth, {100, 100, 100, 100, 70, 70, '1x'});
            app.setLayout();                                % the real window
            drawnow;
            inner = app.Toolbar.InnerPosition(3);
            buttons = [struct2cell(app.ToolButtons); {app.UndoButton; app.RedoButton}];
            tc.verifyNumElements(buttons, 6);
            for k = 1:numel(buttons)
                edge = buttons{k}.Position(1) + buttons{k}.Position(3);
                tc.verifyLessThanOrEqual(edge, inner + 1, buttons{k}.Text);
            end
            tc.verifyEqual(app.ToolButtons.rod.Tooltip, ...
                'Click a ringed node, then a second one or an empty spot, to join them.');
            tc.verifyEqual(app.RedoButton.Tooltip, 'Redo');
            tc.press(app.ToolButtons.delete);
            tc.verifyEqual(app.Tool, 'delete');
        end

        function theTrussPlotHasOneScale(tc)
            % The drawing is fitted to the plot's size in pixels, at start-up and after the
            % plots were rearranged.
            app = tc.App;
            drawnow;
            box = app.TrussAxes.InnerPosition(3:4);
            across = diff(app.TrussAxes.XLim) / box(1);
            down = diff(app.TrussAxes.YLim) / box(2);
            tc.verifyEqual(across, down, 'RelTol', 0.01);
            tc.verifyEqual(app.MetresPerPixel, across, 'RelTol', 0.01);

            tc.choose(app.ShowSweep, false);        % the truss plot takes the whole area
            drawnow;
            box = app.TrussAxes.InnerPosition(3:4);
            across = diff(app.TrussAxes.XLim) / box(1);
            down = diff(app.TrussAxes.YLim) / box(2);
            tc.verifyEqual(across, down, 'RelTol', 0.01);
            tc.verifyEqual(app.MetresPerPixel, across, 'RelTol', 0.01);
        end

        function aPresetChangeCanBeUndoneAndRedone(tc)
            app = tc.App;
            tc.verifyEqual(char(app.UndoButton.Enable), 'off');
            app.loadPreset('Cantilever');
            tc.verifyEqual(char(app.UndoButton.Enable), 'on');
            app.undo();
            tc.verifyEqual(app.PresetName, 'Three-rod truss (handout)');
            tc.verifySize(app.T.nodes, [4 1]);
            tc.verifyTrue(app.HandoutLive);
            tc.verifyEqual(char(app.RedoButton.Enable), 'on');
            app.redo();
            tc.verifyEqual(app.PresetName, 'Cantilever');
            tc.verifySize(app.T.nodes, [8 1]);
        end

        function oneSliderDragIsOneUndoStep(tc)
            app = tc.App;
            tc.drag(app.ESlider.Slider, 210, 300);
            tc.verifyNumElements(app.UndoStack, 1);
            tc.press(app.UndoButton);
            tc.verifyEqual(app.T.E, 210);
            tc.verifyEqual(app.ESlider.Value, 210);
            tc.press(app.RedoButton);
            tc.verifyEqual(app.T.E, 300, 'AbsTol', 5);
        end

        function undoBringsBackTheHandoutSliders(tc)
            app = tc.App;
            tc.type(app.LSlider.Field, 2);
            app.undo();
            tc.verifyEqual(app.LSlider.Value, 1);
            tc.verifyEqual(app.T.nodes(1).X, 1);
        end

        function undoWithNothingToUndoDoesNothing(tc)
            app = tc.App;
            app.undo();
            app.redo();
            tc.verifySize(app.T.nodes, [4 1]);
            tc.verifyEmpty(app.RedoStack);
        end

        function aNewChangeEmptiesTheRedoStack(tc)
            app = tc.App;
            app.loadPreset('Cantilever');
            app.undo();
            app.loadPreset('Warren bridge');
            tc.verifyEmpty(app.RedoStack);
        end

        function aTrussThatCannotBeSolvedSaysWhy(tc)
            app = tc.App;
            t = truss.handout();
            for k = 2:4
                t.nodes(k).support = 'free';
            end
            app.setTruss(t);
            p = trussui.palette();
            tc.verifyEqual(app.StatusLabel.Text, '●  No supports: pin at least one node.');
            tc.verifyEqual(app.StatusLabel.FontColor, p.hot);
            tc.verifyEqual(app.Deformed, app.Solution.coordinates);
            tc.verifyEqual(app.SummaryLabel.Text, 'No solution yet.');
            tc.verifyEqual(app.RodTable.Data(:, 2)', {'—', '—', '—'});
            tc.verifySize(app.SupportTable.Data, [0 3]);
            tc.verifyEqual(app.TrussAxes.Title.String, 'Truss (not solved)');
            tc.verifyEqual(app.PresetName, 'Custom truss');
            tc.verifyFalse(app.HandoutLive);
        end

        function aNoteAboutALooseNodeIsShownInTheStatus(tc)
            app = tc.App;
            app.setTruss(truss.addNode(truss.handout(), 2, 2));
            tc.verifyEqual(app.StatusLabel.Text, '●  Stable  Node E is not joined to any rod.');
        end

        function aRequestDuringAnUpdateIsRunByTheSameLoop(tc)
            delete(tc.App);                 % one window at a time
            tc.App = EditorProbe();
            app = tc.App;
            before = app.Count;
            app.Again = true;
            app.requestUpdate();
            tc.verifyFalse(app.Again);
            tc.verifyGreaterThanOrEqual(app.Count - before, 2);     % the noted request was run
            tc.verifyLessThanOrEqual(app.Count - before, 5);        % and the loop came to an end
            tc.verifyEqual(app.MaxDepth, 1);                        % never one refresh inside another
            tc.verifyEqual(app.Depth, 0);
        end

        function aRefreshThatFailsDoesNotBlockTheNextUpdate(tc)
            delete(tc.App);
            tc.App = EditorProbe();
            app = tc.App;
            app.Fail = true;
            tc.verifyError(@() app.requestUpdate(), 'EditorProbe:refresh');
            before = app.Count;
            app.requestUpdate();
            tc.verifyGreaterThanOrEqual(app.Count - before, 1);
            tc.verifyTrue(app.Solution.ok);
        end

        function duringADragTheViewKeysLegendAndTablesAreHeld(tc)
            delete(tc.App);
            tc.App = EditorProbe();
            app = tc.App;
            drawnow;
            xLimits = app.TrussAxes.XLim;
            yLimits = app.TrussAxes.YLim;
            data = app.RodTable.Data;
            app.Watch = true;
            app.During = @() tc.pressDeleteWhileANodeIsHeld(app);
            tc.drag(app.TrussAxes, [0 1], [0.4 1.2]);       % node A
            app.Watch = false;
            rows = app.Rows([app.Rows.dragging]);
            tc.verifyGreaterThanOrEqual(numel(rows), 2);
            for k = 1:numel(rows)
                tc.verifyTrue(rows(k).frozen);
                % The view is held still: exactly through the drag, and to within rounding of where
                % it was before (the press redraws the plot once before the node moves)
                tc.verifyEqual([rows(k).xlim, rows(k).ylim], [rows(1).xlim, rows(1).ylim]);
                tc.verifyEqual(rows(k).xlim, xLimits, 'RelTol', 1e-6);
                tc.verifyEqual(rows(k).ylim, yLimits, 'RelTol', 1e-6);
                tc.verifyFalse(rows(k).legend);             % the legend is left out
                tc.verifyEqual(rows(k).data, data);         % and the tables are not refilled
            end
            tc.verifySize(app.T.nodes, [4 1]);              % the Delete key did nothing
            tc.verifyNumElements(app.UndoStack, 1);
            tc.verifyNotEmpty(app.TrussAxes.Legend);        % after the drag: the legend is back
            tc.verifyNotEqual(app.RodTable.Data, data);     % and the tables were refilled
        end

        function aDragInterruptedByAPresetEndsCleanly(tc)
            delete(tc.App);
            tc.App = EditorProbe();
            app = tc.App;
            app.Watch = true;
            app.During = @() tc.loadAPresetDuringADrag(app);
            tc.drag(app.TrussAxes, [0 1], [0.4 1.2]);       % node A
            app.Watch = false;
            tc.verifyEmpty(app.During);                     % the preset was loaded during the drag
            tc.verifyEmpty(app.Drag);
            tc.verifyEmpty(app.FrozenView);
            bracket = truss.twoRodBracket();
            tc.verifySize(app.T.nodes, size(bracket.nodes));
            tc.verifyFalse(any(arrayfun(@(n) isempty(n.X), app.T.nodes)));
            tc.verifyEqual(app.T, bracket);
            app.requestUpdate();
            tc.verifyTrue(app.Solution.ok);
        end

        function aTypedValueConfirmedByAClickReachesItsNode(tc)
            % A value typed in the Selection card and confirmed by a click on another node
            % arrives after that click, and must still change the node it was typed for.
            delete(tc.App);
            tc.App = EditorProbe();
            app = tc.App;
            tc.assertEqual({app.SelKind, app.SelIndex}, {'node', 1});
            drawnow;                                        % let the window settle before typing
            app.XField.Value = 1.5;                         % typed for node A, not yet confirmed
            app.After = @() tc.confirmTheTypedValue(app);   % the value event waiting behind the click
            tc.click(0, -1);                                % node B
            tc.verifyEmpty(app.After);
            tc.verifyEqual([app.T.nodes(1).X, app.T.nodes(1).Y], [1.5 0]);
            tc.verifyEqual([app.T.nodes(2).X, app.T.nodes(2).Y], [0 -1]);
            tc.verifyEqual({app.SelKind, app.SelIndex}, {'node', 2});
            tc.verifyEqual(app.NodeTitle.Text, 'Node B');
            tc.verifyEqual([app.XField.Value, app.YField.Value], [0 -1]);
        end

        % ---------------------------------------------------------- selecting, and the Selection card

        function theSelectionCardStartsOnNodeA(tc)
            app = tc.App;
            p = trussui.palette();
            tc.verifyEqual(char(app.NodeGrid.Visible), 'on');
            tc.verifyEqual(char(app.RodGrid.Visible), 'off');
            tc.verifyEqual(char(app.EmptyLabel.Visible), 'off');
            tc.verifyEqual(app.NodeTitle.Text, 'Node A');
            tc.verifyEqual([app.XField.Value, app.YField.Value], [1 0]);
            tc.verifyTrue(app.SupportButtons.free.Value);
            tc.verifyFalse(app.SupportButtons.pinned.Value);
            tc.verifyEqual(app.SupportButtons.free.BackgroundColor, p.accent);
            tc.verifyEqual(app.PSlider.Value, 10);
            tc.verifyEqual(app.AlphaSlider.Value, 30);
            tc.verifyEqual(app.NodeResult.Text, {'u = +0.2416 mm  (along X)'; 'v = +0.3367 mm  (along Y)'});
        end

        function clickingANodeShowsItsSupportAndReaction(tc)
            app = tc.App;
            tc.click(0, -1);                                % node B
            tc.verifyEqual({app.SelKind, app.SelIndex}, {'node', 2});
            tc.verifyEqual(app.NodeTitle.Text, 'Node B');
            tc.verifyEqual([app.XField.Value, app.YField.Value], [0 -1]);
            tc.verifyTrue(app.SupportButtons.pinned.Value);
            tc.verifyFalse(app.SupportButtons.free.Value);
            tc.verifyEqual(app.PSlider.Value, 0);
            tc.verifyEqual(app.NodeResult.Text, {'u = +0.0000 mm  (along X)'
                'v = +0.0000 mm  (along Y)'; 'R = (-4.294, -4.294) kN'});
        end

        function clickingARodShowsItsForce(tc)
            app = tc.App;
            tc.click(0.5, -0.5);                            % the middle of rod AB
            tc.verifyEqual({app.SelKind, app.SelIndex}, {'rod', 1});
            tc.verifyEqual(char(app.RodGrid.Visible), 'on');
            tc.verifyEqual(char(app.NodeGrid.Visible), 'off');
            tc.verifyEqual(app.RodTitle.Text, 'Rod 1   A–B');
            tc.verifyEqual(app.RodResult.Text, {'length = 1.4142 m'; 'N      = +6.072 kN'
                'σ      = +60.72 MPa'; 'in tension'});
            tc.verifyEqual(app.RodTable.Selection, 1);
        end

        function clickingEmptySpaceClearsTheSelection(tc)
            app = tc.App;
            tc.click(1.4, -0.8);
            tc.verifyEqual(app.SelKind, '');
            tc.verifyEqual(char(app.EmptyLabel.Visible), 'on');
            tc.verifyEqual(char(app.NodeGrid.Visible), 'off');
            tc.verifyEmpty(app.RodTable.Selection);
        end

        function aClickOutsideTheTrussPlotIsIgnored(tc)
            app = tc.App;
            tc.press(app.SweepAxes);
            tc.verifyEqual({app.SelKind, app.SelIndex}, {'node', 1});
        end

        function clickingARowOfTheRodTableSelectsTheRod(tc)
            app = tc.App;
            tc.choose(app.RodTable, [2 1]);
            tc.verifyEqual({app.SelKind, app.SelIndex}, {'rod', 2});
            tc.verifyEqual(app.RodTitle.Text, 'Rod 2   A–C');
        end

        function aTypedPositionMovesTheNode(tc)
            app = tc.App;
            tc.type(app.XField, 1.5);
            tc.verifyEqual([app.T.nodes(1).X, app.T.nodes(1).Y], [1.5 0]);
            tc.verifyEqual(app.PresetName, 'Custom truss');
            tc.verifyFalse(app.HandoutLive);
            tc.type(app.YField, 0.25);
            tc.verifyEqual([app.T.nodes(1).X, app.T.nodes(1).Y], [1.5 0.25]);
            tc.verifyNumElements(app.UndoStack, 2);
            tc.verifyEqual({app.SelKind, app.SelIndex}, {'node', 1});
        end

        function theRowsOfTheRodTableTakeTheColourOfTheirState(tc)
            app = tc.App;
            p = trussui.palette();
            styles = app.RodTable.StyleConfigurations;
            expected = {p.tension, p.tension, p.compression};      % rods 1 and 2 pull, rod 3 pushes
            for row = 1:3
                colours = {};
                for k = 1:height(styles)
                    if styles.Target(k) == 'row' && ismember(row, styles.TargetIndex{k})
                        colours{end + 1} = styles.Style(k).FontColor; %#ok<AGROW>
                    end
                end
                tc.verifyEqual(colours, expected(row), sprintf('row %d', row));
            end
        end

        function aPositionThatIsNotANumberIsRefused(tc)
            app = tc.App;
            app.XField.Value = Inf;
            app.positionTyped();
            tc.verifyEqual([app.T.nodes(1).X, app.T.nodes(1).Y], [1 0]);
            tc.verifyEqual([app.XField.Value, app.YField.Value], [1 0]);
            tc.verifyEmpty(app.UndoStack);
            tc.verifyTrue(app.HandoutLive);
        end

        function aNodeCannotBeTypedOntoAnother(tc)
            app = tc.App;
            tc.type(app.XField, 0);                         % node C is at (0, 0)
            tc.verifyEqual(app.T.nodes(1).X, 1);
            tc.verifyEqual(app.XField.Value, 1);
            tc.verifyEmpty(app.UndoStack);
            tc.verifyEqual(app.PresetName, 'Three-rod truss (handout)');
        end

        function aSupportButtonSetsTheSupport(tc)
            app = tc.App;
            p = trussui.palette();
            tc.press(app.SupportButtons.slide_x);
            tc.verifyEqual(app.T.nodes(1).support, 'slide_x');
            tc.verifyTrue(app.SupportButtons.slide_x.Value);
            tc.verifyFalse(app.SupportButtons.free.Value);
            tc.verifyEqual(app.SupportButtons.slide_x.BackgroundColor, p.accent);
            tc.verifyEqual(app.SupportButtons.free.BackgroundColor, p.panel);
            tc.verifyEqual(app.NodeResult.Text, {'u = +0.2416 mm  (along X)'
                'v = +0.0000 mm  (along Y)'; 'R = (+0.000, -5.000) kN'});
            tc.verifyTrue(app.HandoutLive);                 % a support is not a change of shape
            tc.verifyNumElements(app.UndoStack, 1);
            tc.press(app.SupportButtons.slide_x);           % pressing the chosen support again keeps it
            tc.verifyTrue(app.SupportButtons.slide_x.Value);
            tc.verifyEqual(app.T.nodes(1).support, 'slide_x');
            tc.verifyNumElements(app.UndoStack, 1);
            app.undo();
            tc.verifyEqual(app.T.nodes(1).support, 'free');
        end

        function theLoadSlidersSetTheLoadOfTheNodeShown(tc)
            app = tc.App;
            tc.type(app.AlphaSlider.Field, 90);             % the load now pulls along Y
            tc.verifyEqual(app.T.nodes(1).load_angle, 90);
            tc.verifyEqual(app.RodTable.Data{1, 2}, '+7.071');
            tc.verifyEqual(app.RodTable.Data{3, 2}, '-7.071');
            tc.verifyEqual(app.RodTable.Data{2, 4}, '—');
            tc.type(app.PSlider.Field, 20);
            tc.verifyEqual(app.T.nodes(1).load, 20);
            tc.verifyEqual(app.RodTable.Data{1, 2}, '+14.142');
            tc.verifyNumElements(app.UndoStack, 2);
            tc.verifyTrue(app.HandoutLive);
            tc.click(0.5, 0);                               % the middle of rod AC, which carries nothing now
            tc.verifyEqual(app.RodResult.Text{4}, 'zero-force rod');
        end

        function theDeleteNodeButtonRemovesTheNodeAndItsRods(tc)
            app = tc.App;
            tc.press(app.DeleteNodeButton);
            tc.verifyEqual({app.T.nodes.name}, {'B', 'C', 'D'});
            tc.verifySize(app.T.rods, [0 2]);
            tc.verifyEqual(app.SelKind, '');
            tc.verifyEqual(app.StatusLabel.Text, '●  Add rods to build a truss.');
            tc.verifyEqual(app.PresetName, 'Custom truss');
            app.undo();
            tc.verifySize(app.T.nodes, [4 1]);
            tc.verifySize(app.T.rods, [3 2]);
        end

        function theDeleteRodButtonRemovesTheRod(tc)
            app = tc.App;
            tc.click(0.5, 0);                               % the middle of rod AC
            tc.verifyEqual({app.SelKind, app.SelIndex}, {'rod', 2});
            tc.press(app.DeleteRodButton);
            tc.verifyEqual(app.T.rods, [1 2; 1 4]);
            tc.verifySize(app.T.nodes, [4 1]);
            tc.verifyEqual(app.RodTable.Data(:, 2)', {'+9.659', '+2.588'});
            tc.verifyEqual(app.SelKind, '');
        end

        % ---------------------------------------------------------- the mouse tools

        function draggingANodeMovesItAndSnaps(tc)
            app = tc.App;
            tc.drag(app.TrussAxes, [0 1], [0.4 1.2]);       % node A: 0.2 m down and 0.4 m to the right
            tc.verifyEqual([app.T.nodes(1).X, app.T.nodes(1).Y], [1.2 0.4], 'AbsTol', 1e-9);
            tc.verifyEqual(app.PresetName, 'Custom truss');
            tc.verifyFalse(app.HandoutLive);
            tc.verifyNumElements(app.UndoStack, 1);         % the whole drag is one undo step
            tc.verifyEmpty(app.Drag);
            tc.verifyEmpty(app.FrozenView);
            tc.verifyEqual({app.SelKind, app.SelIndex}, {'node', 1});
            tc.verifyEqual(app.RodTable.Data{1, 2}, '+4.711');      % the tables are refilled on release
            tc.verifyEqual([app.XField.Value, app.YField.Value], [1.2 0.4], 'AbsTol', 1e-9);
            app.undo();
            tc.verifyEqual([app.T.nodes(1).X, app.T.nodes(1).Y], [1 0]);
            tc.verifyTrue(app.HandoutLive);
        end

        function aClickWithoutMovementIsNotADrag(tc)
            app = tc.App;
            tc.click(1, 0);
            tc.verifyEmpty(app.UndoStack);
            tc.verifyTrue(app.HandoutLive);
            tc.verifyEmpty(app.Drag);
            tc.verifyEqual([app.T.nodes(1).X, app.T.nodes(1).Y], [1 0]);
        end

        function aDraggedNodeCannotLandOnAnother(tc)
            app = tc.App;
            tc.drag(app.TrussAxes, [0 1], [0 0]);           % node A onto node C
            tc.verifyLessThan(app.T.nodes(1).X, 1);         % it went along
            tc.verifyGreaterThan(app.T.nodes(1).X, 0);      % and stopped short of C
            tc.verifyEqual(truss.nodeAt(app.T, 0, 0), 3);
            tc.verifyTrue(app.Solution.ok);
        end

        function withoutSnapANodeGoesWhereItIsDropped(tc)
            app = tc.App;
            tc.choose(app.Snap, false);
            tc.drag(app.TrussAxes, [0 1], [0.325 1.175]);
            % Half-way between grid lines: within 0.02 m of the target, so not on the 0.05 m grid
            tc.verifyEqual([app.T.nodes(1).X, app.T.nodes(1).Y], [1.175 0.325], 'AbsTol', 0.02);
        end

        function theOtherToolsDoNotDrag(tc)
            app = tc.App;
            tc.press(app.ToolButtons.node);
            tc.drag(app.TrussAxes, [0 1], [0.4 1.2]);
            tc.verifyEqual([app.T.nodes(1).X, app.T.nodes(1).Y], [1 0]);
            tc.verifySize(app.T.nodes, [4 1]);
        end

        function theNodeToolAddsANodeOnTheGrid(tc)
            app = tc.App;
            tc.press(app.ToolButtons.node);
            tc.click(0.42, 0.21);
            tc.verifySize(app.T.nodes, [5 1]);
            tc.verifyEqual([app.T.nodes(5).X, app.T.nodes(5).Y], [0.4 0.2], 'AbsTol', 1e-9);
            tc.verifyEqual(app.T.nodes(5).name, 'E');
            tc.verifyEqual({app.SelKind, app.SelIndex}, {'node', 5});
            tc.verifyEqual(app.NodeTitle.Text, 'Node E');
            tc.verifyEqual(app.PresetName, 'Custom truss');
            tc.verifyEqual(app.StatusLabel.Text, '●  Stable  Node E is not joined to any rod.');
            tc.verifyNumElements(app.UndoStack, 1);
            tc.click(0.42, 0.21);                           % a click on a node selects it and adds nothing
            tc.verifySize(app.T.nodes, [5 1]);
            tc.verifyEqual({app.SelKind, app.SelIndex}, {'node', 5});
        end

        function theRodToolJoinsTwoNodes(tc)
            app = tc.App;
            tc.press(app.ToolButtons.rod);
            tc.click(0, -1);                                % node B
            tc.verifyEqual(app.RodStart, 2);
            tc.verifyEqual({app.SelKind, app.SelIndex}, {'node', 2});
            tc.verifySize(app.T.rods, [3 2]);
            tc.click(0, 0);                                 % node C
            tc.verifyEqual(app.T.rods(4, :), [2 3]);
            tc.verifyEqual(app.RodStart, 0);
            tc.verifyEqual({app.SelKind, app.SelIndex}, {'rod', 4});
            tc.verifyEqual(app.RodTitle.Text, 'Rod 4   B–C');
            tc.verifyEqual(app.PresetName, 'Custom truss');
            tc.verifySize(app.T.nodes, [4 1]);
        end

        function theRodToolPutsANodeOnAnEmptySpot(tc)
            app = tc.App;
            tc.press(app.ToolButtons.rod);
            tc.click(1, 0);                                 % node A
            tc.click(1.4, 0.6);                             % nothing there yet
            tc.verifySize(app.T.nodes, [5 1]);
            tc.verifyEqual([app.T.nodes(5).X, app.T.nodes(5).Y], [1.4 0.6], 'AbsTol', 1e-9);
            tc.verifyEqual(app.T.rods(4, :), [1 5]);
            tc.verifyEqual({app.SelKind, app.SelIndex}, {'rod', 4});
            tc.verifyEqual(app.StatusLabel.Text, ...
                '●  Mechanism: node E can move without stretching any rod. Add a rod or a support.');
            tc.verifyNumElements(app.UndoStack, 2);         % the node, then the rod
            app.undo();
            tc.verifySize(app.T.rods, [3 2]);
            tc.verifySize(app.T.nodes, [5 1]);
        end

        function theSameRodIsNotAddedTwice(tc)
            app = tc.App;
            tc.press(app.ToolButtons.rod);
            tc.click(1, 0);                                 % node A
            tc.click(0, -1);                                % node B, already joined to A
            tc.verifySize(app.T.rods, [3 2]);
            tc.verifyEqual({app.SelKind, app.SelIndex}, {'node', 2});
            tc.verifyEqual(app.RodStart, 0);
            tc.verifyEqual(app.PresetName, 'Three-rod truss (handout)');
        end

        function aRightClickCancelsARodThatWasStarted(tc)
            app = tc.App;
            tc.press(app.ToolButtons.rod);
            tc.click(1, 0);
            tc.verifyEqual(app.RodStart, 1);
            tc.click(0.5, 0.6, 'SelectionType', 'alt');
            tc.verifyEqual(app.RodStart, 0);
            tc.verifySize(app.T.nodes, [4 1]);
            tc.verifyEqual(app.Tool, 'rod');
        end

        function theRodToolFollowsTheMouse(tc)
            app = tc.App;
            tc.press(app.ToolButtons.rod);
            tc.hover(app.TrussAxes, [-1 0]);                % over node B
            tc.verifyEqual(app.Hover, 2);
            tc.click(1, 0);                                 % start a rod from A
            tc.hover(app.TrussAxes, [0.6 0.5]);             % X = 0.5, Y = 0.6: empty
            tc.verifyEqual(app.Hover, 0);
            tc.verifyEqual(app.Cursor, [0.5 0.6], 'AbsTol', 1e-9);
            band = findobj(app.TrussAxes, 'Type', 'line', 'LineStyle', '--');
            tc.verifyNumElements(band, 1);                  % the dashed line from A to the mouse
            tc.verifyEqual([band.XData; band.YData], [0 0.6; 1 0.5], 'AbsTol', 1e-9);
        end

        function theDeleteToolRemovesWhatIsClicked(tc)
            app = tc.App;
            tc.press(app.ToolButtons.delete);
            tc.click(1.4, -0.8);                            % empty space: nothing to remove
            tc.verifyEmpty(app.UndoStack);
            tc.verifySize(app.T.nodes, [4 1]);
            tc.click(0.5, 0.5);                             % the middle of rod AD
            tc.verifyEqual(app.T.rods, [1 2; 1 3]);
            tc.verifySize(app.T.nodes, [4 1]);
            tc.click(0, 1);                                 % node D
            tc.verifyEqual({app.T.nodes.name}, {'A', 'B', 'C'});
            tc.verifyEqual(app.SelKind, '');
            tc.verifyNumElements(app.UndoStack, 2);
        end

        % ---------------------------------------------------------- the keyboard, files and Clear

        function theToolKeysSwitchTools(tc)
            app = tc.App;
            app.keyPressed('n', {});
            tc.verifyEqual(app.Tool, 'node');
            tc.verifyTrue(app.ToolButtons.node.Value);
            app.keyPressed('r', {});
            tc.verifyEqual(app.Tool, 'rod');
            app.keyPressed('x', {});
            tc.verifyEqual(app.Tool, 'delete');
            app.keyPressed('v', {});
            tc.verifyEqual(app.Tool, 'select');
            app.keyPressed('q', {});                        % not a shortcut
            tc.verifyEqual(app.Tool, 'select');
        end

        function theWindowPassesKeysOn(tc)
            app = tc.App;
            handler = app.Figure.WindowKeyPressFcn;
            handler(app.Figure, struct('Key', 'n', 'Modifier', {{}}));
            tc.verifyEqual(app.Tool, 'node');
        end

        function escapeCancelsThenClearsTheSelection(tc)
            app = tc.App;
            app.keyPressed('r', {});
            tc.click(1, 0);                                 % start a rod from A
            tc.verifyEqual(app.RodStart, 1);
            app.keyPressed('escape', {});
            tc.verifyEqual(app.Tool, 'select');
            tc.verifyEqual(app.RodStart, 0);
            tc.verifyEqual({app.SelKind, app.SelIndex}, {'node', 1});
            app.keyPressed('escape', {});
            tc.verifyEqual(app.SelKind, '');
        end

        function deleteAndBackspaceRemoveTheSelection(tc)
            app = tc.App;
            tc.click(0, -1);                                % node B
            app.keyPressed('delete', {});
            tc.verifyEqual({app.T.nodes.name}, {'A', 'C', 'D'});
            tc.verifyEqual(app.T.rods, [1 2; 1 3]);
            tc.click(0.5, 0);                               % the middle of rod AC
            app.keyPressed('backspace', {});
            tc.verifyEqual(app.T.rods, [1 3]);
            app.keyPressed('delete', {});                   % nothing is selected now
            tc.verifyNumElements(app.UndoStack, 2);
        end

        function controlAndCommandKeysUndoAndRedo(tc)
            app = tc.App;
            app.loadPreset('Cantilever');
            app.keyPressed('z', {'control'});
            tc.verifyEqual(app.PresetName, 'Three-rod truss (handout)');
            app.keyPressed('y', {'control'});
            tc.verifyEqual(app.PresetName, 'Cantilever');
            app.keyPressed('z', {'command'});
            tc.verifyEqual(app.PresetName, 'Three-rod truss (handout)');
            app.keyPressed('z', {'shift', 'command'});
            tc.verifyEqual(app.PresetName, 'Cantilever');
            app.keyPressed('z', {});                        % a plain Z does nothing
            tc.verifyEqual(app.PresetName, 'Cantilever');
        end

        function lettersTypedInABoxAreNotShortcuts(tc)
            app = tc.App;
            tc.type(app.XField, 1.5);                       % the box now has the focus
            app.keyPressed('x', {});
            tc.verifyEqual(app.Tool, 'select');
            app.keyPressed('delete', {});
            tc.verifySize(app.T.nodes, [4 1]);
            app.keyPressed('z', {'control'});               % Ctrl shortcuts still work
            tc.verifyEqual(app.T.nodes(1).X, 1);
            tc.click(0.5, -0.2);                            % a click on the plot takes the focus away
            app.keyPressed('x', {});
            tc.verifyEqual(app.Tool, 'delete');
        end

        function aSavedTrussOpensAgain(tc)
            app = tc.App;
            fixture = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            path = fullfile(fixture.Folder, 'saved.json');
            app.loadPreset('Cantilever');
            app.saveFile(path);
            tc.verifyEqual(app.CurrentFile, path);
            app.loadPreset('Warren bridge');
            tc.verifyEqual(app.CurrentFile, '');
            app.openFile(path);
            tc.verifyEqual(app.T, truss.cantilever());
            tc.verifyEqual(app.PresetName, 'Custom truss');
            tc.verifyFalse(app.HandoutLive);
            tc.verifyEqual(app.CurrentFile, path);
            tc.verifyEqual(app.SelKind, '');
            tc.verifyTrue(app.Solution.ok);
            app.undo();
            tc.verifyEqual(app.PresetName, 'Warren bridge');
        end

        function aFileSavedByThePythonAppOpensInTheEditor(tc)
            app = tc.App;
            here = fileparts(mfilename('fullpath'));
            app.openFile(fullfile(here, 'python_warren_bridge.json'));
            tc.verifySize(app.T.nodes, [9 1]);
            tc.verifySize(app.T.rods, [15 2]);
            tc.verifyTrue(app.Solution.ok);
            tc.verifySize(app.RodTable.Data, [15 4]);
        end

        function aBadFileLeavesTheTrussAloneAndSaysWhy(tc)
            app = tc.App;
            fixture = tc.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            path = fullfile(fixture.Folder, 'broken.json');
            file = fopen(path, 'w');
            fprintf(file, '{"nodes": [{"name": "A", "X": 0, "Y": 0}, {"name": "A", "X": 1, "Y": 0}]}');
            fclose(file);
            app.openFile(path);
            tc.dismissAlertDialog(app.Figure);              % errors if no alert is showing
            tc.verifySize(app.T.nodes, [4 1]);
            tc.verifyEmpty(app.UndoStack);
            tc.verifyEqual(app.PresetName, 'Three-rod truss (handout)');
            tc.verifyEqual(app.CurrentFile, '');
            app.openFile(fullfile(fixture.Folder, 'missing.json'));
            tc.dismissAlertDialog(app.Figure);
            tc.verifySize(app.T.nodes, [4 1]);
            app.saveFile(fullfile(fixture.Folder, 'no such folder', 'truss.json'));
            tc.dismissAlertDialog(app.Figure);
            tc.verifyEqual(app.CurrentFile, '');
        end

        function clearEmptiesTheTrussAndPicksTheRodTool(tc)
            app = tc.App;
            tc.type(app.ESlider.Field, 70);
            tc.press(app.ClearButton);
            tc.verifySize(app.T.nodes, [0 1]);
            tc.verifySize(app.T.rods, [0 2]);
            tc.verifyEqual(app.T.E, 70);                    % the material is kept
            tc.verifyEqual(app.Tool, 'rod');
            tc.verifyEqual(app.SelKind, '');
            tc.verifyEqual(app.PresetName, 'Custom truss');
            tc.verifyEqual(app.StatusLabel.Text, '●  Add rods to build a truss.');
            tc.verifyTrue(startsWith(app.CountLabel.Text, '0 nodes   ·   0 rods'));
            tc.verifySize(app.RodTable.Data, [0 4]);
            app.undo();
            tc.verifySize(app.T.nodes, [4 1]);
        end

        function aTrussCanBeBuiltFromNothing(tc)
            app = tc.App;
            tc.press(app.ClearButton);                      % leaves the rod tool active
            tc.click(0.2, 0.2);
            tc.click(0.6, 0.6);
            tc.verifyEqual({app.T.nodes.name}, {'A', 'B'});
            tc.verifyEqual([app.T.nodes.X; app.T.nodes.Y], [0.2 0.6; 0.2 0.6], 'AbsTol', 1e-9);
            tc.verifyEqual(app.T.rods, [1 2]);
            tc.verifyEqual(app.StatusLabel.Text, '●  No supports: pin at least one node.');
        end

        % ---------------------------------------------------------- speed

        function anUpdateOfTheBridgeTakesLessThanHalfASecond(tc)
            app = tc.App;
            app.loadPreset('Warren bridge');
            app.requestUpdate();                            % the first update after a change does more
            started = tic;
            for k = 1:10
                app.requestUpdate();
            end
            each = toc(started) / 10;
            fprintf('One update of the Warren bridge takes %.0f ms\n', each * 1e3);
            tc.verifyLessThan(each, 0.5);
        end
    end

    methods
        function click(tc, X, Y, varargin)
            % Click the truss plot at (X, Y) in m. The plot has Y across and X down.
            tc.press(tc.App.TrussAxes, [Y X], varargin{:});
        end

        function pressDeleteWhileANodeIsHeld(~, app)
            % The Delete key, pressed at every update while a node is pressed or dragged
            if ~isempty(app.Drag)
                app.keyPressed('delete', {});
            end
        end

        function loadAPresetDuringADrag(~, app)
            % Load a preset once, at the first update while a node is dragged
            if app.dragging()
                app.During = [];
                app.loadPreset('Two-rod bracket');
            end
        end

        function confirmTheTypedValue(tc, app)
            % The value event that waited behind the click on node B. An update before that
            % click (the window settling) passes it on to the next one.
            if isequal({app.SelKind, app.SelIndex}, {'node', 2})
                app.positionTyped();
            else
                app.After = @() tc.confirmTheTypedValue(app);
            end
        end
    end
end
