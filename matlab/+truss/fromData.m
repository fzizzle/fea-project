function t = fromData(data)
%FROMDATA A truss from the decoded contents of a truss file. Missing values take their defaults.
if ~isstruct(data) || ~isscalar(data) || ~isfield(data, 'nodes')
    error('truss:badFile', 'the file does not hold a truss');
end
E = 210;
S = 1;
if isfield(data, 'E_GPa'), E = double(data.E_GPa); end
if isfield(data, 'S_cm2'), S = double(data.S_cm2); end
t = truss.empty(E, S);

nodes = data.nodes;
if isstruct(nodes)
    nodes = num2cell(nodes);          % one node, or nodes that all have the same fields
end
for k = 1:numel(nodes)
    item = nodes{k};
    n = truss.node(item.name, item.X, item.Y);
    if isfield(item, 'support'), n.support = item.support; end
    if isfield(item, 'load'), n.load = double(item.load); end
    if isfield(item, 'load_angle'), n.load_angle = double(item.load_angle); end
    if ~any(strcmp(n.support, truss.supportKinds()))
        error('truss:badFile', 'node %s: unknown support ''%s''', n.name, n.support);
    end
    t.nodes(end + 1, 1) = n;
end
names = {t.nodes.name};
if numel(unique(names)) ~= numel(names)
    error('truss:badFile', 'two nodes have the same name');
end

rods = {};
if isfield(data, 'rods') && iscell(data.rods)
    rods = data.rods;                 % an empty list decodes to [], which is not a cell
end
for k = 1:numel(rods)
    pair = rods{k};
    a = find(strcmp(names, pair{1}), 1);
    b = find(strcmp(names, pair{2}), 1);
    if isempty(a) || isempty(b)
        error('truss:badFile', 'rod %s-%s names a node that does not exist', pair{1}, pair{2});
    end
    t = truss.addRod(t, a, b);
end
end
