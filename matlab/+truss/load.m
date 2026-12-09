function t = load(path)
%LOAD Read a truss from a JSON file written by this app or by the Python app.
t = truss.fromData(jsondecode(fileread(path, 'Encoding', 'UTF-8')));
end
