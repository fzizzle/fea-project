function [t, rod] = addRod(t, a, b)
%ADDROD Join nodes a and b. rod is the new rod's number, or 0 if the rod is not allowed.
rod = 0;
if a == b
    return
end
if any(all(t.rods == [a b], 2) | all(t.rods == [b a], 2))
    return
end
t.rods(end + 1, :) = [a b];
rod = size(t.rods, 1);
end
