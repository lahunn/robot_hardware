#include "octree_gen.h"
#include <math.h>
#include <string.h>

#define GRID_RES 64
static uint8_t bit_grid[GRID_RES * GRID_RES * GRID_RES / 8];

static void set_grid_bit(int x, int y, int z) {
    uint32_t idx = x * GRID_RES * GRID_RES + y * GRID_RES + z;
    bit_grid[idx >> 3] |= (1 << (idx & 7));
}

static bool get_grid_bit(int x, int y, int z) {
    uint32_t idx = x * GRID_RES * GRID_RES + y * GRID_RES + z;
    return (bit_grid[idx >> 3] & (1 << (idx & 7))) != 0;
}

// Map [-1.0, 1.0] to [0, 63]
static int coord_to_idx(float val) {
    int idx = (int)((val + 1.0f) / WORLD_SIZE * GRID_RES);
    if (idx < 0) return 0;
    if (idx >= GRID_RES) return GRID_RES - 1;
    return idx;
}

// Check grid occupancy in range [x1, x2), [y1, y2), [z1, z2)
static uint8_t check_grid_occupancy(int x1, int x2, int y1, int y2, int z1, int z2) {
    bool has_free = false;
    bool has_occupied = false;

    for (int i = x1; i < x2; i++) {
        for (int j = y1; j < y2; j++) {
            for (int k = z1; k < z2; k++) {
                if (get_grid_bit(i, j, k)) has_occupied = true;
                else has_free = true;
                if (has_free && has_occupied) return 1; // MIXED
            }
        }
    }
    return has_occupied ? 2 : 0; // 2: FULL, 0: EMPTY
}

// S-COPU Hardware format packing
static uint32_t pack_node(uint16_t child_status, uint16_t base_idx) {
    // [25:10] status, [9:0] base_idx
    return ((uint32_t)(child_status & 0xFFFF) << 10) | (uint32_t)(base_idx & 0x3FF);
}

static struct { int x1, x2, y1, y2, z1, z2; uint8_t level; } bfs_queue[MAX_OCTREE_NODES];

uint32_t generate_octree(const obstacle_t* obstacles, uint32_t num_obs, uint32_t* output_mem) {
    // 1. Rasterize into bit-grid
    memset(bit_grid, 0, sizeof(bit_grid));
    for (uint32_t i = 0; i < num_obs; i++) {
        int ix1 = coord_to_idx(obstacles[i].center[0] - obstacles[i].half_ext[0]);
        int ix2 = coord_to_idx(obstacles[i].center[0] + obstacles[i].half_ext[0]);
        int iy1 = coord_to_idx(obstacles[i].center[1] - obstacles[i].half_ext[1]);
        int iy2 = coord_to_idx(obstacles[i].center[1] + obstacles[i].half_ext[1]);
        int iz1 = coord_to_idx(obstacles[i].center[2] - obstacles[i].half_ext[2]);
        int iz2 = coord_to_idx(obstacles[i].center[2] + obstacles[i].half_ext[2]);

        for (int x = ix1; x <= ix2; x++)
            for (int y = iy1; y <= iy2; y++)
                for (int z = iz1; z <= iz2; z++)
                    set_grid_bit(x, y, z);
    }

    // 2. Build Octree using BFS
    uint32_t head = 0, tail = 0;

    bfs_queue[tail++] = (typeof(bfs_queue[0])){0, GRID_RES, 0, GRID_RES, 0, GRID_RES, 0};
    
    uint32_t node_count = 0;
    uint16_t child_ptr = 1;

    while (head < tail && node_count < MAX_OCTREE_NODES) {
        typeof(bfs_queue[0]) cur = bfs_queue[head++];
        uint16_t child_status = 0;
        uint16_t mixed_count = 0;
        
        int mx = (cur.x1 + cur.x2) / 2;
        int my = (cur.y1 + cur.y2) / 2;
        int mz = (cur.z1 + cur.z2) / 2;

        for (int k = 0; k < 8; k++) {
            int x1 = (k & 1) ? mx : cur.x1;
            int x2 = (k & 1) ? cur.x2 : mx;
            int y1 = (k & 2) ? my : cur.y1;
            int y2 = (k & 2) ? cur.y2 : my;
            int z1 = (k & 4) ? mz : cur.z1;
            int z2 = (k & 4) ? cur.z2 : mz;

            uint8_t status = check_grid_occupancy(x1, x2, y1, y2, z1, z2);
            if (status == 1 && (cur.level + 1) >= MAX_DEPTH) status = 2;

            child_status |= ((uint16_t)(status & 0x3) << (k * 2));
            if (status == 1) {
                if (tail < MAX_OCTREE_NODES) {
                    bfs_queue[tail++] = (typeof(bfs_queue[0])){x1, x2, y1, y2, z1, z2, cur.level + 1};
                    mixed_count++;
                } else {
                    // Force to FULL if queue overflow
                    child_status = (child_status & ~(3 << (k*2))) | (2 << (k*2));
                }
            }
        }
        output_mem[node_count++] = pack_node(child_status, (mixed_count > 0) ? child_ptr : 0);
        child_ptr += mixed_count;
    }
    return node_count;
}
