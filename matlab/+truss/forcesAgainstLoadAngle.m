function forces = forcesAgainstLoadAngle(t, solution, node, loadAngles)
%FORCESAGAINSTLOADANGLE Rod forces (rods x angles, N) as the load on one node turns.
%   loadAngles are in rad. The problem is linear: solve once for the other loads, once for a
%   unit load along X and once along Y on the chosen node. Every direction is a mix of the three.
numberOfDofs = 2 * numel(t.nodes);
cases = zeros(numberOfDofs, 3);
free = solution.freeDofs;
if ~isempty(free)
    loads = zeros(numberOfDofs, 3);
    loads(:, 1) = truss.loadVector(t, node);
    loads(2 * node - 1, 2) = 1;
    loads(2 * node, 3) = 1;
    cases(free, :) = solution.K(free, free) \ loads(free, :);
end
parts = truss.rodForces(t, solution.lengths, solution.angles, cases);    % rods x 3
P = t.nodes(node).load * 1e3;
loadAngles = loadAngles(:)';
forces = parts(:, 1) + P * parts(:, 2) * cos(loadAngles) + P * parts(:, 3) * sin(loadAngles);
end
