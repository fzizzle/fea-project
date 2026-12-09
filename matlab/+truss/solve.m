function solution = solve(t)
%SOLVE Solve a truss by the direct stiffness method. Results are in SI units.
%   The steps are those of truss_fea_simple.ipynb: rod lengths and angles, element matrices,
%   assembly, supports, solution, reactions and rod forces.
numberOfNodes = numel(t.nodes);
numberOfRods = size(t.rods, 1);
EA = t.E * 1e9 * t.S * 1e-4;
coordinates = zeros(numberOfNodes, 2);
for k = 1:numberOfNodes
    coordinates(k, :) = [t.nodes(k).X, t.nodes(k).Y];
end

% Lengths and angles
lengths = zeros(numberOfRods, 1);
angles = zeros(numberOfRods, 1);
for rod = 1:numberOfRods
    d = coordinates(t.rods(rod, 2), :) - coordinates(t.rods(rod, 1), :);
    lengths(rod) = hypot(d(1), d(2));
    angles(rod) = atan2(d(2), d(1));
end

% Assembly
K = zeros(2 * numberOfNodes);
for rod = 1:numberOfRods
    if lengths(rod) > 0
        a = t.rods(rod, 1);
        b = t.rods(rod, 2);
        dofs = [2*a - 1, 2*a, 2*b - 1, 2*b];
        K(dofs, dofs) = K(dofs, dofs) + truss.rodStiffnessMatrix(EA, lengths(rod), angles(rod));
    end
end

% Supports. A node with no rod carries nothing, so it is left out of the solution.
connected = false(numberOfNodes, 1);
connected(t.rods(:)) = true;
notes = {};
freeDofs = zeros(1, 0);
supported = false;
for k = 1:numberOfNodes
    if ~connected(k)
        notes{end + 1} = sprintf('Node %s is not joined to any rod.', t.nodes(k).name); %#ok<AGROW>
        continue
    end
    fixed = truss.supports(t.nodes(k).support);
    supported = supported || any(fixed);
    dofs = [2*k - 1, 2*k];
    freeDofs = [freeDofs, dofs(~fixed)]; %#ok<AGROW>
end

F = truss.loadVector(t);
q = zeros(2 * numberOfNodes, 1);
solution = struct('coordinates', coordinates, 'lengths', lengths, 'angles', angles, 'K', K, ...
    'freeDofs', freeDofs, 'q', q, 'R', zeros(2 * numberOfNodes, 1), ...
    'forces', zeros(numberOfRods, 1), 'stresses', zeros(numberOfRods, 1), ...
    'ok', false, 'message', '', 'notes', {notes});

if numberOfRods == 0
    solution.message = 'Add rods to build a truss.';
    return
end
if any(lengths == 0)
    solution.message = 'Two joined nodes sit at the same point.';
    return
end
if ~supported
    solution.message = 'No supports: pin at least one node.';
    return
end

if ~isempty(freeDofs)
    reduced = K(freeDofs, freeDofs);
    % eig sorts the eigenvalues of a symmetric matrix from smallest to largest
    [shapes, stiffnesses] = eig((reduced + reduced') / 2, 'vector');
    if stiffnesses(1) <= 1e-9 * stiffnesses(end)
        % The shape with no stiffness shows which node is loose
        [~, loose] = max(abs(shapes(:, 1)));
        name = t.nodes(ceil(freeDofs(loose) / 2)).name;
        solution.message = sprintf( ...
            'Mechanism: node %s can move without stretching any rod. Add a rod or a support.', name);
        return
    end
    q(freeDofs) = reduced \ F(freeDofs);
end

R = K * q - F;
R(freeDofs) = 0;                                  % rounding error only
for k = find(~connected)'
    R([2*k - 1, 2*k]) = 0;                        % an unjoined node has no reaction
end
solution.q = q;
solution.R = R;
solution.forces = truss.rodForces(t, lengths, angles, q);
solution.stresses = solution.forces / (t.S * 1e-4);
solution.ok = true;
end
