#!/usr/bin/env bash
# End-to-end smoke test of the DatieLao CAD MCP stdio server.
#   scripts/mcp_smoke.sh [path-to-datielao-binary]
set -euo pipefail

BIN="${1:-target/debug/datielao}"
if [ ! -x "$BIN" ]; then
  echo "mcp_smoke: binary not found or not executable: $BIN" >&2
  exit 1
fi
command -v python3 >/dev/null || { echo "mcp_smoke: python3 is required" >&2; exit 1; }

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

STEP_OUT="$TMP/smoke_plate.step"
STL_OUT="$TMP/smoke_plate.stl"
FIXTURE="$ROOT/tests/fixtures/plane_front_blind.SLDPRT"

HAVE_FIXTURE=0
if [ -s "$FIXTURE" ]; then
  HAVE_FIXTURE=1
else
  if bash "$ROOT/scripts/fetch_fixtures.sh" > "$TMP/fetch.log" 2>&1 && [ -s "$FIXTURE" ]; then
    HAVE_FIXTURE=1
  else
    echo "mcp_smoke: native SLDPRT fixture unavailable; skipping that check" >&2
    sed 's/^/  fetch: /' "$TMP/fetch.log" >&2 || true
  fi
fi
export HAVE_FIXTURE

REQ=$(cat <<EOF
{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"mcp-smoke","version":"1.0"}}}
{"jsonrpc":"2.0","method":"notifications/initialized"}
{"jsonrpc":"2.0","id":2,"method":"ping"}
{"jsonrpc":"2.0","id":3,"method":"tools/list"}
{"jsonrpc":"2.0","id":4,"method":"tools/call","params":{"name":"create_model","arguments":{"output":"$STEP_OUT","mesh_output":"$STL_OUT"}}}
{"jsonrpc":"2.0","id":5,"method":"tools/call","params":{"name":"inspect_model","arguments":{"path":"$STEP_OUT"}}}
{"jsonrpc":"2.0","id":6,"method":"tools/call","params":{"name":"measure_model","arguments":{"path":"$STEP_OUT","density_g_cm3":7.85}}}
{"jsonrpc":"2.0","id":7,"method":"tools/call","params":{"name":"inspect_model","arguments":{"path":"$FIXTURE"}}}
{"jsonrpc":"2.0","id":8,"method":"tools/call","params":{"name":"list_formats","arguments":{}}}
{"jsonrpc":"2.0","id":9,"method":"tools/call","params":{"name":"get_recipe_schema","arguments":{}}}
{"jsonrpc":"2.0","id":10,"method":"tools/call","params":{"name":"no_such_tool","arguments":{}}}
EOF
)

printf '%s\n' "$REQ" | "$BIN" mcp > "$TMP/out.jsonl" 2> "$TMP/err.log"

python3 - "$TMP/out.jsonl" "$STEP_OUT" "$STL_OUT" <<'PY'
import json, sys, os

path = sys.argv[1]
lines = [l for l in open(path, encoding="utf-8").read().splitlines() if l.strip()]
resp = {}
for line in lines:
    msg = json.loads(line)
    if "id" in msg and msg["id"] is not None:
        resp[msg["id"]] = msg

def tool_json(i):
    r = resp[i]["result"]
    assert r["isError"] is False, (i, r)
    return json.loads(r["content"][0]["text"])

assert resp[1]["result"]["protocolVersion"] == "2025-06-18"
assert resp[1]["result"]["serverInfo"]["name"] == "datielao-cad"
assert resp[2]["result"] == {}
tools = [t["name"] for t in resp[3]["result"]["tools"]]
for want in ["list_formats", "inspect_model", "measure_model", "mesh_model",
             "convert_model", "compare_models", "create_model", "get_recipe_schema"]:
    assert want in tools, f"missing tool {want}"

created = tool_json(4)
assert created["volume_mm3"] > 0 and created["triangles"] > 0, created
assert os.path.getsize(sys.argv[2]) > 100 and os.path.getsize(sys.argv[3]) > 100

inspected = tool_json(5)
assert inspected["model"]["bodies"] >= 1, inspected
assert inspected["model"]["geometry_transferred"] is True

measured = tool_json(6)
m = measured["measure"]
assert abs(m["volume_mm3"] - created["volume_mm3"]) / created["volume_mm3"] < 1e-3, (m, created)
assert m["mass_kg"] > 0

have_fixture = os.environ.get("HAVE_FIXTURE") == "1"
native_vol = None
if have_fixture:
    native = tool_json(7)
    assert native["format"] == "sldprt", native
    assert native["model"]["volume_mm3"] is not None, native
    native_vol = native["model"]["volume_mm3"]
else:
    assert resp[7]["result"]["isError"] is True, "missing fixture must yield a tool error"

fmts = tool_json(8)
assert any(f["id"] == "sldprt" and f["read"] for f in fmts)

schema = tool_json(9)
assert "nodes" in schema and "example" in schema

# unknown tool → isError true, not a protocol error
assert resp[10]["result"]["isError"] is True

native_note = f"native sldprt volume {native_vol:.1f} mm^3" if native_vol is not None else "native sldprt check skipped"
print(f"mcp_smoke: OK — {len(lines)} responses, {len(tools)} tools, "
      f"created volume {created['volume_mm3']:.1f} mm^3, {native_note}")
PY
