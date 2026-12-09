function list = tools()
%TOOLS The editing tools: key, button text, shortcut, hint.
list = {
    'select', 'Select',   'v', 'Click a node or a rod to edit it. Drag a node to move it.'
    'node',   'Add node', 'n', 'Click anywhere to add a node.'
    'rod',    'Add rod',  'r', 'Click a ringed node, then a second one or an empty spot, to join them.'
    'delete', 'Delete',   'x', 'Click a node or a rod to remove it.'};
end
