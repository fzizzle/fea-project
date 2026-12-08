classdef FileTest < matlab.unittest.TestCase
    methods (Test)
        function everyPresetSurvivesSaveAndLoad(tc)
            [~, makers] = truss.presets();
            for k = 1:numel(makers)
                t = makers{k}();
                path = tc.temporaryFile();
                truss.save(t, path);
                tc.verifyEqual(truss.load(path), t);
            end
        end

        function smallTrussesSurviveSaveAndLoad(tc)
            none = truss.empty(70, 2.5);
            one = truss.addNode(none, 1, 2, 'support', 'pinned');
            two = truss.addRod(truss.addNode(one, 0.25, -3, 'load', 4, 'load_angle', 90), 1, 2);
            for t = {none, one, two}
                path = tc.temporaryFile();
                truss.save(t{1}, path);
                tc.verifyEqual(truss.load(path), t{1});
            end
        end

        function theFileKeepsItsListsForOneNode(tc)
            % jsonencode writes a 1x1 struct array as an object: the file must still hold a list
            one = truss.addNode(truss.empty(), 1, 2);
            text = jsonencode(truss.toData(one));
            tc.verifyTrue(contains(text, '"nodes":[{"name":"A"'));
            tc.verifyTrue(contains(text, '"rods":[]'));
            tc.verifyTrue(startsWith(text, '{"E_GPa":210,"S_cm2":1,"nodes":'));
        end

        function rodsAreSavedAsPairsOfNodeNames(tc)
            text = jsonencode(truss.toData(truss.twoRodBracket()));
            tc.verifyTrue(contains(text, '"rods":[["A","B"],["A","C"]]'));
        end

        function aFileSavedByThePythonAppOpens(tc)
            folder = fileparts(mfilename('fullpath'));
            t = truss.load(fullfile(folder, 'python_warren_bridge.json'));
            tc.verifyEqual(t, truss.warrenBridge());
        end

        function missingValuesTakeTheirDefaults(tc)
            data = jsondecode(['{"nodes":[{"name":"A","X":1,"Y":0,"load":5},' ...
                '{"name":"B","X":0,"Y":0,"support":"pinned"}],"rods":[["A","B"]]}']);
            t = truss.fromData(data);
            tc.verifyEqual([t.E t.S], [210 1]);
            tc.verifyEqual({t.nodes.support}, {'free', 'pinned'});
            tc.verifyEqual([t.nodes.load], [5 0]);
            tc.verifyEqual([t.nodes.load_angle], [0 0]);
            tc.verifyEqual(t.rods, [1 2]);
            tc.verifySize(t.nodes, [2 1]);
        end

        function aFileWithNoRodsGivesATrussWithNoRods(tc)
            t = truss.fromData(jsondecode('{"nodes":[{"name":"A","X":1,"Y":0}]}'));
            tc.verifySize(t.rods, [0 2]);
            tc.verifyEqual(t.nodes.name, 'A');
        end

        function badFilesAreRefusedWithTheReason(tc)
            same = '{"nodes":[{"name":"A","X":1,"Y":0},{"name":"A","X":0,"Y":0}]}';
            glued = '{"nodes":[{"name":"A","X":1,"Y":0,"support":"glued"}]}';
            lost = '{"nodes":[{"name":"A","X":1,"Y":0},{"name":"B","X":0,"Y":0}],"rods":[["A","Z"]]}';
            bare = '[1, 2, 3]';
            tc.verifyEqual(tc.refusal(same), 'two nodes have the same name');
            tc.verifyEqual(tc.refusal(glued), 'node A: unknown support ''glued''');
            tc.verifyEqual(tc.refusal(lost), 'rod A-Z names a node that does not exist');
            tc.verifyEqual(tc.refusal(bare), 'the file does not hold a truss');
        end
    end

    methods
        function path = temporaryFile(tc)
            path = [tempname '.json'];
            tc.addTeardown(@() delete(path));
        end

        function message = refusal(~, text)
            % The message of the truss:badFile error that fromData raises for this JSON text
            message = '(no error)';
            try
                truss.fromData(jsondecode(text));
            catch problem
                if strcmp(problem.identifier, 'truss:badFile')
                    message = problem.message;
                else
                    message = ['(wrong error) ' problem.message];
                end
            end
        end
    end
end
