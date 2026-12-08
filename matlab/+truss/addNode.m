function [t, index] = addNode(t, X, Y, varargin)
%ADDNODE Add a node at (X, Y). Optional pairs: 'support', 'load', 'load_angle'.
n = truss.node(truss.nextName(t), X, Y);
for k = 1:2:numel(varargin)
    n.(varargin{k}) = varargin{k + 1};
end
t.nodes(end + 1, 1) = n;
index = numel(t.nodes);
end
