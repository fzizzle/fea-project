function Ke = rodStiffnessMatrix(EA, len, angle)
%RODSTIFFNESSMATRIX The 4x4 stiffness matrix of one rod in global axes. angle in rad.
c = cos(angle);
s = sin(angle);
Ke = EA / len * [ c*c   c*s  -c*c  -c*s
                  c*s   s*s  -c*s  -s*s
                 -c*c  -c*s   c*c   c*s
                 -c*s  -s*s   c*s   s*s];
end
