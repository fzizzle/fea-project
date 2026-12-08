function [kind, index] = pick(point, shapes, rods, nodeReach, rodReach)
%PICK The node or rod under a point: kind is 'node', 'rod' or ''. Nodes win over rods.
%   point is [X Y] in m. shapes is a cell of N-by-2 coordinate arrays: the drawn (deformed)
%   shape and the true shape can both be clicked. The reaches are in m.
kind = '';
index = 0;
best = inf;
for s = 1:numel(shapes)
    points = shapes{s};
    if isempty(points)
        continue
    end
    [distance, nearest] = min(hypot(points(:, 1) - point(1), points(:, 2) - point(2)));
    if distance <= nodeReach && distance < best
        best = distance;
        kind = 'node';
        index = nearest;
    end
end
if ~isempty(kind)
    return
end
for s = 1:numel(shapes)
    points = shapes{s};
    for rod = 1:size(rods, 1)
        start = points(rods(rod, 1), :);
        along = points(rods(rod, 2), :) - start;
        share = min(max(dot(point - start, along) / max(dot(along, along), 1e-12), 0), 1);
        distance = norm(point - start - share * along);
        if distance <= rodReach && distance < best
            best = distance;
            kind = 'rod';
            index = rod;
        end
    end
end
end
