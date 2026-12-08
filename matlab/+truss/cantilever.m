function t = cantilever()
%CANTILEVER Three braced bays fixed at two pins, loaded at the far end.
t = truss.empty();
t = truss.addNode(t, 0, 0, 'support', 'pinned');
t = truss.addNode(t, 1, 0, 'support', 'pinned');
for i = 1:3
    t = truss.addNode(t, 0, i);
    t = truss.addNode(t, 1, i);
end
t.nodes(8).load = 5;
for i = 0:2
    top = 2 * i + 1;
    bottom = 2 * i + 2;
    t = truss.addRod(t, top, top + 2);
    t = truss.addRod(t, bottom, bottom + 2);
    t = truss.addRod(t, top + 2, bottom + 2);
    t = truss.addRod(t, top, bottom + 2);
end
end
