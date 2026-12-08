function index = nodeAt(t, X, Y, tolerance)
%NODEAT Number of the node at (X, Y), or 0 if there is none.
if nargin < 4, tolerance = 1e-9; end
index = 0;
for k = 1:numel(t.nodes)
    if abs(t.nodes(k).X - X) <= tolerance && abs(t.nodes(k).Y - Y) <= tolerance
        index = k;
        return
    end
end
end
