classdef EditorProbe < TrussEditor
    % A TrussEditor that counts its refreshes and can disturb one, for EditorTest.

    properties
        Count = 0               % refreshes started
        Depth = 0               % refreshes running at this moment
        MaxDepth = 0            % the most that ever ran at once
        Again = false           % the next refresh asks for another update while it runs
        Fail = false            % the next refresh throws
        After = []              % called once after the next refresh, as an event waiting behind it would be
        Watch = false           % log each refresh in Rows, calling During first
        During = []             % called at the start of each refresh while Watch is on
        Rows = struct('dragging', {}, 'frozen', {}, 'xlim', {}, 'ylim', {}, 'legend', {}, 'data', {})
    end

    methods
        function app = EditorProbe()
            app@TrussEditor();
        end

        function refresh(app)
            app.Count = app.Count + 1;
            app.Depth = app.Depth + 1;
            app.MaxDepth = max(app.MaxDepth, app.Depth);
            done = onCleanup(@() app.leave());
            if app.Fail
                app.Fail = false;
                error('EditorProbe:refresh', 'A refresh that fails, for the test.');
            end
            if app.Again
                app.Again = false;
                app.requestUpdate();        % as an event during the update would
            end
            if app.Watch && ~isempty(app.During)
                hook = app.During;
                hook();
            end
            refresh@TrussEditor(app);
            if app.Watch
                row.dragging = app.dragging();
                row.frozen = ~isempty(app.FrozenView);
                row.xlim = app.TrussAxes.XLim;
                row.ylim = app.TrussAxes.YLim;
                row.legend = ~isempty(app.TrussAxes.Legend);
                row.data = app.RodTable.Data;
                app.Rows(end + 1) = row;
            end
            if ~isempty(app.After)
                hook = app.After;
                app.After = [];
                hook();
            end
        end

        function leave(app)
            if isvalid(app)
                app.Depth = app.Depth - 1;
            end
        end
    end
end
