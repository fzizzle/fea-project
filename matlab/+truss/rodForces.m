function forces = rodForces(t, lengths, angles, q)
%RODFORCES Axial force in each rod (N) for the displacements q. One column of q per load case.
EA = t.E * 1e9 * t.S * 1e-4;
forces = zeros(size(t.rods, 1), size(q, 2));
for rod = 1:size(t.rods, 1)
    a = t.rods(rod, 1);
    b = t.rods(rod, 2);
    c = cos(angles(rod));
    s = sin(angles(rod));
    elongation = c * (q(2*b - 1, :) - q(2*a - 1, :)) + s * (q(2*b, :) - q(2*a, :));
    forces(rod, :) = EA / lengths(rod) * elongation;
end
end
