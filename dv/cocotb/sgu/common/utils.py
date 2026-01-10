import math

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
    assert abs(val - expected) < tolerance, f"{msg}: val={val}, expected={expected}, diff={abs(val-expected)}"
