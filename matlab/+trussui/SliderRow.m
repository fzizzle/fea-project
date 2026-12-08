classdef SliderRow < handle
    %SLIDERROW A labelled slider with a box to type the value in.
    %   The row takes one cell of its parent grid: a label, the box and a unit above the slider.

    properties
        Label
        Field
        Unit
        Slider
        OnChange = @(value) []          % called with the new value while the slider moves or a value is typed
        BeforeChange = @() []           % called once before each drag, typed change or click on the track
    end

    properties (Dependent)
        Value                           % assigning shows a value without calling OnChange
    end

    properties (Access = private)
        Current                         % a uislider reports its old Value until the mouse is released
        Dragging = false
    end

    methods
        function row = SliderRow(parent, label, unit, low, high, start, decimals)
            grid = uigridlayout(parent, [2 3]);
            grid.RowHeight = {22, 24};
            grid.ColumnWidth = {'1x', 70, 34};
            grid.Padding = [0 0 0 0];
            grid.RowSpacing = 2;
            grid.ColumnSpacing = 6;
            grid.BackgroundColor = parent.BackgroundColor;
            row.Label = uilabel(grid, 'Text', label);
            row.Field = uieditfield(grid, 'numeric', 'Value', start, 'HorizontalAlignment', 'right', ...
                'ValueDisplayFormat', sprintf('%%.%df', decimals));
            row.Unit = uilabel(grid, 'Text', unit);
            row.Slider = uislider(grid, 'Limits', [low high], 'Value', start, 'MajorTicks', [], 'MinorTicks', []);
            row.Slider.Layout.Row = 2;
            row.Slider.Layout.Column = [1 3];
            row.Current = start;
            row.Slider.ValueChangingFcn = @(~, event) row.moved(event.Value);
            row.Slider.ValueChangedFcn = @(~, event) row.released(event.Value);
            row.Field.ValueChangedFcn = @(~, event) row.typed(event.Value);
        end

        function value = get.Value(row)
            value = row.Current;
        end

        function set.Value(row, value)
            row.Current = value;
            row.Field.Value = value;
            if ~row.Dragging                % leave the knob alone while the mouse holds it
                row.Slider.Value = min(max(value, row.Slider.Limits(1)), row.Slider.Limits(2));
            end
        end
    end

    methods (Access = private)
        function moved(row, value)
            if ~row.Dragging
                row.Dragging = true;
                row.BeforeChange();
            end
            row.Current = value;
            row.Field.Value = value;
            row.OnChange(value);
        end

        function released(row, value)
            if ~row.Dragging                % a click on the track, with no drag before it
                row.BeforeChange();
            end
            row.Dragging = false;
            row.Current = value;
            row.Field.Value = value;
            row.OnChange(value);
        end

        function typed(row, value)
            % A typed value is clamped to the slider's range
            value = min(max(value, row.Slider.Limits(1)), row.Slider.Limits(2));
            row.Field.Value = value;
            if value == row.Current
                return
            end
            row.BeforeChange();
            row.Current = value;
            row.Slider.Value = value;
            row.OnChange(value);
        end
    end
end
