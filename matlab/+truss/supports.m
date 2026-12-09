function fixed = supports(kind)
%SUPPORTS Which displacements a support fixes: [X fixed, Y fixed].
switch kind
    case 'free',    fixed = [false false];
    case 'pinned',  fixed = [true true];
    case 'slide_y', fixed = [true false];     % roller: X fixed, free to slide along Y
    case 'slide_x', fixed = [false true];     % roller: Y fixed, free to slide along X
    otherwise
        error('truss:unknownSupport', 'unknown support ''%s''', kind);
end
end
