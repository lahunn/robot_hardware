import numpy as np
import math
import heapq
import time
from time import time
from trace_generation_board.algorithm_evaluation.environment.timer import Timer
import pickle
import os
import asyncio

INF = float("inf")

class BITStar:
    def __init__(
        self,
        environment,
        maxIter=5,
        plot_flag=False,
        batch_size=200,
        T=1000,
        sampling=None,
        timer=None,
    ):
        if timer is None:
            self.timer = Timer()
        else:
            self.timer = timer

        self.env = environment

        start, goal, bounds = (
            tuple(environment.init_state),
            tuple(environment.goal_state),
            environment.bound,
        )

        self.start = start
        self.goal = goal
        self.bounds = np.array(bounds).reshape((2, -1)).T
        self.ranges = self.bounds[:, 1] - self.bounds[:, 0]
        self.dimension = environment.config_dim

        self.vertices = []
        self.edges = dict()  # key = point, value = parent
        self.g_scores = dict()

        self.samples = []
        self.vertex_queue = []
        self.edge_queue = []
        self.old_vertices = set()

        self.maxIter = maxIter
        self.r = INF
        self.batch_size = batch_size
        self.T, self.T_max = 0, T
        self.eta = 1.1 

        self.c_min = self.distance(self.start, self.goal)
        self.center_point = None
        self.C = None

        if sampling is None:
            self.sampling = self.informed_sample
        else:
            self.sampling = sampling

        self.n_collision_points = 0
        self.n_free_points = 2
        self.edge_free_checks = 0
        print("[INFO] BITStar initialized (Headless Mode)")

    def setup_planning(self):
        self.samples.append(self.goal)
        self.g_scores[self.goal] = INF
        self.vertices.append(self.start)
        self.g_scores[self.start] = 0
        self.informed_sample_init()
        self.r = self.radius_init()
        return self.r

    def radius_init(self):
        n = self.dimension
        unit_ball_volume = np.pi ** (n / 2.0) / math.gamma(n / 2.0 + 1)
        volume = (
            np.abs(np.prod(self.ranges))
            * self.n_free_points
            / (self.n_collision_points + self.n_free_points)
        )
        gamma = (1.0 + 1.0 / n) * volume / unit_ball_volume
        radius_constant = 2 * self.eta * (gamma ** (1.0 / n))
        return radius_constant

    def informed_sample_init(self):
        self.center_point = np.array(
            [(self.start[i] + self.goal[i]) / 2.0 for i in range(self.dimension)]
        )
        a_1 = (np.array(self.goal) - np.array(self.start)) / self.c_min
        id1_t = np.array([1.0] * self.dimension)
        M = np.dot(a_1.reshape((-1, 1)), id1_t.reshape((1, -1)))
        U, S, Vh = np.linalg.svd(M, 1, 1)
        self.C = np.dot(
            np.dot(
                U,
                np.diag(
                    [1] * (self.dimension - 1)
                    + [np.linalg.det(U) * np.linalg.det(np.transpose(Vh))]
                ),
            ),
            Vh,
        )

    def sample_unit_ball(self):
        u = np.random.normal(0, 1, self.dimension)
        norm = np.sum(u**2) ** (0.5)
        r = np.random.random() ** (1.0 / self.dimension)
        return r * u / norm

    async def informed_sample(self, c_best, sample_num, vertices, deadline=None):
        if c_best < float("inf"):
            c_b = math.sqrt(c_best**2 - self.c_min**2) / 2.0
            r = [c_best / 2.0] + [c_b] * (self.dimension - 1)
            L = np.diag(r)
        sample_array = []
        cur_num = 0
        while cur_num < sample_num:
            if deadline is not None and time() >= deadline:
                break
            if c_best < float("inf"):
                x_ball = self.sample_unit_ball()
                random_point = tuple(np.dot(np.dot(self.C, L), x_ball) + self.center_point)
            else:
                random_point = self.get_random_point()
            
            feas, _, _ = await self.is_point_free(random_point)
            if feas:
                sample_array.append(random_point)
                cur_num += 1
        return sample_array, [], []

    def get_random_point(self):
        point = self.bounds[:, 0] + np.random.random(self.dimension) * self.ranges
        return tuple(point)

    async def is_point_free(self, point):
        res = self.env._state_fp_probe(np.array(point))
        if asyncio.iscoroutine(res):
            result, info, coll = await res
        else:
            result, info, coll = res
        if result: self.n_free_points += 1
        else: self.n_collision_points += 1
        return result, info, coll

    async def is_edge_free(self, edge):
        self.edge_free_checks += 1
        res = self.env._edge_fp_probe(np.array(edge[0]), np.array(edge[1]))
        if asyncio.iscoroutine(res):
            result, info, coll = await res
        else:
            result, info, coll = res
        return result, info, coll

    def get_g_score(self, point):
        if point == self.start: return 0
        if point not in self.edges: return INF
        return self.g_scores.get(point)

    def get_f_score(self, point):
        return self.distance(self.start, point) + self.distance(point, self.goal)

    async def actual_edge_cost(self, point1, point2):
        feas, info, coll = await self.is_edge_free([point1, point2])
        if not feas: return INF, info, coll
        return self.distance(point1, point2), info, coll

    def distance(self, point1, point2):
        return np.linalg.norm(np.array(point1) - np.array(point2))

    def get_edge_value(self, edge):
        return self.get_g_score(edge[0]) + self.distance(edge[0], edge[1]) + self.distance(edge[1], self.goal)

    def get_point_value(self, point):
        return self.get_g_score(point) + self.distance(point, self.goal)

    def bestVertexQueueValue(self):
        return self.vertex_queue[0][0] if self.vertex_queue else INF

    def bestEdgeQueueValue(self):
        return self.edge_queue[0][0] if self.edge_queue else INF

    def prune(self, c_best):
        self.samples = [p for p in self.samples if self.get_f_score(p) < c_best]
        edge_array = list(self.edges.items())
        for point, parent in edge_array:
            if self.get_f_score(point) > c_best or self.get_f_score(parent) > c_best:
                self.edges.pop(point)
        self.vertices = [p for p in self.vertices if self.get_f_score(p) <= c_best]

    def expand_vertex(self, point):
        self.timer.start()
        neigbors_sample = [s for s in self.samples if self.distance(point, s) <= self.r]
        self.timer.finish(Timer.NN)

        self.timer.start()
        for neighbor in neigbors_sample:
            if self.get_f_score(point) < self.g_scores[self.goal]:
                heapq.heappush(self.edge_queue, (self.get_edge_value((point, neighbor)), (point, neighbor)))

        if point not in self.old_vertices:
            neigbors_vertex = [v for v in self.vertices if self.distance(point, v) <= self.r]
            for neighbor in neigbors_vertex:
                if neighbor not in self.edges or point != self.edges.get(neighbor):
                    if self.get_f_score(neighbor) < self.g_scores[self.goal]:
                        if self.get_g_score(point) + self.distance(point, neighbor) < self.get_g_score(neighbor):
                            heapq.heappush(self.edge_queue, (self.get_edge_value((point, neighbor)), (point, neighbor)))
        self.timer.finish(Timer.EXPAND)

    async def plan(self, pathLengthLimit, refine_time_budget=10, time_budget=INF, dump_log=False):
        self.setup_planning()
        init_time = time()
        deadline = None if time_budget == INF else init_time + time_budget
        
        while self.T < self.T_max and (deadline is None or time() < deadline):
            if not self.vertex_queue and not self.edge_queue:
                c_best = self.g_scores[self.goal]
                self.prune(c_best)
                sample_temp, _, _ = await self.sampling(c_best, self.batch_size, self.vertices, deadline=deadline)
                self.samples.extend(sample_temp)
                self.T += self.batch_size
                self.old_vertices = set(self.vertices)
                self.vertex_queue = [(self.get_point_value(p), p) for p in self.vertices]
                heapq.heapify(self.vertex_queue)
                q = len(self.vertices) + len(self.samples)
                self.r = self.radius_init() * ((math.log(q) / q) ** (1.0 / self.dimension))

            while self.vertex_queue and self.bestVertexQueueValue() <= self.bestEdgeQueueValue():
                _, point = heapq.heappop(self.vertex_queue)
                self.expand_vertex(point)

            if not self.edge_queue: continue
            _, bestEdge = heapq.heappop(self.edge_queue)

            if self.get_edge_value(bestEdge) < self.g_scores[self.goal]:
                actual_cost, _, _ = await self.actual_edge_cost(bestEdge[0], bestEdge[1])
                if self.get_g_score(bestEdge[0]) + actual_cost + self.distance(bestEdge[1], self.goal) < self.g_scores[self.goal]:
                    if self.get_g_score(bestEdge[0]) + actual_cost < self.get_g_score(bestEdge[1]):
                        self.g_scores[bestEdge[1]] = self.get_g_score(bestEdge[0]) + actual_cost
                        self.edges[bestEdge[1]] = bestEdge[0]
                        if bestEdge[1] not in self.vertices:
                            self.samples.remove(bestEdge[1])
                            self.vertices.append(bestEdge[1])
                            heapq.heappush(self.vertex_queue, (self.get_point_value(bestEdge[1]), bestEdge[1]))
            else:
                self.vertex_queue, self.edge_queue = [], []

            if self.g_scores[self.goal] < pathLengthLimit and (time() - init_time > refine_time_budget):
                break

        success = self.g_scores[self.goal] != INF
        path = []
        if success:
            path.append(self.goal)
            curr = self.goal
            while curr != self.start:
                curr = self.edges[curr]
                path.append(curr)
            path.reverse()
            
        return {
            "success": success,
            "path": path,
            "cost": self.g_scores[self.goal],
            "collision_checks": self.env.collision_check_count(),
            "total_time": time() - init_time
        }
