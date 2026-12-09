function t = warrenBridge()
%WARRENBRIDGE A Warren truss on a pin and a roller, loaded on its bottom chord.
t = truss.empty();
for i = 0:4
    t = truss.addNode(t, 1, i);               % bottom chord: nodes 1 to 5
end
for i = 0:3
    t = truss.addNode(t, 0, i + 0.5);         % top chord: nodes 6 to 9
end
t.nodes(1).support = 'pinned';
t.nodes(5).support = 'slide_y';
for i = 2:4
    t.nodes(i).load = 10;
end
for i = 1:4
    t = truss.addRod(t, i, i + 1);            % bottom chord
    t = truss.addRod(t, i, 5 + i);            % diagonal up
    t = truss.addRod(t, 5 + i, i + 1);        % diagonal down
end
for i = 1:3
    t = truss.addRod(t, 5 + i, 6 + i);        % top chord
end
end
