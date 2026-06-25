#ifndef BITSTAR_H
#define BITSTAR_H

#include <stdint.h>
#include <stdbool.h>
#include "min_heap.h"

#define MAX_NODES    1000
#define JOINT_DOF    7
#define INF          1e30f

typedef struct {
    float q[JOINT_DOF];
    float g_score;
    int32_t parent_idx; // -1 for none
    bool is_new;        // Tracks if node was added in the current batch
} node_t;

typedef struct {
    node_t nodes[MAX_NODES];
    uint32_t node_count;
    
    float samples[MAX_NODES][JOINT_DOF];
    bool sample_is_valid[MAX_NODES]; // To support pruning
    uint32_t sample_count;

    min_heap_t vertex_queue;
    min_heap_t edge_queue;

    float start_q[JOINT_DOF];
    float goal_q[JOINT_DOF];
    float best_cost;
    
    float search_radius;
    float bounds_min[JOINT_DOF];
    float bounds_max[JOINT_DOF];
    
    // Stats
    uint32_t collision_checks;
} bitstar_t;

void BITStar_Init(bitstar_t* planner, const float* start, const float* goal);
int BITStar_Plan(bitstar_t* planner, uint32_t max_samples, float time_limit_s);

#endif // BITSTAR_H
