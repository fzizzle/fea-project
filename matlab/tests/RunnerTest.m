classdef RunnerTest < matlab.unittest.TestCase
    % Checks the test setup itself: the reference files exist and can be read.
    methods (Test)
        function theReferenceHoldsTheFourPresets(tc)
            folder = fileparts(mfilename('fullpath'));
            reference = jsondecode(fileread(fullfile(folder, 'reference.json')));
            tc.verifyEqual({reference.cases.name}, ...
                {'Three-rod truss (handout)', 'Two-rod bracket', 'Warren bridge', 'Cantilever'});
            tc.verifySize(reference.cases(1).q, [8 1]);
            tc.verifySize(reference.cases(3).sweep_forces, [15 6]);
        end

        function thePythonTrussFileExists(tc)
            folder = fileparts(mfilename('fullpath'));
            tc.verifyTrue(isfile(fullfile(folder, 'python_warren_bridge.json')));
        end
    end
end
