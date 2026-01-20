import random
import sys
import os

# Add current directory to path to import gen_scopu_octree
sys.path.append(os.path.dirname(os.path.abspath(__file__)))

from gen_scopu_octree import generate_octree

def find_compact_obstacles():
    print("Searching for obstacles that fit within 256 nodes...")
    
    for i in range(1000):
        # Try random variations of the original obstacles
        # Original: ([0.4, 0.4, 0.4], [0.1, 0.1, 0.1]), ([0.5, 0.0, 0.4], [0.1, 0.1, 0.1])
        
        # We keep them relatively small to minimize nodes
        obs1_pos = [random.uniform(0.3, 0.6), random.uniform(0.3, 0.6), random.uniform(0.3, 0.6)]
        obs1_size = [random.uniform(0.05, 0.15) for _ in range(3)]
        
        obs2_pos = [random.uniform(0.4, 0.7), random.uniform(-0.1, 0.1), random.uniform(0.3, 0.6)]
        obs2_size = [random.uniform(0.05, 0.15) for _ in range(3)]
        
        obstacles = [(obs1_pos, obs1_size), (obs2_pos, obs2_size)]
        
        try:
            octree_data = generate_octree(obstacles)
            node_count = len(octree_data)
            
            if node_count <= 256 and node_count > 10:
                print(f"Found solution at iteration {i}!")
                print(f"Node Count: {node_count}")
                print(f"Obstacles: {obstacles}")
                # Save to hex file
                with open("octree_map.hex", "w") as f:
                    for word in octree_data:
                        f.write(word + "\n")
                print("Saved octree to octree_map.hex")
                return obstacles
        except Exception as e:
            continue
            
    print("Failed to find compact obstacles.")
    return None

if __name__ == "__main__":
    find_compact_obstacles()
