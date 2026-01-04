# RTL Imports & Type Alignment Summary

## Overview
All computation and type-dependent modules have been updated to import `scopu_pkg` and/or `fixed_point_pkg`, aligning with the unified data format definitions (Q2.14, Q3.13, Q16.16).

## Module Updates

### SGU (Sphere Generation Unit)
| Module | Imports | Notes |
|--------|---------|-------|
| `sphere_gen_top.sv` | `scopu_pkg::*`, `fixed_point_pkg::*` | Main SGU wrapper; uses `joint_angles_t`, `pose_t`, `sphere_geo_t` |
| `fk_engine.sv` | `scopu_pkg::*`, `fixed_point_pkg::*` | FK chain; Q3.13 input → Q2.14 output + Q16.16 intermediate |
| `parallel_transform_engine.sv` | `scopu_pkg::*`, `fixed_point_pkg::*` | 4-lane transform (R·c_local + t); uses saturation/rounding helpers |
| `local_geom_sram.sv` | `scopu_pkg::*`, `fixed_point_pkg::*` | Wide-word (256b) SRAM; LLUT and assembly buffer |
| `sin_cos_lut.sv` | `scopu_pkg::*`, `fixed_point_pkg::*` | Trig LUT; Q3.13→Q2.14 conversion |

### Predictor
| Module | Imports | Notes |
|--------|---------|-------|
| `predictor_subsystem.sv` | `scopu_pkg::*`, `fixed_point_pkg::*` | Main predictor pipeline; `sphere_geo_t` → `pred_packet_t` |
| `spatial_hasher.sv` | `scopu_pkg::*`, `fixed_point_pkg::*` | Hashing function; CHT index from coordinates |
| `cht_memory_controller.sv` | `scopu_pkg::*` | CHT SRAM interface; uses `CHT_ADDR_W`, `CHT_DEPTH` |
| `prediction_logic.sv` | `scopu_pkg::*`, `fixed_point_pkg::*` | Scoring and threshold comparison |

### Dispatcher
| Module | Imports | Notes |
|--------|---------|-------|
| `dispatcher_unit.sv` | `scopu_pkg::*` | Task routing; `pred_packet_t` → `cdu_task_t` |
| `priority_queue.sv` | `scopu_pkg::*` | Collision/non-collision queue |
| `load_balancer.sv` | `scopu_pkg::*` | Fair distribution to CDU cluster |

### CDU (Collision Detection)
| Module | Imports | Notes |
|--------|---------|-------|
| `cdu_cluster_top.sv` | `scopu_pkg::*` | 4-core cluster; manages `cdu_task_t` distribution |
| `cdu_core.sv` | `scopu_pkg::*`, `fixed_point_pkg::*` | AABB + octree; uses Q2.14 and saturation logic |
| `intersection_unit.sv` | `scopu_pkg::*`, `fixed_point_pkg::*` | Sphere-box distance; rounding and saturation |

### Top-Level & Control
| Module | Imports | Notes |
|--------|---------|-------|
| `s_copu_top.sv` | `scopu_pkg::*`, `fixed_point_pkg::*` | Top-level integration; updated input to `joint_angles_t` |
| `global_csr.sv` | `scopu_pkg::*` | Registers; uses `VERSION_ID` |
| `result_collector.sv` | `scopu_pkg::*` | Result aggregation; `result_t` packet |

---

## Data Type Usage Reference

### Numeric Formats
- **`fp16_q214_t`**: Geometry/pose (Q2.14 signed, ±2m, ~0.06mm precision)
- **`fp16_q313_t`**: Joint angles (Q3.13 signed, ±4 rad, ~0.007° precision)
- **`fp32_q1616_t`**: Intermediate math (Q16.16 signed, higher precision accumulation)

### Packet Types
- **`joint_angles_t`**: 7-DOF arm input (112 bits)
- **`pose_t`**: 3×3 rotation + translation + link_id (~200 bits)
- **`sphere_geo_t`**: Sphere center/radius + metadata (~75 bits)
- **`pred_packet_t`**: Prediction output (sphere + is_potential_coll flag)
- **`cdu_task_t`**: CDU input task (80 bits, aligned)
- **`result_t`**: Final collision result (32 bits)
- **`octree_node_t`**: Environment SRAM node (24 bits: child_status + child_base_idx)
- **`aabb_t`**: Axis-aligned bounding box (6× Q2.14)

### Global Constants
- `PARALLELISM = 4` (P lanes)
- `MAX_SPHERES = 64` (6-bit index)
- `MAX_LINKS = 16` (4-bit index)
- `CHT_DEPTH = 4096` (12-bit address)
- `SRAM_WIDTH = 256` (bits)
- `VERSION_ID = 0x0100_0000`

---

## Fixed-Point Helpers Available

All modules can now use these functions from `fixed_point_pkg`:

**Saturation:**
- `sat16(val)` — Saturate 32-bit to 16-bit
- `sat32(val)` — Saturate 64-bit to 32-bit

**Arithmetic:**
- `sat_add16(a, b)` — Saturating add (16-bit)
- `sat_sub16(a, b)` — Saturating subtract (16-bit)
- `mul_shift_round_sat16(a, b, shift)` — Multiply, round, saturate to 16-bit
- `rshift_round(val, sh)` — Signed right-shift with symmetric rounding

**Format Conversion:**
- `q313_to_q214(in)` — Q3.13 → Q2.14 (shift left 1 + saturate)
- `q214_to_q313(in)` — Q2.14 → Q3.13 (shift right 1 + round + saturate)
- `q214_to_q1616(in)` — Q2.14 → Q16.16 (shift left 2 + extend)
- `q313_to_q1616(in)` — Q3.13 → Q16.16 (shift left 3 + extend)
- `q1616_to_q214(in)` — Q16.16 → Q2.14 (shift right 2 + round + saturate)
- `q1616_to_q313(in)` — Q16.16 → Q3.13 (shift right 3 + round + saturate)

---

## Implementation Notes

1. **Module Template Update:**
   All modules now follow:
   ```systemverilog
   `timescale 1ns/1ps
   module <name>
       import scopu_pkg::*,
              fixed_point_pkg::*;
   (
       input logic clk, rst_n,
       // ...
   );
   ```

2. **Placeholder Modules:**
   Most modules are still at the stub/placeholder phase. Actual RTL implementation will use the types and helpers defined above.

3. **Address Mapping:**
   - Global CSR: 0x0000 (via `global_csr.sv`)
   - SGU Config: 0x1000 (via `local_geom_sram.sv` and `sin_cos_lut.sv` config ports)
   - DEM Area: 0x2000 (mapped to CDU distributed SRAM)

4. **Type Consistency:**
   By centralizing type definitions in `scopu_pkg` and arithmetic helpers in `fixed_point_pkg`, all modules maintain bit-width and format consistency across the pipeline.

---

## Next Steps

1. **Functional Implementation:** Replace placeholder logic in each module with actual RTL.
2. **Simulation:** Validate types and packet widths in cocotb tests.
3. **Lint & Elaboration:** Verify all imports and type references resolve correctly.
4. **Micro-architecture Details:** Implement control logic, FSMs, and handshake protocols per spec section 5.
