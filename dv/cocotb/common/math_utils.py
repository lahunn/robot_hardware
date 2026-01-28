import math
import numpy as np

try:
    import pybullet as p
except ImportError:
    p = None


def float_to_q2_14(val):
    """
    Converts a float to Q2.14 16-bit signed integer.
    Range: [-2.0, 2.0 - 2^-14]
    """
    limit = 2.0
    val = max(-limit, min(val, limit - (2**-14)))
    int_val = int(val * (2**14))
    return int_val & 0xFFFF


def q2_14_to_float(val):
    """
    Converts a Q2.14 16-bit signed integer to float.
    """
    # Sign extension
    if val >= 0x8000:
        val -= 0x10000
    return val / (2.0**14)


def float_to_q3_13(val):
    """
    Converts a float to Q3.13 16-bit signed integer.
    Range: [-4.0, 4.0 - 2^-13]
    """
    limit = 4.0
    val = max(-limit, min(val, limit - (2**-13)))
    int_val = int(val * (2**13))
    return int_val & 0xFFFF


def q3_13_to_float(val):
    """
    Converts a Q3.13 16-bit signed integer to float.
    """
    # Sign extension
    if val >= 0x8000:
        val -= 0x10000
    return val / (2.0**13)


def check_close(val, expected, tolerance=1e-3, msg=""):
    assert abs(val - expected) < tolerance, (
        f"{msg}: val={val}, expected={expected}, diff={abs(val - expected)}"
    )


def get_matrix(pos, quat):
    """
    Constructs a 4x4 homogenous transformation matrix from position and quaternion.
    Requires pybullet.
    """
    if p is None:
        raise ImportError("pybullet is required for get_matrix")

    m = np.eye(4)
    m[:3, :3] = np.array(p.getMatrixFromQuaternion(quat)).reshape(3, 3)
    m[:3, 3] = pos
    return m


def matrix_to_rot_id(R):
    """
    Maps a 3x3 rotation matrix to the SGU's rot_id (0-23).
    Corresponds to the 24 standard orthogonal rotations (Sym(cube)).
    """
    # Standard Orthogonal Matrices
    # ID 0: Identity
    if np.allclose(R, np.eye(3), atol=1e-3):
        return 0

    # ID 1: RX 90
    m = np.array([[1, 0, 0], [0, 0, -1], [0, 1, 0]])
    if np.allclose(R, m, atol=1e-3):
        return 1
    # ID 2: RX 180
    m = np.array([[1, 0, 0], [0, -1, 0], [0, 0, -1]])
    if np.allclose(R, m, atol=1e-3):
        return 2
    # ID 3: RX 270
    m = np.array([[1, 0, 0], [0, 0, 1], [0, -1, 0]])
    if np.allclose(R, m, atol=1e-3):
        return 3

    # ID 4: RY 90
    m = np.array([[0, 0, 1], [0, 1, 0], [-1, 0, 0]])
    if np.allclose(R, m, atol=1e-3):
        return 4
    # ID 5: RY 180
    m = np.array([[-1, 0, 0], [0, 1, 0], [0, 0, -1]])
    if np.allclose(R, m, atol=1e-3):
        return 5
    # ID 6: RY 270
    m = np.array([[0, 0, -1], [0, 1, 0], [1, 0, 0]])
    if np.allclose(R, m, atol=1e-3):
        return 6

    # ID 7: RZ 90
    m = np.array([[0, -1, 0], [1, 0, 0], [0, 0, 1]])
    if np.allclose(R, m, atol=1e-3):
        return 7
    # ID 8: RZ 180
    m = np.array([[-1, 0, 0], [0, -1, 0], [0, 0, 1]])
    if np.allclose(R, m, atol=1e-3):
        return 8
    # ID 9: RZ 270
    m = np.array([[0, 1, 0], [-1, 0, 0], [0, 0, 1]])
    if np.allclose(R, m, atol=1e-3):
        return 9

    # Face Diagonals (180 deg)
    # ID 10: X <-> Y, Z->-Z
    m = np.array([[0, 1, 0], [1, 0, 0], [0, 0, -1]])
    if np.allclose(R, m, atol=1e-3):
        return 10
    # ID 11: X <-> Z, Y->-Y
    m = np.array([[0, 0, 1], [0, -1, 0], [1, 0, 0]])
    if np.allclose(R, m, atol=1e-3):
        return 11
    # ID 12: Y <-> Z, X->-X
    m = np.array([[-1, 0, 0], [0, 0, 1], [0, 1, 0]])
    if np.allclose(R, m, atol=1e-3):
        return 12
    # ID 13: X <-> -Y, Z->-Z
    m = np.array([[0, -1, 0], [-1, 0, 0], [0, 0, -1]])
    if np.allclose(R, m, atol=1e-3):
        return 13
    # ID 14: X <-> -Z, Y->-Y
    m = np.array([[0, 0, -1], [0, -1, 0], [-1, 0, 0]])
    if np.allclose(R, m, atol=1e-3):
        return 14
    # ID 15: Y <-> -Z, X->-X
    m = np.array([[-1, 0, 0], [0, 0, -1], [0, -1, 0]])
    if np.allclose(R, m, atol=1e-3):
        return 15

    # Body Diagonals (120 deg)
    # ID 16: X->Y->Z->X
    m = np.array([[0, 0, 1], [1, 0, 0], [0, 1, 0]])
    if np.allclose(R, m, atol=1e-3):
        return 16
    # ID 17: X->Z->Y->X
    m = np.array([[0, 1, 0], [0, 0, 1], [1, 0, 0]])
    if np.allclose(R, m, atol=1e-3):
        return 17
    # ID 18
    m = np.array([[0, -1, 0], [0, 0, 1], [-1, 0, 0]])
    if np.allclose(R, m, atol=1e-3):
        return 18
    # ID 19
    m = np.array([[0, 0, -1], [1, 0, 0], [0, -1, 0]])
    if np.allclose(R, m, atol=1e-3):
        return 19
    # ID 20
    m = np.array([[0, 1, 0], [0, 0, -1], [-1, 0, 0]])
    if np.allclose(R, m, atol=1e-3):
        return 20
    # ID 21
    m = np.array([[0, 0, 1], [-1, 0, 0], [0, -1, 0]])
    if np.allclose(R, m, atol=1e-3):
        return 21
    # ID 22
    m = np.array([[0, -1, 0], [0, 0, -1], [1, 0, 0]])
    if np.allclose(R, m, atol=1e-3):
        return 22
    # ID 23
    m = np.array([[0, 0, -1], [-1, 0, 0], [0, 1, 0]])
    if np.allclose(R, m, atol=1e-3):
        return 23

    return 0  # Fallback
