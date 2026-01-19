# Product Definition: S-COPU (MPAccel)

## Core Concept
S-COPU (Safety-Critical Co-Processor Unit), also known as MPAccel, is a high-performance, energy-efficient hardware accelerator designed for real-time robot motion planning. It specializes in accelerating collision detection—the primary bottleneck in motion planning—using a sphere-based robot model and linear octree environment maps.

## Target Audience
- Robotics researchers and engineers developing autonomous systems with high degrees of freedom (DOF).
- Hardware designers focused on low-power, real-time edge computing for mobile robots.

## Key Features
- **Spatially Aware Scheduler (SAS):** Optimizes coarse-grained parallelism by scheduling physically distant collision queries to minimize redundant computations.
- **Cascaded Early-exit Collision Detection Units (CECDUs):** Accelerates fine-grained intersection tests using bounding and inscribed sphere filters to skip complex OBB-Octree checks.
- **Sphere Generation Unit (SGU):** Computes robot link volumes from joint angles using high-speed forward kinematics.
- **Octree-based Collision Detection:** Efficiently traverses environment maps represented as linear octrees.

## Success Criteria
- Achieve real-time motion planning latency (<1ms) for 7-DOF robots.
- Significantly higher energy efficiency and speedup compared to naive parallelization on CPU/GPU systems.
