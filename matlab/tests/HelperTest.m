classdef HelperTest < matlab.unittest.TestCase
    properties
        Points = [1 0; 0 -1; 0 0; 0 1]      % the handout truss: A, B, C, D as [X Y]
        Rods = [1 2; 1 3; 1 4]
    end

    methods (Test)
        function thePaletteGivesColoursAsNumbers(tc)
            p = trussui.palette();
            tc.verifyEqual(p.accent, [63 126 232] / 255, 'AbsTol', 1e-12);     % #3f7ee8
            tc.verifyEqual(p.panel, [1 1 1]);
            tc.verifyEqual(p.tension, p.accent);
            tc.verifyEqual(p.compression, p.hot);
            tc.verifyEqual(p.zero, p.fill);
        end

        function blendMixesTwoColours(tc)
            tc.verifyEqual(trussui.blend([0 0 0], [1 1 1], 0.25), [0.25 0.25 0.25]);
            tc.verifyEqual(trussui.blend([1 0 0], [0 0 1], 1), [0 0 1]);
        end

        function stateOfTreatsRoundingErrorAsZero(tc)
            tc.verifyEqual(trussui.stateOf(5, 10), 'tension');
            tc.verifyEqual(trussui.stateOf(-5, 10), 'compression');
            tc.verifyEqual(trussui.stateOf(1e-12, 10), 'zero');
            tc.verifyEqual(trussui.stateOf(0, 0), 'zero');
        end

        function theToolsHaveAKeyATextAShortcutAndAHint(tc)
            list = trussui.tools();
            tc.verifyEqual(list(:, 1)', {'select', 'node', 'rod', 'delete'});
            tc.verifyEqual(list(:, 2)', {'Select', 'Add node', 'Add rod', 'Delete'});
            tc.verifyEqual(list(:, 3)', {'v', 'n', 'r', 'x'});
            tc.verifyEqual(list{3, 4}, 'Click a ringed node, then a second one or an empty spot, to join them.');
        end

        function theGridStepsRunFromAMillimetreToFiveMetres(tc)
            steps = trussui.gridSteps();
            tc.verifyNumElements(steps, 12);
            tc.verifyEqual(steps([1 6 end]), [0.001 0.05 5]);
            tc.verifyTrue(issorted(steps));
        end

        function pickFindsANode(tc)
            [kind, index] = trussui.pick([0.98 0.01], {tc.Points}, tc.Rods, 0.05, 0.03);
            tc.verifyEqual({kind, index}, {'node', 1});
        end

        function pickFindsARodAwayFromItsNodes(tc)
            [kind, index] = trussui.pick([0.5 0.01], {tc.Points}, tc.Rods, 0.05, 0.03);   % beside rod 2 (A-C)
            tc.verifyEqual({kind, index}, {'rod', 2});
        end

        function nodesWinOverRods(tc)
            [kind, index] = trussui.pick([0.04 0], {tc.Points}, tc.Rods, 0.05, 0.03);     % on rod 2, close to C
            tc.verifyEqual({kind, index}, {'node', 3});
        end

        function pickFindsNothingInEmptySpace(tc)
            [kind, index] = trussui.pick([0.5 0.8], {tc.Points}, tc.Rods, 0.05, 0.03);
            tc.verifyEqual({kind, index}, {'', 0});
        end

        function pickLooksAtEveryShape(tc)
            % A node can be clicked where it is drawn (deformed) and where it really is
            moved = tc.Points + [0.2 0];
            [kind, index] = trussui.pick([1.2 0], {moved, tc.Points}, tc.Rods, 0.05, 0.03);
            tc.verifyEqual({kind, index}, {'node', 1});
            [kind, index] = trussui.pick([1 0], {moved, tc.Points}, tc.Rods, 0.05, 0.03);
            tc.verifyEqual({kind, index}, {'node', 1});
        end

        function pickCopesWithNoNodes(tc)
            [kind, index] = trussui.pick([0 0], {zeros(0, 2), zeros(0, 2)}, zeros(0, 2), 1, 1);
            tc.verifyEqual({kind, index}, {'', 0});
        end

        function theRodToolCanUseEveryNodeNotYetJoinedToTheStart(tc)
            t = truss.addNode(truss.handout(), 2, 2);                   % E, joined to nothing
            tc.verifyEqual(trussui.rodTargets(t, 'select', 0), false(5, 1));
            tc.verifyEqual(trussui.rodTargets(t, 'rod', 0), true(5, 1));
            tc.verifyEqual(trussui.rodTargets(t, 'rod', 1), [false; false; false; false; true]);   % A is joined to B, C, D
            tc.verifyEqual(trussui.rodTargets(t, 'rod', 2), [false; false; true; true; true]);     % B is joined to A
            tc.verifyEqual(trussui.rodTargets(t, 'rod', 5), [true; true; true; true; false]);      % E is joined to nothing
        end

        function theSweepTurnsTheSelectedLoadOrElseTheFirstOne(tc)
            t = truss.warrenBridge();                                   % loads on nodes 2, 3 and 4
            tc.verifyEqual(trussui.sweptNode(t, '', 0), 2);
            tc.verifyEqual(trussui.sweptNode(t, 'node', 3), 3);
            tc.verifyEqual(trussui.sweptNode(t, 'node', 1), 2);         % the selected node carries no load
            tc.verifyEqual(trussui.sweptNode(t, 'rod', 3), 2);
            for k = 2:4
                t.nodes(k).load = 0;
            end
            tc.verifyEqual(trussui.sweptNode(t, '', 0), 0);
            tc.verifyEqual(trussui.sweptNode(truss.empty(), '', 0), 0);
        end
    end
end
