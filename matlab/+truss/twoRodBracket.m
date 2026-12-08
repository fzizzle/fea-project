function t = twoRodBracket()
%TWORODBRACKET A loaded node held by two rods.
t = truss.empty();
t.nodes = [truss.node('A', 1, 1, 'free', 10)
           truss.node('B', 0, 0, 'pinned')
           truss.node('C', 1, 0, 'pinned')];
t.rods = [1 2; 1 3];
end
