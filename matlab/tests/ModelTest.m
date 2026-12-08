classdef ModelTest < matlab.unittest.TestCase
    methods (Test)
        function anEmptyTrussHasNoNodesOrRods(tc)
            t = truss.empty();
            tc.verifySize(t.nodes, [0 1]);
            tc.verifySize(t.rods, [0 2]);
            tc.verifyEqual([t.E t.S], [210 1]);
            tc.verifyEqual(fieldnames(t.nodes)', {'name', 'X', 'Y', 'support', 'load', 'load_angle'});
        end

        function nodesAreNamedInOrder(tc)
            t = truss.empty();
            [t, first] = truss.addNode(t, 1, 0);
            [t, second] = truss.addNode(t, 0, 0, 'support', 'pinned', 'load', 5);
            tc.verifyEqual([first second], [1 2]);
            tc.verifyEqual({t.nodes.name}, {'A', 'B'});
            tc.verifyEqual(t.nodes(2).support, 'pinned');
            tc.verifyEqual(t.nodes(2).load, 5);
            tc.verifyEqual(t.nodes(1).support, 'free');
            tc.verifySize(t.nodes, [2 1]);
        end

        function namesGoOnAfterZ(tc)
            t = truss.empty();
            for k = 1:27
                t = truss.addNode(t, k, 0);
            end
            tc.verifyEqual(t.nodes(26).name, 'Z');
            tc.verifyEqual(t.nodes(27).name, 'N27');
        end

        function aFreedLetterIsUsedAgain(tc)
            t = truss.removeNode(truss.handout(), 2);       % B goes
            tc.verifyEqual(truss.nextName(t), 'B');
        end

        function nodeAtFindsANodeOrGivesZero(tc)
            t = truss.handout();
            tc.verifyEqual(truss.nodeAt(t, 1, 0), 1);
            tc.verifyEqual(truss.nodeAt(t, 0.5, 0.5), 0);
            tc.verifyEqual(truss.nodeAt(truss.empty(), 0, 0), 0);
        end

        function aRodIsRefusedWhenItRepeatsOrJoinsANodeToItself(tc)
            t = truss.handout();
            [~, again] = truss.addRod(t, 1, 2);
            [~, reversed] = truss.addRod(t, 2, 1);
            [~, same] = truss.addRod(t, 3, 3);
            tc.verifyEqual([again reversed same], [0 0 0]);
            [t, added] = truss.addRod(t, 2, 3);
            tc.verifyEqual(added, 4);
            tc.verifyEqual(t.rods(4, :), [2 3]);
        end

        function removingARodKeepsTheOthers(tc)
            t = truss.removeRod(truss.handout(), 2);
            tc.verifyEqual(t.rods, [1 2; 1 4]);
        end

        function removingANodeRemovesItsRodsAndRenumbers(tc)
            t = truss.addRod(truss.handout(), 3, 4);        % rods: A-B, A-C, A-D, C-D
            t = truss.removeNode(t, 2);                     % B goes: C and D become nodes 2 and 3
            tc.verifyEqual({t.nodes.name}, {'A', 'C', 'D'});
            tc.verifyEqual(t.rods, [1 2; 1 3; 2 3]);
            tc.verifySize(t.nodes, [3 1]);
        end

        function removingTheLastNodeLeavesAnEmptyTruss(tc)
            t = truss.addNode(truss.empty(), 0, 0);
            t = truss.removeNode(t, 1);
            tc.verifySize(t.nodes, [0 1]);
            tc.verifySize(t.rods, [0 2]);
        end

        function supportsSayWhichDirectionsAreFixed(tc)
            tc.verifyEqual(truss.supports('free'), [false false]);
            tc.verifyEqual(truss.supports('pinned'), [true true]);
            tc.verifyEqual(truss.supports('slide_y'), [true false]);
            tc.verifyEqual(truss.supports('slide_x'), [false true]);
            tc.verifyError(@() truss.supports('glued'), 'truss:unknownSupport');
            tc.verifyEqual(truss.supportKinds(), {'free', 'pinned', 'slide_y', 'slide_x'});
        end

        function theHandoutTrussFollowsLAndTheta(tc)
            t = truss.handout(2, 30);
            tc.verifyEqual([t.nodes.X], [2 0 0 0]);
            tc.verifyEqual([t.nodes.Y], [0 -2 * tand(30) 0 2 * tand(30)], 'AbsTol', 1e-12);
            tc.verifyEqual(t.rods, [1 2; 1 3; 1 4]);
            tc.verifyEqual([t.nodes(1).load t.nodes(1).load_angle], [10 30]);
        end

        function thePresetsAreThePythonOnes(tc)
            folder = fileparts(mfilename('fullpath'));
            reference = jsondecode(fileread(fullfile(folder, 'reference.json')));
            [names, makers] = truss.presets();
            tc.verifyEqual(names, {reference.cases.name});
            for k = 1:numel(names)
                t = makers{k}();
                expected = reference.cases(k).truss;
                nodeNames = {t.nodes.name};
                tc.verifyEqual(nodeNames, {expected.nodes.name});
                tc.verifyEqual([t.nodes.X; t.nodes.Y], [expected.nodes.X; expected.nodes.Y], 'AbsTol', 1e-12);
                tc.verifyEqual({t.nodes.support}, {expected.nodes.support});
                tc.verifyEqual([t.nodes.load; t.nodes.load_angle], [expected.nodes.load; expected.nodes.load_angle]);
                tc.verifyEqual(nodeNames(t.rods), [expected.rods{:}]');    % each rod as its two node names
                tc.verifyEqual([t.E t.S], [expected.E_GPa expected.S_cm2]);
            end
        end
    end
end
