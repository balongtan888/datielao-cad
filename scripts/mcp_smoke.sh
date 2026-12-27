#!/usr/bin/env bash
# End-to-end smoke test of the Mech3D CAD MCP stdio server.
#
# Usage: scripts/mcp_smoke.sh [path/to/datielao]
# Exits 0 when initialize, tools/list and the tool calls below succeed.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BIN="${1:-${DATIELAO_BIN:-$ROOT/target/debug/datielao}}"
if [ ! -x "$BIN" ]; then
  BIN="$ROOT/target/release/datielao"
fi
if [ ! -x "$BIN" ]; then
  echo "datielao binary not found; run: cargo build -p datielao-cli" >&2
  exit 1
fi

echo "using binary: $BIN"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
SLDPRT="$ROOT/tests/fixtures/plane_front_blind.SLDPRT"
STEP="$ROOT/tests/fixtures/cube.step"

{
  printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"smoke","version":"0.1"}}}'
  printf '%s\n' '{"jsonrpc":"2.0","method":"notifications/initialized"}'
  printf '%s\n' '{"jsonrpc":"2.0","id":2,"method":"tools/list"}'
  printf '%s\n' "{\"jsonrpc\":\"2.0\",\"id\":3,\"method\":\"tools/call\",\"params\":{\"name\":\"inspect_model\",\"arguments\":{\"path\":\"$STEP\"}}}"
  printf '%s\n' "{\"jsonrpc\":\"2.0\",\"id\":4,\"method\":\"tools/call\",\"params\":{\"name\":\"create_model\",\"arguments\":{\"output\":\"$TMP/smoke.step\",\"mesh_output\":\"$TMP/smoke.stl\"}}}"
  printf '%s\n' "{\"jsonrpc\":\"2.0\",\"id\":5,\"method\":\"tools/call\",\"params\":{\"name\":\"measure_model\",\"arguments\":{\"path\":\"$TMP/smoke.step\"}}}"
  if [ -f "$SLDPRT" ]; then
    printf '%s\n' "{\"jsonrpc\":\"2.0\",\"id\":6,\"method\":\"tools/call\",\"params\":{\"name\":\"inspect_model\",\"arguments\":{\"path\":\"$SLDPRT\"}}}"
  fi
} | "$BIN" mcp > "$TMP/out.jsonl" 2> "$TMP/err.log"

python3 - "$TMP/out.jsonl" <<'PY'
import json, sys
lines = [json.loads(l) for l in open(sys.argv[1], encoding='utf-8') if l.strip()]
by_id = {m.get('id'): m for m in lines if 'id' in m}
init = by_id[1]['result']
assert init['protocolVersion'] == '2025-06-18', init
assert init['serverInfo']['name'] == 'datielao-cad', init['serverInfo']
tools = [t['name'] for t in by_id[2]['result']['tools']]
for need in ('inspect_model', 'measure_model', 'create_model', 'list_formats'):
    assert need in tools, tools
r3 = by_id[3]['result']
assert r3['isError'] is False, r3
body3 = json.loads(r3['content'][0]['text'])
assert body3['format']['family'] in ('step', 'step_part21'), body3['format']
for i in (4, 5):
    r = by_id[i]['result']
    assert r['isError'] is False, r
if 6 in by_id:
    r6 = by_id[6]['result']
    assert r6['isError'] is False, r6
print('MCP smoke: OK', len(tools), 'tools')
PY