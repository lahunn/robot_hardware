// =============================================================================
// File: dut_type_check.sv
// Description: Dummy DUT to expose types for Cocotb width verification
// =============================================================================

module dut_type_check (
    input logic clk
);

    import scopu_pkg::*;

    // Instantiate signals of each type so they are preserved
    joint_angles_t  sig_joint_angles;
    pose_t          sig_pose;
    sphere_geo_t    sig_sphere_geo;
    pred_packet_t   sig_pred_packet;
    cdu_task_t      sig_cdu_task;
    result_t        sig_result;
    octree_node_t   sig_octree_node;
    aabb_t          sig_aabb;

    // Assign them to something to prevent optimization (though usually not needed for simple inspection)
    always_ff @(posedge clk) begin
        sig_joint_angles <= '0;
        sig_pose <= '0;
        sig_sphere_geo <= '0;
        sig_pred_packet <= '0;
        sig_cdu_task <= '0;
        sig_result <= '0;
        sig_octree_node <= '0;
        sig_aabb <= '0;
    end

endmodule
