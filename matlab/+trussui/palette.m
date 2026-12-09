function p = palette()
%PALETTE The colours of the app, as RGB rows between 0 and 1. The same palette as the report.
hex = struct('ground', 'f7f8fb', 'panel', 'ffffff', 'ink', '2b3040', 'soft', '5c6579', ...
    'edge', '525b71', 'line', 'd4d9e4', 'fill', 'b7bfd0', 'accent', '3f7ee8', 'hot', 'c2548a', ...
    'result', '2f9466', 'tint', 'e6eefc');
names = fieldnames(hex);
p = struct();
for k = 1:numel(names)
    p.(names{k}) = hex2dec(reshape(hex.(names{k}), 2, 3)')' / 255;
end
% Colour always means the same thing: blue is tension, pink is compression, grey carries nothing
p.tension = p.accent;
p.compression = p.hot;
p.zero = p.fill;
end
