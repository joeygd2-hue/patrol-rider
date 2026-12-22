#!/usr/bin/env bash
# One command to verify the project offline:
#   1. build the place with Rojo           (structure / syntax)
#   2. type-check every script (luau-lsp)  (API names, types)
#      + engine-capability lint            (members game scripts may not use)
#   3. run the Lune test suite             (behaviour)
#
#   tools/check.sh            everything
#   tools/check.sh analyze    type check + capability lint only
#   tools/check.sh test [filter]
#   tools/check.sh build
set -uo pipefail

cd "$(dirname "$0")/.."
export PATH="$HOME/.cargo/bin:$PATH"

LUAU_LSP="${LUAU_LSP:-tools/bin/luau-lsp}"
if [ ! -x "$LUAU_LSP" ] && [ -x /home/user/johnnymorganz/luau-lsp/build/luau-lsp ]; then
	LUAU_LSP=/home/user/johnnymorganz/luau-lsp/build/luau-lsp
fi
STEP="${1:-all}"
FILTER="${2:-}"
status=0

build() {
	mkdir -p build
	rojo build -o build/test.rbxl >/dev/null || return 1
	rojo build -o build/PATROLRIDER.rbxlx >/dev/null || return 1
	echo "build: ok (build/PATROLRIDER.rbxlx)"
}

analyze() {
	rojo sourcemap -o sourcemap.json >/dev/null || return 1
	local out
	out=$("$LUAU_LSP" analyze --sourcemap sourcemap.json \
		--definitions @roblox=tools/types/globalTypes.d.luau src 2>&1 | grep -v '^\[INFO\]\|^\[WARN\]')
	if [ -n "$out" ]; then
		echo "$out"
		echo "analyze: $(echo "$out" | grep -c 'TypeError\|SyntaxError\|Error:') problem(s)"
		return 1
	fi
	echo "analyze: ok"
	# The harness cannot see engine capabilities (Terrain.Decoration stopped the world build in Studio).
	local lint
	if ! lint=$(python3 tools/lint/restricted_writes.py src); then
		echo "$lint"
		return 1
	fi
}

test_suite() {
	if [ -n "$FILTER" ]; then
		lune run tests/run.luau "$FILTER"
	else
		lune run tests/run.luau
	fi
}

case "$STEP" in
	build) build || status=1 ;;
	analyze) analyze || status=1 ;;
	test) build && test_suite || status=1 ;;
	all)
		if build; then
			analyze || status=1
			test_suite || status=1
		else
			# never run the specs against a stale build/test.rbxl
			echo "build failed: skipping analyze and tests"
			status=1
		fi
		;;
	*) echo "unknown step: $STEP"; status=2 ;;
esac

exit $status
