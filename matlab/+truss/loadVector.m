function F = loadVector(t, skipNode)
%LOADVECTOR The loads on the nodes as a vector in N. The node skipNode is left out.
if nargin < 2, skipNode = 0; end
F = zeros(2 * numel(t.nodes), 1);
for k = 1:numel(t.nodes)
    if k ~= skipNode
        n = t.nodes(k);
        F(2 * k - 1) = n.load * 1e3 * cosd(n.load_angle);
        F(2 * k)     = n.load * 1e3 * sind(n.load_angle);
    end
end
end
