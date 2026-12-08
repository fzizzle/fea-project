function n = node(name, X, Y, support, P, loadAngle)
%NODE One node of a truss. X (down) and Y (right) in m, P in kN, loadAngle in degrees from X towards Y.
if nargin < 4, support = 'free'; end
if nargin < 5, P = 0; end
if nargin < 6, loadAngle = 0; end
n = struct('name', name, 'X', double(X), 'Y', double(Y), 'support', support, ...
    'load', double(P), 'load_angle', double(loadAngle));
end
