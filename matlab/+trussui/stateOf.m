function state = stateOf(force, largest)
%STATEOF 'tension', 'compression' or 'zero', treating rounding error as zero.
if abs(force) <= 1e-9 * max(largest, 1e-30)
    state = 'zero';
elseif force > 0
    state = 'tension';
else
    state = 'compression';
end
end
