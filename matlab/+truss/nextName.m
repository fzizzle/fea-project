function name = nextName(t)
%NEXTNAME The first unused node name: A to Z, then N27, N28 and so on.
used = {t.nodes.name};
for letter = 'A':'Z'
    if ~any(strcmp(used, letter))
        name = letter;
        return
    end
end
number = numel(t.nodes) + 1;
while any(strcmp(used, sprintf('N%d', number)))
    number = number + 1;
end
name = sprintf('N%d', number);
end
