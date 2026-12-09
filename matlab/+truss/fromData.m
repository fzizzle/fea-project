function t = fromData(data)
%FROMDATA A truss from the decoded contents of a truss file. Missing values take their defaults.
%   A value of the wrong type is refused here, so that a truss that cannot be solved never loads.
if ~isstruct(data) || ~isscalar(data) || ~isfield(data, 'nodes')
    error('truss:badFile', 'the file does not hold a truss');
end
E = 210;
S = 1;
if isfield(data, 'E_GPa'), E = data.E_GPa; end
if isfield(data, 'S_cm2'), S = data.S_cm2; end
if ~isNumber(E) || E <= 0
    error('truss:badFile', 'E_GPa is not a positive number');
end
if ~isNumber(S) || S <= 0
    error('truss:badFile', 'S_cm2 is not a positive number');
end
t = truss.empty(double(E), double(S));

nodes = data.nodes;
if isstruct(nodes)
    nodes = num2cell(nodes);          % one node, or nodes that all have the same fields
elseif isempty(nodes)
    nodes = {};
elseif ~iscell(nodes)
    error('truss:badFile', 'the file does not hold a truss');
end
for k = 1:numel(nodes)
    item = nodes{k};
    if ~isstruct(item) || ~isscalar(item)
        error('truss:badFile', 'node %d is not a node', k);
    end
    if ~isfield(item, 'name') || ~isText(item.name)
        error('truss:badFile', 'node %d: the name is not text', k);
    end
    for field = {'X', 'Y', 'load', 'load_angle'}
        required = any(strcmp(field{1}, {'X', 'Y'}));
        if (required && ~isfield(item, field{1})) || ...
                (isfield(item, field{1}) && ~isNumber(item.(field{1})))
            error('truss:badFile', 'node %s: %s is not a number', item.name, field{1});
        end
    end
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
if isfield(data, 'rods') && ~isempty(data.rods)
    rods = data.rods;                 % an empty list decodes to [], which is not a cell
    if ~iscell(rods)
        error('truss:badFile', 'the rods are not pairs of node names');
    end
end
for k = 1:numel(rods)
    pair = rods{k};
    if ~iscell(pair) || numel(pair) ~= 2 || ~isText(pair{1}) || ~isText(pair{2})
        error('truss:badFile', 'rod %d is not a pair of node names', k);
    end
    a = find(strcmp(names, pair{1}), 1);
    b = find(strcmp(names, pair{2}), 1);
    if isempty(a) || isempty(b)
        error('truss:badFile', 'rod %s-%s names a node that does not exist', pair{1}, pair{2});
    end
    t = truss.addRod(t, a, b);
end
end

function yes = isNumber(value)
% A finite real number, one value
yes = isnumeric(value) && isscalar(value) && isreal(value) && isfinite(value);
end

function yes = isText(value)
% A name: text that is not empty
yes = ischar(value) && isrow(value);
end
