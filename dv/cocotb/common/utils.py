"""
Common Utilities for S-COPU Verification.
Refactored to delegate to specific configuration modules.
"""

from math_utils import (
    float_to_q2_14,
    q2_14_to_float,
    float_to_q3_13,
    q3_13_to_float,
    check_close,
    get_matrix,
    matrix_to_rot_id,
)

from dem_config import (
    configure_dem,
    generate_octree_data,
    load_hex_file,
    configure_dem_via_port,
)

from llut_config import (
    pack_llut_entry,
    configure_llut_entry,
    configure_llut_entry_via_port,
)

from sgu_config import (
    pack_sphere_geom,
    pack_link_params,
    configure_sgu_geom,
    configure_sgu_geom_via_port,
    configure_link_params,
    configure_link_params_via_port,
)