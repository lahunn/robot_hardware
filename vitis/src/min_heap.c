#include "min_heap.h"
#include <string.h>

void heap_clear(min_heap_t* heap) {
    heap->size = 0;
}

bool heap_is_empty(min_heap_t* heap) {
    return heap->size == 0;
}

static void swap_entries(heap_entry_t* a, heap_entry_t* b) {
    heap_entry_t temp = *a;
    *a = *b;
    *b = temp;
}

void heap_push(min_heap_t* heap, float key, uint32_t id1, uint32_t id2) {
    if (heap->size >= MAX_HEAP_SIZE) {
        return; // Overflow
    }

    uint32_t current = heap->size;
    heap->entries[current].key = key;
    heap->entries[current].id1 = id1;
    heap->entries[current].id2 = id2;
    heap->size++;

    // Bubble up
    while (current > 0) {
        uint32_t parent = (current - 1) / 2;
        if (heap->entries[current].key < heap->entries[parent].key) {
            swap_entries(&heap->entries[current], &heap->entries[parent]);
            current = parent;
        } else {
            break;
        }
    }
}

heap_entry_t heap_pop(min_heap_t* heap) {
    if (heap->size == 0) {
        heap_entry_t null_entry = {0.0f, 0, 0};
        return null_entry;
    }

    heap_entry_t top = heap->entries[0];
    heap->size--;

    if (heap->size > 0) {
        heap->entries[0] = heap->entries[heap->size];
        
        // Bubble down
        uint32_t current = 0;
        while (true) {
            uint32_t left = 2 * current + 1;
            uint32_t right = 2 * current + 2;
            uint32_t smallest = current;

            if (left < heap->size && heap->entries[left].key < heap->entries[smallest].key) {
                smallest = left;
            }
            if (right < heap->size && heap->entries[right].key < heap->entries[smallest].key) {
                smallest = right;
            }

            if (smallest != current) {
                swap_entries(&heap->entries[current], &heap->entries[smallest]);
                current = smallest;
            } else {
                break;
            }
        }
    }

    return top;
}
