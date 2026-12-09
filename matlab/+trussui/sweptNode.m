function node = sweptNode(t, selKind, selIndex)
%SWEPTNODE The loaded node whose load direction the sweep plot turns, or 0 if no node is loaded.
%   The selected node if it carries a load, otherwise the first loaded node.
node = 0;
if strcmp(selKind, 'node') && selIndex >= 1 && selIndex <= numel(t.nodes) && t.nodes(selIndex).load > 0
    node = selIndex;
    return
end
loaded = find([t.nodes.load] > 0, 1);
if ~isempty(loaded)
    node = loaded;
end
end
