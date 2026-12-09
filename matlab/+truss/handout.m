function t = handout(L, theta, E, S, P, alpha)
%HANDOUT Tutorial 4, Exercise 1: A hangs on three rods from the pinned supports B, C and D.
if nargin < 1, L = 1; end
if nargin < 2, theta = 45; end
if nargin < 3, E = 210; end
if nargin < 4, S = 1; end
if nargin < 5, P = 10; end
if nargin < 6, alpha = 30; end
halfWidth = L * tand(theta);
t = truss.empty(E, S);
t.nodes = [truss.node('A', L, 0, 'free', P, alpha)
           truss.node('B', 0, -halfWidth, 'pinned')
           truss.node('C', 0, 0, 'pinned')
           truss.node('D', 0, halfWidth, 'pinned')];
t.rods = [1 2; 1 3; 1 4];
end
