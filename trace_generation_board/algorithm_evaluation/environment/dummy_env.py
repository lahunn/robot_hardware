
import numpy as np

class DummyEnv:
    def __init__(self, dim=7):
        self.config_dim = dim
        self.bound = [(-np.pi, np.pi) for _ in range(dim)]
        self.init_state = np.zeros(dim)
        self.goal_state = np.ones(dim)
        self._colls = 0

    def _state_fp_probe(self, state):
        self._colls += 1
        return True, {}, []

    def _edge_fp_probe(self, state1, state2):
        self._colls += 1
        return True, {}, []
        
    def collision_check_count(self):
        return self._colls
