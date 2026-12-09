function t = removeNode(t, node)
%REMOVENODE Remove a node and every rod attached to it. Later nodes move down one number.
t.nodes(node, :) = [];        % deleting a row keeps the list N-by-1, also when it becomes empty
t.rods = t.rods(~any(t.rods == node, 2), :);
t.rods = t.rods - (t.rods > node);
end
