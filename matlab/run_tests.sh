#!/bin/sh
# Runs the MATLAB tests:  matlab/run_tests.sh [name pattern, for example 'SolverTest*']
# MATLAB's output goes to a file first: its licence service keeps a pipe open, so piping it hangs.
cd "$(dirname "$0")" || exit 1
matlab="${MATLAB:-/Applications/MATLAB_R2026b.app/bin/matlab}"
out=$(mktemp)
"$matlab" -batch "addpath(pwd); results = runtests('tests', 'Name', '${1:-*}'); disp(table(results)); assertSuccess(results);" > "$out" 2>&1 < /dev/null
status=$?
cat "$out"
rm -f "$out"
exit $status
