import numpy as np
import pickle
import os

class ProblemManager:
    """
    Minimal ProblemManager for trace_generation_board.
    Avoids dependencies on curobo, cocotb, or other heavy packages.
    """
    def __init__(self, map_file=None):
        self.map_file = map_file
        self.problems = None
        if map_file:
            self.load_problems(map_file)

    def load_problems(self, map_file):
        if not os.path.exists(map_file):
            raise FileNotFoundError(f"Problem file not found: {map_file}")
        with open(map_file, "rb") as f:
            self.problems = pickle.load(f)
        print(f"[INFO] Loaded {len(self.problems)} problems from {map_file}")

    def init_new_problem(self, index):
        if self.problems is None:
            raise ValueError("No problems loaded.")
        if index >= len(self.problems):
            raise ValueError(f"Index {index} out of range ({len(self.problems)})")
        
        # Standard format: (obstacles, start, goal, path)
        # obstacles: list of (halfExtents, position)
        prob_data = self.problems[index]
        obstacles, start, goal = prob_data[:3]
        
        return {
            'obstacles': obstacles,
            'start': np.array(start, dtype=np.float64),
            'goal': np.array(goal, dtype=np.float64)
        }
