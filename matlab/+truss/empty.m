function t = empty(E, S)
%EMPTY A truss with no nodes and no rods. E in GPa and S in cm², shared by all rods.
if nargin < 1, E = 210; end
if nargin < 2, S = 1; end
t = struct('nodes', repmat(truss.node('', 0, 0), 0, 1), 'rods', zeros(0, 2), 'E', E, 'S', S);
end
