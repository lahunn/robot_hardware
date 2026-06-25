#ifndef MIN_HEAP_H
#define MIN_HEAP_H

#include <stdint.h>
#include <stdbool.h>

#define MAX_HEAP_SIZE 2048

typedef struct {
    float key;      // Priority (e.g., f-score)
    uint32_t id1;   // Node index 1
    uint32_t id2;   // Node index 2 (for edges)
} heap_entry_t;

typedef struct {
    heap_entry_t entries[MAX_HEAP_SIZE];
    uint32_t size;
} min_heap_t;

void heap_push(min_heap_t* heap, float key, uint32_t id1, uint32_t id2);
heap_entry_t heap_pop(min_heap_t* heap);
void heap_clear(min_heap_t* heap);
bool heap_is_empty(min_heap_t* heap);

#endif // MIN_HEAP_H
