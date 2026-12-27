# Formats

`datielao formats` prints the capability table compiled into your build.
Conformance tiers (L1–L9) come from the native codec stack: higher is more
complete (L9 ≈ full upstream fidelity).

## Read / write matrix (v0.1.0)

| Format | Extensions | Read | Write | Engine | Tier |
| ------ | ---------- | ---- | ----- | ------ | ---- |
| STEP Part 21 (AP203/AP214/AP242) | `.step` `.stp` `.p21` | yes | yes | cadmpeg | L8 |
| IGES 5.3 | `.igs` `.iges` | yes | yes | cadmpeg | L9 |
| SolidWorks part | `.sldprt` | yes | – | cadmpeg | L4 |
| SolidWorks assembly | `.sldasm` | yes | – | cadmpeg | L4 |
| CATIA V5 part | `.CATPart` | yes | – | cadmpeg | L3 |
| CATIA V5 product | `.CATProduct` | yes | – | cadmpeg | L3 |
| Siemens NX part | `.prt` | yes | – | cadmpeg | L3 |
| STL (binary + ASCII) | `.stl` | yes | yes | datielao-core | – |
| Wavefront OBJ | `.obj` | yes | yes | datielao-core | – |
| Stanford PLY (ASCII) | `.ply` | yes | yes | datielao-core | – |
| 3MF | `.3mf` | yes | yes | datielao-core | – |
| Creo Parametric `.prt` | `.prt` | not compiled | – | – | L1 |
| Autodesk Inventor | `.ipt` `.iam` | not compiled | – | – | L3 |
| ACIS SAT/SAB | `.sat` `.sab` `.smt` | not compiled | – | – | L3 |
| FreeCAD document | `.FCStd` | not compiled | – | – | L5 |
| Rhino 3DM | `.3dm` | not compiled | – | – | L3 |

Notes:

- **`.prt` is ambiguous** (Siemens NX vs Creo). Detection uses magic numbers
  (NX files start with the `SPLM` signature); an unrecognised `.prt` is
  reported as unsupported with a hint to export STEP.
- **SolidWorks / CATIA / NX are read-only**. They are decoded natively to the
  same internal B-rep representation and can be measured, inspected, meshed
  and re-exported as STEP or IGES.
- **3MF** reading honours build-item transforms and unit conversion
  (millimetre supported; other length units are scaled).
- **PLY** is ASCII in v0.1 (binary PLY is rejected with a clear error).

## What "read" means per format

| Capability | STEP | IGES | SLDPRT/SLDASM | CATPart/CATProduct | NX PRT | Mesh |
| ---------- | ---- | ---- | ------------- | ------------------ | ------ | ---- |
| `inspect` topology + surfaces | ✓ | ✓ | ✓ (as transferred) | ✓ | ✓ | mesh digits only |
| `measure` exact volume/area/bbox | ✓ | ✓ | ✓ (if B-rep present) | ✓ | ✓ | mass props from mesh |
| `mesh` / `convert` to STL/OBJ/PLY/3MF | ✓ | ✓ | ✓ | ✓ | ✓ | mesh → mesh only |
| `convert` to STEP/IGES | ✓ | ✓ | ✓ | ✓ | ✓ | ✗ (refused) |
| STEP header / census section in `inspect` | ✓ | – | – | – | – | – |

## Decode losses and diagnostics

Every `inspect` / `measure` / `convert` result carries diagnostics from the
decoder:

```json
"diagnostics": {
  "format": "catpart",
  "losses": ["..."],
  "warnings": ["..."],
  "entities_total": 1234,
  "entities_transferred": 1200
}
```

If a native file only contains structure (no geometry transfer), `measure`
fails with an explicit error and `inspect` still reports the container
summary (streams, feature counts, metadata). Always check `geometry_transferred`
in the JSON when automating.

## Not yet supported (roadmap)

- Creo Parametric `.prt`/`.asm` (L1 → needs compiled decoder)
- Inventor, ACIS SAT/SAB, FreeCAD `.FCStd`, Rhino `.3dm` (codecs exist in
  the ecosystem but are not enabled in the default build)
- Writing native SolidWorks / CATIA / NX files — these formats are
  proprietary and no safe writer exists in pure Rust; use STEP or IGES for
  round-tripping back into those systems.
- Binary PLY, glTF, 3DS.

If you need one of these, export STEP from the source CAD system — `datielao`
reads STEP at tier L8 and reads it exactly.
