function [names, makers] = presets()
%PRESETS The ready-made trusses: their names and the functions that build them.
names = {'Three-rod truss (handout)', 'Two-rod bracket', 'Warren bridge', 'Cantilever'};
makers = {@truss.handout, @truss.twoRodBracket, @truss.warrenBridge, @truss.cantilever};
end
