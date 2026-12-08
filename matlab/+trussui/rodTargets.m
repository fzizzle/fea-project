function targets = rodTargets(t, tool, rodStart)
%RODTARGETS The nodes a click with the rod tool can use, as an N-by-1 logical.
%   Any node to start from, then every node that is not already joined to the starting node.
targets = false(numel(t.nodes), 1);
if ~strcmp(tool, 'rod')
    return
end
targets(:) = true;
if rodStart == 0
    return
end
joined = t.rods(any(t.rods == rodStart, 2), :);
targets(joined(:)) = false;
targets(rodStart) = false;
end
