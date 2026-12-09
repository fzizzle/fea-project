classdef SolverTest < matlab.unittest.TestCase
    properties
        Reference
    end

    properties (TestParameter)
        preset = struct('handout', 1, 'bracket', 2, 'bridge', 3, 'cantilever', 4);
    end

    methods (TestClassSetup)
        function readReference(tc)
            folder = fileparts(mfilename('fullpath'));
            tc.Reference = jsondecode(fileread(fullfile(folder, 'reference.json')));
        end
    end

    methods (Test)
        function aPresetGivesThePythonSolution(tc, preset)
            [~, makers] = truss.presets();
            expected = tc.Reference.cases(preset);
            solution = truss.solve(makers{preset}());
            tc.verifyTrue(solution.ok);
            tc.verifyEqual(solution.message, '');
            tc.verifyEqual(solution.lengths, expected.lengths, 'RelTol', 1e-12);
            tc.verifyEqual(solution.q, expected.q, 'RelTol', 1e-9, 'AbsTol', 1e-15);
            tc.verifyEqual(solution.R, expected.R, 'RelTol', 1e-9, 'AbsTol', 1e-6);
            tc.verifyEqual(solution.forces, expected.forces, 'RelTol', 1e-9, 'AbsTol', 1e-6);
            tc.verifyEqual(solution.stresses, expected.stresses, 'RelTol', 1e-9, 'AbsTol', 1e-2);
        end

        function theReactionsBalanceTheLoads(tc, preset)
            [~, makers] = truss.presets();
            t = makers{preset}();
            solution = truss.solve(t);
            total = solution.R + truss.loadVector(t);
            tc.verifyEqual(sum(total(1:2:end)), 0, 'AbsTol', 1e-6);
            tc.verifyEqual(sum(total(2:2:end)), 0, 'AbsTol', 1e-6);
        end

        function theHandoutTrussGivesTheReportValues(tc)
            solution = truss.solve(truss.handout());
            tc.verifyEqual(solution.forces / 1e3, [6.0721; 5.0731; -0.9990], 'AbsTol', 5e-4);
            tc.verifyEqual(solution.q(1:2) * 1e3, [0.242; 0.337], 'AbsTol', 5e-4);
            tc.verifyEqual(solution.stresses / 1e6, [60.72; 50.73; -9.99], 'AbsTol', 5e-3);
            tc.verifyEqual(solution.freeDofs, [1 2]);
            tc.verifySize(solution.K, [8 8]);
        end

        function supportedDirectionsDoNotMove(tc)
            solution = truss.solve(truss.warrenBridge());
            tc.verifyEqual(solution.q([1 2]), [0; 0]);       % node 1 is pinned
            tc.verifyEqual(solution.q(9), 0);                % node 5 slides along Y: its X is fixed
            tc.verifyNotEqual(solution.q(10), 0);
            tc.verifyEqual(solution.R(10), 0);               % and it has no reaction along Y
        end

        function theLoadVectorTurnsALoadIntoItsTwoParts(tc)
            t = truss.handout(1, 45, 210, 1, 10, 30);
            F = truss.loadVector(t);
            tc.verifyEqual(F(1:2), 1e4 * [cosd(30); sind(30)], 'RelTol', 1e-12);
            tc.verifyEqual(F(3:8), zeros(6, 1));
            tc.verifyEqual(truss.loadVector(t, 1), zeros(8, 1));
        end

        function aTrussWithNoRodsAsksForRods(tc)
            t = truss.addNode(truss.empty(), 0, 0, 'support', 'pinned');
            solution = truss.solve(t);
            tc.verifyFalse(solution.ok);
            tc.verifyEqual(solution.message, 'Add rods to build a truss.');
            tc.verifyEqual(solution.coordinates, [0 0]);
            tc.verifySize(solution.forces, [0 1]);
        end

        function anEmptyTrussIsNotSolved(tc)
            solution = truss.solve(truss.empty());
            tc.verifyFalse(solution.ok);
            tc.verifySize(solution.coordinates, [0 2]);
            tc.verifySize(solution.q, [0 1]);
        end

        function joinedNodesAtOnePointAreReported(tc)
            t = truss.handout();
            t.nodes(1).X = 0;                                % A now sits on C
            solution = truss.solve(t);
            tc.verifyFalse(solution.ok);
            tc.verifyEqual(solution.message, 'Two joined nodes sit at the same point.');
        end

        function aTrussWithNoSupportAsksForOne(tc)
            t = truss.handout();
            for k = 2:4
                t.nodes(k).support = 'free';
            end
            solution = truss.solve(t);
            tc.verifyFalse(solution.ok);
            tc.verifyEqual(solution.message, 'No supports: pin at least one node.');
        end

        function aMechanismNamesTheLooseNode(tc)
            t = truss.addNode(truss.empty(), 0, 0, 'support', 'pinned');    % A
            t = truss.addNode(t, 1, 0, 'load', 1);                          % B hangs on one rod: it can swing
            t = truss.addRod(t, 1, 2);
            solution = truss.solve(t);
            tc.verifyFalse(solution.ok);
            tc.verifyEqual(solution.message, ...
                'Mechanism: node B can move without stretching any rod. Add a rod or a support.');
            tc.verifyEqual(solution.q, zeros(4, 1));
        end

        function aNodeJoinedToNoRodIsLeftOutAndNoted(tc)
            t = truss.addNode(truss.handout(), 2, 2, 'load', 3);    % E carries a load but hangs on nothing
            solution = truss.solve(t);
            plain = truss.solve(truss.handout());
            tc.verifyTrue(solution.ok);
            tc.verifyEqual(solution.notes, {'Node E is not joined to any rod.'});
            tc.verifyEqual(solution.q(9:10), [0; 0]);
            tc.verifyEqual(solution.R(9:10), [0; 0]);
            tc.verifyEqual(solution.forces, plain.forces, 'RelTol', 1e-12);
        end

        function theSweepMatchesPython(tc, preset)
            [~, makers] = truss.presets();
            expected = tc.Reference.cases(preset);
            t = makers{preset}();
            forces = truss.forcesAgainstLoadAngle(t, truss.solve(t), expected.sweep_node, ...
                deg2rad(expected.sweep_degrees));
            tc.verifyEqual(forces, expected.sweep_forces, 'RelTol', 1e-9, 'AbsTol', 1e-6);
        end

        function theSweepMatchesADirectSolveAtEveryAngle(tc)
            t = truss.warrenBridge();
            node = 3;
            degrees = 0:15:345;
            forces = truss.forcesAgainstLoadAngle(t, truss.solve(t), node, deg2rad(degrees));
            tc.verifySize(forces, [15 24]);
            for i = 1:numel(degrees)
                turned = t;
                turned.nodes(node).load_angle = degrees(i);
                direct = truss.solve(turned);
                tc.verifyEqual(forces(:, i), direct.forces, 'RelTol', 1e-9, 'AbsTol', 1e-6);
            end
        end
    end
end
