#ifndef OCTREE_GEN_H
#define OCTREE_GEN_H

#include <stdint.h>
#include <stdbool.h>

#define MAX_OCTREE_NODES 1024
#define MAX_DEPTH        6
#define WORLD_SIZE       2.0f

typedef struct {
    float center[3];
    float half_ext[3];
} obstacle_t;

/**
 * Generates a hardware-compatible linear octree from a list of AABB obstacles.
 * obstacles: Array of obstacle_t.
 * num_obs: Number of obstacles.
 * output_mem: Buffer to store the generated uint32_t words (at least MAX_OCTREE_NODES).
 * return: Number of nodes generated.
 */
uint32_t generate_octree(const obstacle_t* obstacles, uint32_t num_obs, uint32_t* output_mem);

#endif // OCTREE_GEN_H
