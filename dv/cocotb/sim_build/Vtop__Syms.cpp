// Verilated -*- C++ -*-
// DESCRIPTION: Verilator output: Symbol table implementation internals

#include "Vtop__pch.h"
#include "Vtop.h"
#include "Vtop___024root.h"
#include "Vtop_scopu_pkg.h"

// FUNCTIONS
Vtop__Syms::~Vtop__Syms()
{

    // Tear down scope hierarchy
    __Vhier.remove(0, &__Vscope_scopu_pkg);
    __Vhier.remove(0, &__Vscope_sphere_gen_top);
    __Vhier.remove(&__Vscope_sphere_gen_top, &__Vscope_sphere_gen_top__u_fk_engine);
    __Vhier.remove(&__Vscope_sphere_gen_top, &__Vscope_sphere_gen_top__u_local_geom_sram);
    __Vhier.remove(&__Vscope_sphere_gen_top, &__Vscope_sphere_gen_top__u_parallel_transform_engine);
    __Vhier.remove(&__Vscope_sphere_gen_top__u_local_geom_sram, &__Vscope_sphere_gen_top__u_local_geom_sram__unnamedblk1);
    __Vhier.remove(&__Vscope_sphere_gen_top__u_parallel_transform_engine, &__Vscope_sphere_gen_top__u_parallel_transform_engine__unnamedblk1);
    __Vhier.remove(&__Vscope_sphere_gen_top__u_parallel_transform_engine, &__Vscope_sphere_gen_top__u_parallel_transform_engine__unnamedblk2);

}

Vtop__Syms::Vtop__Syms(VerilatedContext* contextp, const char* namep, Vtop* modelp)
    : VerilatedSyms{contextp}
    // Setup internal state of the Syms class
    , __Vm_modelp{modelp}
    // Setup module instances
    , TOP{this, namep}
    , TOP__scopu_pkg{this, Verilated::catName(namep, "scopu_pkg")}
{
        // Check resources
        Verilated::stackCheck(283);
    // Configure time unit / time precision
    _vm_contextp__->timeunit(-9);
    _vm_contextp__->timeprecision(-12);
    // Setup each module's pointers to their submodules
    TOP.__PVT__scopu_pkg = &TOP__scopu_pkg;
    // Setup each module's pointer back to symbol table (for public functions)
    TOP.__Vconfigure(true);
    TOP__scopu_pkg.__Vconfigure(true);
    // Setup scopes
    __Vscope_TOP.configure(this, name(), "TOP", "TOP", "<null>", 0, VerilatedScope::SCOPE_OTHER);
    __Vscope_scopu_pkg.configure(this, name(), "scopu_pkg", "scopu_pkg", "scopu_pkg", -9, VerilatedScope::SCOPE_PACKAGE);
    __Vscope_sphere_gen_top.configure(this, name(), "sphere_gen_top", "sphere_gen_top", "sphere_gen_top", -9, VerilatedScope::SCOPE_MODULE);
    __Vscope_sphere_gen_top__u_fk_engine.configure(this, name(), "sphere_gen_top.u_fk_engine", "u_fk_engine", "fk_engine", -9, VerilatedScope::SCOPE_MODULE);
    __Vscope_sphere_gen_top__u_local_geom_sram.configure(this, name(), "sphere_gen_top.u_local_geom_sram", "u_local_geom_sram", "local_geom_sram", -9, VerilatedScope::SCOPE_MODULE);
    __Vscope_sphere_gen_top__u_local_geom_sram__unnamedblk1.configure(this, name(), "sphere_gen_top.u_local_geom_sram.unnamedblk1", "unnamedblk1", "<null>", -9, VerilatedScope::SCOPE_OTHER);
    __Vscope_sphere_gen_top__u_parallel_transform_engine.configure(this, name(), "sphere_gen_top.u_parallel_transform_engine", "u_parallel_transform_engine", "parallel_transform_engine", -9, VerilatedScope::SCOPE_MODULE);
    __Vscope_sphere_gen_top__u_parallel_transform_engine__unnamedblk1.configure(this, name(), "sphere_gen_top.u_parallel_transform_engine.unnamedblk1", "unnamedblk1", "<null>", -9, VerilatedScope::SCOPE_OTHER);
    __Vscope_sphere_gen_top__u_parallel_transform_engine__unnamedblk2.configure(this, name(), "sphere_gen_top.u_parallel_transform_engine.unnamedblk2", "unnamedblk2", "<null>", -9, VerilatedScope::SCOPE_OTHER);

    // Set up scope hierarchy
    __Vhier.add(0, &__Vscope_scopu_pkg);
    __Vhier.add(0, &__Vscope_sphere_gen_top);
    __Vhier.add(&__Vscope_sphere_gen_top, &__Vscope_sphere_gen_top__u_fk_engine);
    __Vhier.add(&__Vscope_sphere_gen_top, &__Vscope_sphere_gen_top__u_local_geom_sram);
    __Vhier.add(&__Vscope_sphere_gen_top, &__Vscope_sphere_gen_top__u_parallel_transform_engine);
    __Vhier.add(&__Vscope_sphere_gen_top__u_local_geom_sram, &__Vscope_sphere_gen_top__u_local_geom_sram__unnamedblk1);
    __Vhier.add(&__Vscope_sphere_gen_top__u_parallel_transform_engine, &__Vscope_sphere_gen_top__u_parallel_transform_engine__unnamedblk1);
    __Vhier.add(&__Vscope_sphere_gen_top__u_parallel_transform_engine, &__Vscope_sphere_gen_top__u_parallel_transform_engine__unnamedblk2);

    // Setup export functions
    for (int __Vfinal = 0; __Vfinal < 2; ++__Vfinal) {
        __Vscope_TOP.varInsert(__Vfinal,"angles_data_i", &(TOP.angles_data_i), false, VLVT_WDATA,VLVD_IN|VLVF_PUB_RW,0,1 ,111,0);
        __Vscope_TOP.varInsert(__Vfinal,"angles_ready_o", &(TOP.angles_ready_o), false, VLVT_UINT8,VLVD_OUT|VLVF_PUB_RW,0,0);
        __Vscope_TOP.varInsert(__Vfinal,"angles_valid_i", &(TOP.angles_valid_i), false, VLVT_UINT8,VLVD_IN|VLVF_PUB_RW,0,0);
        __Vscope_TOP.varInsert(__Vfinal,"cfg_addr_i", &(TOP.cfg_addr_i), false, VLVT_UINT16,VLVD_IN|VLVF_PUB_RW,0,1 ,11,0);
        __Vscope_TOP.varInsert(__Vfinal,"cfg_wdata_i", &(TOP.cfg_wdata_i), false, VLVT_UINT32,VLVD_IN|VLVF_PUB_RW,0,1 ,31,0);
        __Vscope_TOP.varInsert(__Vfinal,"cfg_we_i", &(TOP.cfg_we_i), false, VLVT_UINT8,VLVD_IN|VLVF_PUB_RW,0,0);
        __Vscope_TOP.varInsert(__Vfinal,"clk", &(TOP.clk), false, VLVT_UINT8,VLVD_IN|VLVF_PUB_RW,0,0);
        __Vscope_TOP.varInsert(__Vfinal,"ready_i", &(TOP.ready_i), false, VLVT_UINT8,VLVD_IN|VLVF_PUB_RW,0,0);
        __Vscope_TOP.varInsert(__Vfinal,"rst_n", &(TOP.rst_n), false, VLVT_UINT8,VLVD_IN|VLVF_PUB_RW,0,0);
        __Vscope_TOP.varInsert(__Vfinal,"sphere_data_o", &(TOP.sphere_data_o), false, VLVT_WDATA,VLVD_OUT|VLVF_PUB_RW,0,2 ,3,0 ,74,0);
        __Vscope_TOP.varInsert(__Vfinal,"sphere_valid_o", &(TOP.sphere_valid_o), false, VLVT_UINT8,VLVD_OUT|VLVF_PUB_RW,0,0);
        __Vscope_scopu_pkg.varInsert(__Vfinal,"CHT_ADDR_W", const_cast<void*>(static_cast<const void*>(&(TOP__scopu_pkg.CHT_ADDR_W))), true, VLVT_UINT32,VLVD_NODIR|VLVF_PUB_RW|VLVF_DPI_CLAY,0,1 ,31,0);
        __Vscope_scopu_pkg.varInsert(__Vfinal,"CHT_DEPTH", const_cast<void*>(static_cast<const void*>(&(TOP__scopu_pkg.CHT_DEPTH))), true, VLVT_UINT32,VLVD_NODIR|VLVF_PUB_RW|VLVF_DPI_CLAY,0,1 ,31,0);
        __Vscope_scopu_pkg.varInsert(__Vfinal,"JOINT_DOF", const_cast<void*>(static_cast<const void*>(&(TOP__scopu_pkg.JOINT_DOF))), true, VLVT_UINT32,VLVD_NODIR|VLVF_PUB_RW|VLVF_DPI_CLAY,0,1 ,31,0);
        __Vscope_scopu_pkg.varInsert(__Vfinal,"LINK_IDX_W", const_cast<void*>(static_cast<const void*>(&(TOP__scopu_pkg.LINK_IDX_W))), true, VLVT_UINT32,VLVD_NODIR|VLVF_PUB_RW|VLVF_DPI_CLAY,0,1 ,31,0);
        __Vscope_scopu_pkg.varInsert(__Vfinal,"MAX_LINKS", const_cast<void*>(static_cast<const void*>(&(TOP__scopu_pkg.MAX_LINKS))), true, VLVT_UINT32,VLVD_NODIR|VLVF_PUB_RW|VLVF_DPI_CLAY,0,1 ,31,0);
        __Vscope_scopu_pkg.varInsert(__Vfinal,"MAX_SPHERES", const_cast<void*>(static_cast<const void*>(&(TOP__scopu_pkg.MAX_SPHERES))), true, VLVT_UINT32,VLVD_NODIR|VLVF_PUB_RW|VLVF_DPI_CLAY,0,1 ,31,0);
        __Vscope_scopu_pkg.varInsert(__Vfinal,"NUM_CDUS", const_cast<void*>(static_cast<const void*>(&(TOP__scopu_pkg.NUM_CDUS))), true, VLVT_UINT32,VLVD_NODIR|VLVF_PUB_RW|VLVF_DPI_CLAY,0,1 ,31,0);
        __Vscope_scopu_pkg.varInsert(__Vfinal,"OCTREE_ADDR_WIDTH", const_cast<void*>(static_cast<const void*>(&(TOP__scopu_pkg.OCTREE_ADDR_WIDTH))), true, VLVT_UINT32,VLVD_NODIR|VLVF_PUB_RW|VLVF_DPI_CLAY,0,1 ,31,0);
        __Vscope_scopu_pkg.varInsert(__Vfinal,"PARALLELISM", const_cast<void*>(static_cast<const void*>(&(TOP__scopu_pkg.PARALLELISM))), true, VLVT_UINT32,VLVD_NODIR|VLVF_PUB_RW|VLVF_DPI_CLAY,0,1 ,31,0);
        __Vscope_scopu_pkg.varInsert(__Vfinal,"SPHERE_IDX_W", const_cast<void*>(static_cast<const void*>(&(TOP__scopu_pkg.SPHERE_IDX_W))), true, VLVT_UINT32,VLVD_NODIR|VLVF_PUB_RW|VLVF_DPI_CLAY,0,1 ,31,0);
        __Vscope_scopu_pkg.varInsert(__Vfinal,"SRAM_WIDTH", const_cast<void*>(static_cast<const void*>(&(TOP__scopu_pkg.SRAM_WIDTH))), true, VLVT_UINT32,VLVD_NODIR|VLVF_PUB_RW|VLVF_DPI_CLAY,0,1 ,31,0);
        __Vscope_scopu_pkg.varInsert(__Vfinal,"VERSION_ID", const_cast<void*>(static_cast<const void*>(&(TOP__scopu_pkg.VERSION_ID))), true, VLVT_UINT32,VLVD_NODIR|VLVF_PUB_RW|VLVF_DPI_CLAY,0,1 ,31,0);
        __Vscope_sphere_gen_top.varInsert(__Vfinal,"angles_data_i", &(TOP.sphere_gen_top__DOT__angles_data_i), false, VLVT_WDATA,VLVD_NODIR|VLVF_PUB_RW,0,1 ,111,0);
        __Vscope_sphere_gen_top.varInsert(__Vfinal,"angles_ready_o", &(TOP.sphere_gen_top__DOT__angles_ready_o), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,0);
        __Vscope_sphere_gen_top.varInsert(__Vfinal,"angles_valid_i", &(TOP.sphere_gen_top__DOT__angles_valid_i), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,0);
        __Vscope_sphere_gen_top.varInsert(__Vfinal,"base_idx_d1", &(TOP.sphere_gen_top__DOT__base_idx_d1), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,1 ,5,0);
        __Vscope_sphere_gen_top.varInsert(__Vfinal,"cfg_addr_i", &(TOP.sphere_gen_top__DOT__cfg_addr_i), false, VLVT_UINT16,VLVD_NODIR|VLVF_PUB_RW,0,1 ,11,0);
        __Vscope_sphere_gen_top.varInsert(__Vfinal,"cfg_wdata_i", &(TOP.sphere_gen_top__DOT__cfg_wdata_i), false, VLVT_UINT32,VLVD_NODIR|VLVF_PUB_RW,0,1 ,31,0);
        __Vscope_sphere_gen_top.varInsert(__Vfinal,"cfg_we_i", &(TOP.sphere_gen_top__DOT__cfg_we_i), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,0);
        __Vscope_sphere_gen_top.varInsert(__Vfinal,"clk", &(TOP.sphere_gen_top__DOT__clk), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,0);
        __Vscope_sphere_gen_top.varInsert(__Vfinal,"current_row", &(TOP.sphere_gen_top__DOT__current_row), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,1 ,5,0);
        __Vscope_sphere_gen_top.varInsert(__Vfinal,"fk_pose_data", &(TOP.sphere_gen_top__DOT__fk_pose_data), false, VLVT_WDATA,VLVD_NODIR|VLVF_PUB_RW,0,1 ,199,0);
        __Vscope_sphere_gen_top.varInsert(__Vfinal,"fk_pose_ready", &(TOP.sphere_gen_top__DOT__fk_pose_ready), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,0);
        __Vscope_sphere_gen_top.varInsert(__Vfinal,"fk_pose_valid", &(TOP.sphere_gen_top__DOT__fk_pose_valid), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,0);
        __Vscope_sphere_gen_top.varInsert(__Vfinal,"global_sphere_cnt", &(TOP.sphere_gen_top__DOT__global_sphere_cnt), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,1 ,5,0);
        __Vscope_sphere_gen_top.varInsert(__Vfinal,"mask_d1", &(TOP.sphere_gen_top__DOT__mask_d1), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,1 ,3,0);
        __Vscope_sphere_gen_top.varInsert(__Vfinal,"next_state", &(TOP.sphere_gen_top__DOT__next_state), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,1 ,1,0);
        __Vscope_sphere_gen_top.varInsert(__Vfinal,"pose_d1", &(TOP.sphere_gen_top__DOT__pose_d1), false, VLVT_WDATA,VLVD_NODIR|VLVF_PUB_RW,0,1 ,199,0);
        __Vscope_sphere_gen_top.varInsert(__Vfinal,"pt_base_idx_in", &(TOP.sphere_gen_top__DOT__pt_base_idx_in), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,1 ,5,0);
        __Vscope_sphere_gen_top.varInsert(__Vfinal,"pt_mask_in", &(TOP.sphere_gen_top__DOT__pt_mask_in), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,1 ,3,0);
        __Vscope_sphere_gen_top.varInsert(__Vfinal,"pt_pose_in", &(TOP.sphere_gen_top__DOT__pt_pose_in), false, VLVT_WDATA,VLVD_NODIR|VLVF_PUB_RW,0,1 ,199,0);
        __Vscope_sphere_gen_top.varInsert(__Vfinal,"pt_spheres_in", &(TOP.sphere_gen_top__DOT__pt_spheres_in), false, VLVT_WDATA,VLVD_NODIR|VLVF_PUB_RW,0,1 ,255,0);
        __Vscope_sphere_gen_top.varInsert(__Vfinal,"pt_valid_in", &(TOP.sphere_gen_top__DOT__pt_valid_in), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,0);
        __Vscope_sphere_gen_top.varInsert(__Vfinal,"ready_i", &(TOP.sphere_gen_top__DOT__ready_i), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,0);
        __Vscope_sphere_gen_top.varInsert(__Vfinal,"remaining_spheres", &(TOP.sphere_gen_top__DOT__remaining_spheres), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,1 ,6,0);
        __Vscope_sphere_gen_top.varInsert(__Vfinal,"rst_n", &(TOP.sphere_gen_top__DOT__rst_n), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,0);
        __Vscope_sphere_gen_top.varInsert(__Vfinal,"sphere_data_o", &(TOP.sphere_gen_top__DOT__sphere_data_o), false, VLVT_WDATA,VLVD_NODIR|VLVF_PUB_RW,0,2 ,3,0 ,74,0);
        __Vscope_sphere_gen_top.varInsert(__Vfinal,"sphere_valid_o", &(TOP.sphere_gen_top__DOT__sphere_valid_o), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,0);
        __Vscope_sphere_gen_top.varInsert(__Vfinal,"spheres_processed", &(TOP.sphere_gen_top__DOT__spheres_processed), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,1 ,5,0);
        __Vscope_sphere_gen_top.varInsert(__Vfinal,"sram_count", &(TOP.sphere_gen_top__DOT__sram_count), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,1 ,5,0);
        __Vscope_sphere_gen_top.varInsert(__Vfinal,"sram_link_id", &(TOP.sphere_gen_top__DOT__sram_link_id), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,1 ,3,0);
        __Vscope_sphere_gen_top.varInsert(__Vfinal,"sram_rdata", &(TOP.sphere_gen_top__DOT__sram_rdata), false, VLVT_WDATA,VLVD_NODIR|VLVF_PUB_RW,0,1 ,255,0);
        __Vscope_sphere_gen_top.varInsert(__Vfinal,"sram_read_req", &(TOP.sphere_gen_top__DOT__sram_read_req), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,0);
        __Vscope_sphere_gen_top.varInsert(__Vfinal,"sram_req_d1", &(TOP.sphere_gen_top__DOT__sram_req_d1), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,0);
        __Vscope_sphere_gen_top.varInsert(__Vfinal,"sram_row_idx", &(TOP.sphere_gen_top__DOT__sram_row_idx), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,1 ,5,0);
        __Vscope_sphere_gen_top.varInsert(__Vfinal,"state", &(TOP.sphere_gen_top__DOT__state), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,1 ,1,0);
        __Vscope_sphere_gen_top__u_fk_engine.varInsert(__Vfinal,"angles_i", &(TOP.sphere_gen_top__DOT__u_fk_engine__DOT__angles_i), false, VLVT_WDATA,VLVD_NODIR|VLVF_PUB_RW,0,1 ,111,0);
        __Vscope_sphere_gen_top__u_fk_engine.varInsert(__Vfinal,"clk", &(TOP.sphere_gen_top__DOT__u_fk_engine__DOT__clk), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,0);
        __Vscope_sphere_gen_top__u_fk_engine.varInsert(__Vfinal,"link_cnt", &(TOP.sphere_gen_top__DOT__u_fk_engine__DOT__link_cnt), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,1 ,3,0);
        __Vscope_sphere_gen_top__u_fk_engine.varInsert(__Vfinal,"next_state", &(TOP.sphere_gen_top__DOT__u_fk_engine__DOT__next_state), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,1 ,1,0);
        __Vscope_sphere_gen_top__u_fk_engine.varInsert(__Vfinal,"pose_data_o", &(TOP.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o), false, VLVT_WDATA,VLVD_NODIR|VLVF_PUB_RW,0,1 ,199,0);
        __Vscope_sphere_gen_top__u_fk_engine.varInsert(__Vfinal,"pose_out", &(TOP.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out), false, VLVT_WDATA,VLVD_NODIR|VLVF_PUB_RW,0,1 ,199,0);
        __Vscope_sphere_gen_top__u_fk_engine.varInsert(__Vfinal,"pose_ready_i", &(TOP.sphere_gen_top__DOT__u_fk_engine__DOT__pose_ready_i), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,0);
        __Vscope_sphere_gen_top__u_fk_engine.varInsert(__Vfinal,"pose_valid", &(TOP.sphere_gen_top__DOT__u_fk_engine__DOT__pose_valid), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,0);
        __Vscope_sphere_gen_top__u_fk_engine.varInsert(__Vfinal,"pose_valid_o", &(TOP.sphere_gen_top__DOT__u_fk_engine__DOT__pose_valid_o), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,0);
        __Vscope_sphere_gen_top__u_fk_engine.varInsert(__Vfinal,"ready_o", &(TOP.sphere_gen_top__DOT__u_fk_engine__DOT__ready_o), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,0);
        __Vscope_sphere_gen_top__u_fk_engine.varInsert(__Vfinal,"rst_n", &(TOP.sphere_gen_top__DOT__u_fk_engine__DOT__rst_n), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,0);
        __Vscope_sphere_gen_top__u_fk_engine.varInsert(__Vfinal,"state", &(TOP.sphere_gen_top__DOT__u_fk_engine__DOT__state), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,1 ,1,0);
        __Vscope_sphere_gen_top__u_fk_engine.varInsert(__Vfinal,"valid_i", &(TOP.sphere_gen_top__DOT__u_fk_engine__DOT__valid_i), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,0);
        __Vscope_sphere_gen_top__u_local_geom_sram.varInsert(__Vfinal,"abs_row_addr", &(TOP.sphere_gen_top__DOT__u_local_geom_sram__DOT__abs_row_addr), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,1 ,3,0);
        __Vscope_sphere_gen_top__u_local_geom_sram.varInsert(__Vfinal,"asm_buf", &(TOP.sphere_gen_top__DOT__u_local_geom_sram__DOT__asm_buf), false, VLVT_WDATA,VLVD_NODIR|VLVF_PUB_RW,0,1 ,255,0);
        __Vscope_sphere_gen_top__u_local_geom_sram.varInsert(__Vfinal,"asm_ptr", &(TOP.sphere_gen_top__DOT__u_local_geom_sram__DOT__asm_ptr), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,1 ,2,0);
        __Vscope_sphere_gen_top__u_local_geom_sram.varInsert(__Vfinal,"cfg_addr_i", &(TOP.sphere_gen_top__DOT__u_local_geom_sram__DOT__cfg_addr_i), false, VLVT_UINT16,VLVD_NODIR|VLVF_PUB_RW,0,1 ,11,0);
        __Vscope_sphere_gen_top__u_local_geom_sram.varInsert(__Vfinal,"cfg_wdata_i", &(TOP.sphere_gen_top__DOT__u_local_geom_sram__DOT__cfg_wdata_i), false, VLVT_UINT32,VLVD_NODIR|VLVF_PUB_RW,0,1 ,31,0);
        __Vscope_sphere_gen_top__u_local_geom_sram.varInsert(__Vfinal,"cfg_we_i", &(TOP.sphere_gen_top__DOT__u_local_geom_sram__DOT__cfg_we_i), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,0);
        __Vscope_sphere_gen_top__u_local_geom_sram.varInsert(__Vfinal,"clk", &(TOP.sphere_gen_top__DOT__u_local_geom_sram__DOT__clk), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,0);
        __Vscope_sphere_gen_top__u_local_geom_sram.varInsert(__Vfinal,"count_o", &(TOP.sphere_gen_top__DOT__u_local_geom_sram__DOT__count_o), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,1 ,5,0);
        __Vscope_sphere_gen_top__u_local_geom_sram.varInsert(__Vfinal,"current_entry", &(TOP.sphere_gen_top__DOT__u_local_geom_sram__DOT__current_entry), false, VLVT_UINT16,VLVD_NODIR|VLVF_PUB_RW,0,1 ,9,0);
        __Vscope_sphere_gen_top__u_local_geom_sram.varInsert(__Vfinal,"link_id_i", &(TOP.sphere_gen_top__DOT__u_local_geom_sram__DOT__link_id_i), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,1 ,3,0);
        __Vscope_sphere_gen_top__u_local_geom_sram.varInsert(__Vfinal,"llut", &(TOP.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut), false, VLVT_WDATA,VLVD_NODIR|VLVF_PUB_RW,0,2 ,15,0 ,9,0);
        __Vscope_sphere_gen_top__u_local_geom_sram.varInsert(__Vfinal,"mem", &(TOP.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem), false, VLVT_WDATA,VLVD_NODIR|VLVF_PUB_RW,1,1 ,15,0 ,255,0);
        __Vscope_sphere_gen_top__u_local_geom_sram.varInsert(__Vfinal,"rdata_o", &(TOP.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o), false, VLVT_WDATA,VLVD_NODIR|VLVF_PUB_RW,0,1 ,255,0);
        __Vscope_sphere_gen_top__u_local_geom_sram.varInsert(__Vfinal,"read_req_i", &(TOP.sphere_gen_top__DOT__u_local_geom_sram__DOT__read_req_i), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,0);
        __Vscope_sphere_gen_top__u_local_geom_sram.varInsert(__Vfinal,"row_idx_i", &(TOP.sphere_gen_top__DOT__u_local_geom_sram__DOT__row_idx_i), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,1 ,5,0);
        __Vscope_sphere_gen_top__u_local_geom_sram.varInsert(__Vfinal,"rst_n", &(TOP.sphere_gen_top__DOT__u_local_geom_sram__DOT__rst_n), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,0);
        __Vscope_sphere_gen_top__u_local_geom_sram.varInsert(__Vfinal,"sram_we", &(TOP.sphere_gen_top__DOT__u_local_geom_sram__DOT__sram_we), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,0);
        __Vscope_sphere_gen_top__u_local_geom_sram.varInsert(__Vfinal,"sram_wr_addr", &(TOP.sphere_gen_top__DOT__u_local_geom_sram__DOT__sram_wr_addr), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,1 ,3,0);
        __Vscope_sphere_gen_top__u_local_geom_sram__unnamedblk1.varInsert(__Vfinal,"i", &(TOP.sphere_gen_top__DOT__u_local_geom_sram__DOT__unnamedblk1__DOT__i), false, VLVT_UINT32,VLVD_NODIR|VLVF_PUB_RW|VLVF_DPI_CLAY,0,1 ,31,0);
        __Vscope_sphere_gen_top__u_parallel_transform_engine.varInsert(__Vfinal,"base_sphere_idx_i", &(TOP.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__base_sphere_idx_i), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,1 ,5,0);
        __Vscope_sphere_gen_top__u_parallel_transform_engine.varInsert(__Vfinal,"clk", &(TOP.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__clk), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,0);
        __Vscope_sphere_gen_top__u_parallel_transform_engine.varInsert(__Vfinal,"local_spheres", &(TOP.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres), false, VLVT_WDATA,VLVD_NODIR|VLVF_PUB_RW,0,2 ,3,0 ,63,0);
        __Vscope_sphere_gen_top__u_parallel_transform_engine.varInsert(__Vfinal,"local_spheres_i", &(TOP.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres_i), false, VLVT_WDATA,VLVD_NODIR|VLVF_PUB_RW,0,1 ,255,0);
        __Vscope_sphere_gen_top__u_parallel_transform_engine.varInsert(__Vfinal,"pose_i", &(TOP.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i), false, VLVT_WDATA,VLVD_NODIR|VLVF_PUB_RW,0,1 ,199,0);
        __Vscope_sphere_gen_top__u_parallel_transform_engine.varInsert(__Vfinal,"rst_n", &(TOP.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__rst_n), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,0);
        __Vscope_sphere_gen_top__u_parallel_transform_engine.varInsert(__Vfinal,"spheres_internal", &(TOP.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal), false, VLVT_WDATA,VLVD_NODIR|VLVF_PUB_RW,0,2 ,3,0 ,74,0);
        __Vscope_sphere_gen_top__u_parallel_transform_engine.varInsert(__Vfinal,"spheres_o", &(TOP.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o), false, VLVT_WDATA,VLVD_NODIR|VLVF_PUB_RW,0,2 ,3,0 ,74,0);
        __Vscope_sphere_gen_top__u_parallel_transform_engine.varInsert(__Vfinal,"valid_i", &(TOP.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__valid_i), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,0);
        __Vscope_sphere_gen_top__u_parallel_transform_engine.varInsert(__Vfinal,"valid_mask_i", &(TOP.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__valid_mask_i), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,1 ,3,0);
        __Vscope_sphere_gen_top__u_parallel_transform_engine.varInsert(__Vfinal,"valid_o", &(TOP.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__valid_o), false, VLVT_UINT8,VLVD_NODIR|VLVF_PUB_RW,0,0);
        __Vscope_sphere_gen_top__u_parallel_transform_engine__unnamedblk1.varInsert(__Vfinal,"i", &(TOP.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__unnamedblk1__DOT__i), false, VLVT_UINT32,VLVD_NODIR|VLVF_PUB_RW|VLVF_DPI_CLAY,0,1 ,31,0);
        __Vscope_sphere_gen_top__u_parallel_transform_engine__unnamedblk2.varInsert(__Vfinal,"i", &(TOP.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__unnamedblk2__DOT__i), false, VLVT_UINT32,VLVD_NODIR|VLVF_PUB_RW|VLVF_DPI_CLAY,0,1 ,31,0);
    }
}
