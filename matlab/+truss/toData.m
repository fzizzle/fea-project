function data = toData(t)
%TODATA The truss in the layout of a truss file: rods name their two nodes.
rods = cell(size(t.rods, 1), 1);
for rod = 1:size(t.rods, 1)
    rods{rod} = {t.nodes(t.rods(rod, 1)).name, t.nodes(t.rods(rod, 2)).name};
end
% num2cell keeps "nodes" a list in the file even when there is one node
data = struct('E_GPa', t.E, 'S_cm2', t.S, 'nodes', {num2cell(t.nodes)}, 'rods', {rods});
end
