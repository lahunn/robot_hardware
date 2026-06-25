#include "bitstar.h"
#include "mpaccel_driver.h"
#include "fixed_point.h"
#include <math.h>
#include <string.h>
#include <stdlib.h>

// --- Utilities ---

static float get_distance(const float* q1, const float* q2) {
    float sum = 0;
    for (int i = 0; i < JOINT_DOF; i++) {
        float d = q1[i] - q2[i];
        sum += d * d;
    }
    return sqrtf(sum);
}

// Simple PRNG (xorshift) for bare-metal
static uint32_t xorshift_state = 123456789;
static uint32_t random_u32() {
    xorshift_state ^= xorshift_state << 13;
    xorshift_state ^= xorshift_state >> 17;
    xorshift_state ^= xorshift_state << 5;
    return xorshift_state;
}

static float random_float(float min, float max) {
    return min + (float)random_u32() / (float)(0xFFFFFFFF) * (max - min);
}

// --- Algorithm Components ---

static void update_radius(bitstar_t* p) {
    uint32_t q = p->node_count + p->sample_count;
    // Simplified radius formula: r = r_init * (log(n)/n)^(1/d)
    // In 7D, we need a larger factor to ensure connectivity
    float volume_factor = 10.0f; 
    p->search_radius = volume_factor * powf(logf((float)q) / (float)q, 1.0f / (float)JOINT_DOF);
    if (p->search_radius > 5.0f) p->search_radius = 5.0f;
}

static void sample_uniform(bitstar_t* p, uint32_t count) {
    for (uint32_t i = 0; i < count && p->sample_count < MAX_NODES; i++) {
        for (int j = 0; j < JOINT_DOF; j++) {
            p->samples[p->sample_count][j] = random_float(p->bounds_min[j], p->bounds_max[j]);
        }
        p->sample_is_valid[p->sample_count] = true;
        p->sample_count++;
    }
}

// Check a batch of edges using hardware
// Returns a bitmask of collisions
static uint32_t check_edges_batch(bitstar_t* p, uint32_t* task_indices, uint32_t count) {
    uint32_t packed_tasks[16 * 8];
    for (uint32_t i = 0; i < count; i++) {
        uint32_t u_idx = task_indices[i * 2];     // vertex index (u)
        uint32_t v_raw = task_indices[i * 2 + 1]; // target index (v)
        
        bool is_v_sample = (v_raw & 0x80000000) != 0;
        uint32_t v_idx = v_raw & 0x7FFFFFFF;

        const float* q_start = p->nodes[u_idx].q;
        const float* q_end = is_v_sample ? p->samples[v_idx] : p->nodes[v_idx].q;
        
        float delta[JOINT_DOF];
        float dist = get_distance(q_start, q_end);
        uint32_t steps = (uint32_t)(dist / 0.05f) + 1;
        
        for (int j = 0; j < JOINT_DOF; j++) {
            delta[j] = (q_end[j] - q_start[j]) / (float)steps;
        }
        
        pack_sas_motion_config(i, steps, q_start, delta, &packed_tasks[i * 8]);
    }
    
    uint32_t collision_bitmap, hw_cycles;
    MPAccel_ExecuteBatch(packed_tasks, count, &collision_bitmap, &hw_cycles);
    p->collision_checks += count;
    return collision_bitmap;
}

// --- Main API ---

void BITStar_Init(bitstar_t* p, const float* start, const float* goal) {
    memset(p, 0, sizeof(bitstar_t));
    
    // Bounds: typically [-pi, pi] for IIWA
    for (int i = 0; i < JOINT_DOF; i++) {
        p->bounds_min[i] = -3.14159f;
        p->bounds_max[i] = 3.14159f;
        p->start_q[i] = start[i];
        p->goal_q[i] = goal[i];
    }

    // Add Start
    memcpy(p->nodes[0].q, start, sizeof(float) * JOINT_DOF);
    p->nodes[0].g_score = 0.0f;
    p->nodes[0].parent_idx = -1;
    p->nodes[0].is_new = true;
    p->node_count = 1;
    
    // Add Goal to Samples
    memcpy(p->samples[0], goal, sizeof(float) * JOINT_DOF);
    p->sample_is_valid[0] = true;
    p->sample_count = 1;
    
    p->best_cost = INF;
    heap_clear(&p->vertex_queue);
    heap_clear(&p->edge_queue);
}

int BITStar_Plan(bitstar_t* p, uint32_t max_samples, float time_limit_s) {
    uint32_t total_samples = 0;
    
    while (total_samples < max_samples) {
        // 1. New Batch
        if (heap_is_empty(&p->vertex_queue) && heap_is_empty(&p->edge_queue)) {
            xil_printf("(Batch %u) ", (unsigned int)total_samples);
            // Reset is_new flags for old nodes
            for (uint32_t i = 0; i < p->node_count; i++) p->nodes[i].is_new = false;
            
            sample_uniform(p, 100);
            total_samples += 100;
            update_radius(p);
            
            // Push all vertices to queue for expansion
            for (uint32_t i = 0; i < p->node_count; i++) {
                float f_score = p->nodes[i].g_score + get_distance(p->nodes[i].q, p->goal_q);
                heap_push(&p->vertex_queue, f_score, i, 0);
            }
        }

        // 2. Expand Vertices to populate Edge Queue
        while (!heap_is_empty(&p->vertex_queue)) {
            heap_entry_t top = heap_pop(&p->vertex_queue);
            uint32_t u = top.id1;

            // 2.1 Vertex -> Sample expansion
            for (uint32_t v = 0; v < p->sample_count; v++) {
                if (!p->sample_is_valid[v]) continue;
                float dist_uv = get_distance(p->nodes[u].q, p->samples[v]);
                if (dist_uv <= p->search_radius) {
                    float est_g = p->nodes[u].g_score + dist_uv;
                    float est_f = est_g + get_distance(p->samples[v], p->goal_q);
                    if (est_f < p->best_cost) {
                        heap_push(&p->edge_queue, est_f, u, v | 0x80000000); // MSB=1 means sample
                    }
                }
            }

            // 2.2 Vertex -> Vertex expansion (Rewiring)
            // Only new nodes need to check connections to old nodes
            if (p->nodes[u].is_new) {
                for (uint32_t v = 0; v < p->node_count; v++) {
                    if (u == v) continue;
                    float dist_uv = get_distance(p->nodes[u].q, p->nodes[v].q);
                    if (dist_uv <= p->search_radius) {
                        float est_g = p->nodes[u].g_score + dist_uv;
                        if (est_g < p->nodes[v].g_score) {
                            float est_f = est_g + get_distance(p->nodes[v].q, p->goal_q);
                            if (est_f < p->best_cost) {
                                heap_push(&p->edge_queue, est_f, u, v); // MSB=0 means vertex
                            }
                        }
                    }
                }
            }
        }

        // 3. Process Edges (Batching Hardware Calls)
        uint32_t batch_task_indices[16 * 2];
        uint32_t batch_size = 0;

        while (!heap_is_empty(&p->edge_queue)) {
            heap_entry_t edge = heap_pop(&p->edge_queue);
            uint32_t u = edge.id1;
            uint32_t v_raw = edge.id2;
            bool is_v_sample = (v_raw & 0x80000000) != 0;
            uint32_t v = v_raw & 0x7FFFFFFF;

            // Check if this edge is still potentially useful
            float dist_uv;
            float current_v_g;
            if (is_v_sample) {
                dist_uv = get_distance(p->nodes[u].q, p->samples[v]);
                current_v_g = INF;
            } else {
                dist_uv = get_distance(p->nodes[u].q, p->nodes[v].q);
                current_v_g = p->nodes[v].g_score;
            }

            if (p->nodes[u].g_score + dist_uv >= current_v_g || 
                p->nodes[u].g_score + dist_uv + get_distance(is_v_sample ? p->samples[v] : p->nodes[v].q, p->goal_q) >= p->best_cost) {
                continue;
            }

            // Add to batch...
            batch_task_indices[batch_size * 2] = u;
            batch_task_indices[batch_size * 2 + 1] = v_raw; // Keep the flag!
            batch_size++;

            if (batch_size == 16 || heap_is_empty(&p->edge_queue)) {
                uint32_t collisions = check_edges_batch(p, batch_task_indices, batch_size);
                
                for (uint32_t i = 0; i < batch_size; i++) {
                    if (!((collisions >> i) & 1)) {
                        // Edge is FREE!
                        uint32_t u_idx = batch_task_indices[i * 2];
                        uint32_t v_r = batch_task_indices[i * 2 + 1];
                        bool v_is_sample = (v_r & 0x80000000) != 0;
                        uint32_t v_idx = v_r & 0x7FFFFFFF;
                        
                        float d_uv = get_distance(p->nodes[u_idx].q, v_is_sample ? p->samples[v_idx] : p->nodes[v_idx].q);
                        float new_g = p->nodes[u_idx].g_score + d_uv;

                        if (v_is_sample) {
                            // 3.1 Promotion: Sample -> Vertex
                            if (p->node_count < MAX_NODES) {
                                uint32_t new_idx = p->node_count++;
                                memcpy(p->nodes[new_idx].q, p->samples[v_idx], sizeof(float) * JOINT_DOF);
                                p->nodes[new_idx].g_score = new_g;
                                p->nodes[new_idx].parent_idx = u_idx;
                                p->nodes[new_idx].is_new = true;
                                p->sample_is_valid[v_idx] = false;
                                
                                if (v_idx == 0) p->best_cost = new_g; // Goal reached
                                
                                float f = new_g + get_distance(p->nodes[new_idx].q, p->goal_q);
                                heap_push(&p->vertex_queue, f, new_idx, 0);
                            }
                        } else {
                            // 3.2 Rewiring: Vertex -> Vertex
                            if (new_g < p->nodes[v_idx].g_score) {
                                p->nodes[v_idx].g_score = new_g;
                                p->nodes[v_idx].parent_idx = u_idx;
                                if (v_idx == 0) p->best_cost = new_g; // Goal improved
                                // Re-push for cascading updates
                                float f = new_g + get_distance(p->nodes[v_idx].q, p->goal_q);
                                heap_push(&p->vertex_queue, f, v_idx, 0);
                            }
                        }
                    }
                }
                batch_size = 0;
            }
        }
        
        if (p->best_cost < INF) break; // Found initial solution
    }

    return (p->best_cost < INF) ? 0 : -1;
}
