classdef SliderRowTest < matlab.uitest.TestCase
    properties
        Window
        Row
    end

    methods (TestMethodSetup)
        function makeRow(tc)
            tc.Window = uifigure('Position', [100 100 360 120]);
            tc.addTeardown(@() delete(tc.Window));
            grid = uigridlayout(tc.Window, [1 1]);
            tc.Row = trussui.SliderRow(grid, 'E   Young''s modulus', 'GPa', 10, 400, 210, 0);
            setappdata(tc.Window, 'changes', []);
            setappdata(tc.Window, 'befores', 0);
            window = tc.Window;
            tc.Row.OnChange = @(value) setappdata(window, 'changes', [getappdata(window, 'changes'), value]);
            tc.Row.BeforeChange = @() setappdata(window, 'befores', getappdata(window, 'befores') + 1);
            drawnow;
        end
    end

    methods (Test)
        function itStartsAtItsStartingValue(tc)
            tc.verifyEqual(tc.Row.Value, 210);
            tc.verifyEqual(tc.Row.Field.Value, 210);
            tc.verifyEqual(tc.Row.Slider.Limits, [10 400]);
            tc.verifyEqual(tc.Row.Field.ValueDisplayFormat, '%.0f');
        end

        function aDragReportsEveryMoveButAsksForOneUndoStep(tc)
            tc.drag(tc.Row.Slider, 210, 300);
            changes = getappdata(tc.Window, 'changes');
            tc.verifyGreaterThan(numel(changes), 1);
            tc.verifyEqual(changes(end), 300, 'AbsTol', 5);
            tc.verifyEqual(getappdata(tc.Window, 'befores'), 1);
            tc.verifyEqual(tc.Row.Value, changes(end));
            tc.verifyEqual(tc.Row.Field.Value, changes(end));
        end

        function theValueCanBeReadDuringADrag(tc)
            window = tc.Window;
            row = tc.Row;
            setappdata(window, 'reads', zeros(0, 3));
            row.OnChange = @(value) setappdata(window, 'reads', ...
                [getappdata(window, 'reads'); value, row.Value, row.Field.Value]);
            tc.drag(tc.Row.Slider, 210, 300);
            reads = getappdata(window, 'reads');
            tc.verifyGreaterThan(size(reads, 1), 1);
            tc.verifyEqual(reads(:, 2), reads(:, 1));
            tc.verifyEqual(reads(:, 3), reads(:, 1));
        end

        function aDragThatComesBackEndsWithoutARelease(tc)
            start = tc.Row.Slider.Value;
            fcn = tc.Row.Slider.ValueChangingFcn;
            fcn(tc.Row.Slider, struct('Value', 300));
            fcn(tc.Row.Slider, struct('Value', start));
            tc.verifyEqual(getappdata(tc.Window, 'befores'), 1);
            tc.verifyEqual(tc.Row.Value, start);
            tc.Row.Value = 250;
            tc.verifyEqual(tc.Row.Slider.Value, 250);
            tc.drag(tc.Row.Slider, tc.Row.Value, 100);
            tc.verifyEqual(getappdata(tc.Window, 'befores'), 2);
        end

        function twoDragsAreTwoUndoSteps(tc)
            tc.drag(tc.Row.Slider, 210, 300);
            tc.drag(tc.Row.Slider, tc.Row.Value, 100);
            tc.verifyEqual(getappdata(tc.Window, 'befores'), 2);
        end

        function aTypedValueMovesTheSlider(tc)
            tc.type(tc.Row.Field, 120);
            tc.verifyEqual(tc.Row.Value, 120);
            tc.verifyEqual(tc.Row.Slider.Value, 120);
            tc.verifyEqual(getappdata(tc.Window, 'changes'), 120);
            tc.verifyEqual(getappdata(tc.Window, 'befores'), 1);
        end

        function aTypedValueIsClampedToTheRange(tc)
            tc.type(tc.Row.Field, 1000);
            tc.verifyEqual(tc.Row.Value, 400);
            tc.verifyEqual(tc.Row.Field.Value, 400);
            tc.type(tc.Row.Field, -5);
            tc.verifyEqual(tc.Row.Value, 10);
        end

        function typingTheSameValueChangesNothing(tc)
            tc.type(tc.Row.Field, 210);
            tc.verifyEmpty(getappdata(tc.Window, 'changes'));
            tc.verifyEqual(getappdata(tc.Window, 'befores'), 0);
        end

        function assigningAValueIsSilent(tc)
            tc.Row.Value = 50;
            tc.verifyEqual(tc.Row.Value, 50);
            tc.verifyEqual(tc.Row.Slider.Value, 50);
            tc.verifyEqual(tc.Row.Field.Value, 50);
            tc.verifyEmpty(getappdata(tc.Window, 'changes'));
            tc.verifyEqual(getappdata(tc.Window, 'befores'), 0);
        end

        function anAssignedValueOutsideTheRangeIsKept(tc)
            % A truss file can hold E = 500 GPa: the box shows it and the slider stops at its end
            tc.Row.Value = 500;
            tc.verifyEqual(tc.Row.Value, 500);
            tc.verifyEqual(tc.Row.Field.Value, 500);
            tc.verifyEqual(tc.Row.Slider.Value, 400);
        end
    end
end
