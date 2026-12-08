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
    end

    methods
        function click(tc, X, Y, varargin)
            % Click the truss plot at (X, Y) in m. The plot has Y across and X down.
            tc.press(tc.App.TrussAxes, [Y X], varargin{:});
        end
    end
end
