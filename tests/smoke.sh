#!/usr/bin/env bash
# Smoke tests for sigmaos-netdisc (SigmaOS-network-discovery)
# Verifies: syntax, help output, unknown-command rejection.
set -u
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TOOL="$ROOT/sigmaos-netdisc"
FAIL=0

check() { # check <desc> <cmd...>
    local desc="$1"; shift
    if "$@" >/dev/null 2>&1; then
        echo "ok - $desc"
    else
        echo "not ok - $desc"
        FAIL=$((FAIL + 1))
    fi
}

check "bash -n syntax" bash -n "$TOOL"

out=$("$TOOL" --help 2>&1); rc=$?
if [ "$rc" -eq 0 ] && [ -n "$out" ]; then
    echo "ok - --help exits 0 with output"
else
    echo "not ok - --help (rc=$rc, out empty=$([ -z "$out" ] && echo yes || echo no))"
    FAIL=$((FAIL + 1))
fi

"$TOOL" __sigmaos_no_such_cmd__ >/dev/null 2>&1
rc=$?
if [ "$rc" -ne 0 ]; then
    echo "ok - unknown command rejected (rc=$rc)"
else
    echo "not ok - unknown command accepted"
    FAIL=$((FAIL + 1))
fi

if [ "$FAIL" -eq 0 ]; then
    echo "PASS: all smoke tests passed"
else
    echo "FAIL: $FAIL smoke test(s) failed"
fi
exit "$FAIL"
