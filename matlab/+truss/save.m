function save(t, path)
%SAVE Write a truss to a JSON file that the Python app can also open.
text = jsonencode(truss.toData(t), 'PrettyPrint', true);
file = fopen(path, 'w', 'n', 'UTF-8');
if file < 0
    error('truss:cannotWrite', 'the file cannot be written');
end
closer = onCleanup(@() fclose(file));
fwrite(file, text, 'char');
end
