# Mech3D CAD：机械三维建模

[![CI](https://github.com/balongtan888/datielao-cad/actions/workflows/ci.yml/badge.svg)](https://github.com/balongtan888/datielao-cad/actions/workflows/ci.yml)
[![License: MITNC-1.0](https://img.shields.io/badge/License-MITNC--1.0-red.svg)](LICENSE)
[![Rust](https://img.shields.io/badge/Rust-1.89%2B-orange.svg)](https://www.rust-lang.org/)

> Read, measure, convert and parametrically model real mechanical CAD files without installing UG/NX, SolidWorks or CATIA. One pure-Rust binary — CLI + MCP server.

## What it is

- **Native CAD reading** via pure-Rust codecs: SolidWorks `.sldprt`/`.sldasm`, CATIA V5 `.CATPart`/`.CATProduct`, Siemens NX `.prt`, STEP AP203/214/242, IGES 5.3, plus STL / OBJ / PLY / 3MF meshes.
- **Exact measurement** on the B-rep: volume, area, bounding box, centroid, per-body mass; hole table (cylinder diameter histogram); STEP header / entity census.
- **Parametric modeling**: JSON recipe → exact B-rep → STEP. Nodes: box, cylinder, cone, sphere, torus, square_prism, **involute spur gear (`gear`)**, union/cut/intersect, round (fillet), translate, rotate, **linear pattern (`pattern_linear`)** and **circular pattern (`pattern_polar`)**.
- **AI-native**: `datielao mcp` exposes 8 MCP tools over stdio so an LLM can create → measure → verify → revise in a loop.
- **Pure Rust, zero C/C++ dependencies**, single executable, Linux / macOS / Windows.

## Install

```bash
curl -fsSL https://raw.githubusercontent.com/balongtan888/datielao-cad/main/install.sh | bash
```

```powershell
irm https://raw.githubusercontent.com/balongtan888/datielao-cad/main/install.ps1 | iex
```

From source (Rust 1.85+):

```bash
git clone https://github.com/balongtan888/datielao-cad.git
cd datielao-cad
cargo build --release
./target/release/datielao version
```

## Quick start

```bash
datielao formats
datielao inspect tests/fixtures/plane_front_blind.SLDPRT
datielao measure parts/plate.step --density 7.85
datielao mesh parts/plate.step -o out/plate.stl --chord 0.05 --angle 0.3
datielao compare plate_v1.step plate_v2.step
datielao create --example -o out/mounting_plate.step --mesh out/mounting_plate.stl
datielao create --recipe examples/gear_spur.json -o out/gear.step
datielao mcp
```

### Spur gear recipe

`examples/gear_spur.json` — module 2, 20 teeth, 20° pressure angle, 12 mm thick, Ø16 bore (pitch Ø40). Involute flanks are sampled from the involute equation, turned into an exact planar profile and extruded into a B-rep STEP.

```json
{
  "name": "spur_gear_m2_z20",
  "unit": "mm",
  "density_g_cm3": 7.85,
  "solid": {
    "op": "gear",
    "center": [0, 0, 0],
    "axis": [0, 0, 1],
    "module": 2.0,
    "teeth": 20,
    "thickness": 12.0,
    "pressure_angle_deg": 20.0,
    "bore_radius": 8.0
  }
}
```

Fields: `center` (gear bottom-face centre), `axis` (extrusion axis), `module` (pitch diameter = module × teeth), `teeth` (5–400), `thickness`, `pressure_angle_deg` (default 20, 14–35), optional `bore_radius` (must be < root radius). Full-depth system: addendum = 1.0m, dedendum = 1.25m, no profile shift.

## MCP

```json
{
  "mcpServers": {
    "datielao-cad": { "command": "datielao", "args": ["mcp"] }
  }
}
```

Tools: `list_formats`, `inspect_model`, `measure_model`, `mesh_model`, `convert_model`, `compare_models`, `create_model`, `get_recipe_schema`. See [docs/mcp.md](docs/mcp.md).

## Prior art

Inspired by the 15-repo "open-source mechanical engineering stack for AI" list by @mrzzaro ([X post](https://x.com/mrzzaro/status/2136871627098923057)) — parametric gears from cq_gears / py_gearworks / freecad.gears, Rust-engine + MCP from SolidCraft, native Rust CAM from OpenMill, FEA hand-off to CalculiX. Item-by-item notes: [docs/prior-art.md](docs/prior-art.md).

## License

Licensed under the [MIT + NO CLAUDE License (MITNC-1.0)](LICENSE) — MIT-style terms for everyone except Anthropic / Claude and related Excluded Parties; source-available, not an OSI-approved open-source license and not a non-commercial license. Fixtures: `plane_front_blind.SLDPRT` from the cadmpeg corpus (CC0, Timothy Zalusky); `box.stp` from Alibre samples (CC0).
