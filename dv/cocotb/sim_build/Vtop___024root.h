// Verilated -*- C++ -*-
// DESCRIPTION: Verilator output: Design internal header
// See Vtop.h for the primary calling header

#ifndef VERILATED_VTOP___024ROOT_H_
#define VERILATED_VTOP___024ROOT_H_  // guard

#include "verilated.h"
class Vtop_scopu_pkg;


class Vtop__Syms;

class alignas(VL_CACHE_LINE_BYTES) Vtop___024root final : public VerilatedModule {
  public:
    // CELLS
    Vtop_scopu_pkg* __PVT__scopu_pkg;

    // DESIGN SPECIFIC STATE
    // Anonymous structures to workaround compiler member-count bugs
    struct {
        VL_IN8(clk,0,0);
        VL_IN8(rst_n,0,0);
        VL_IN8(cfg_we_i,0,0);
        VL_IN8(angles_valid_i,0,0);
        VL_OUT8(angles_ready_o,0,0);
        VL_OUT8(sphere_valid_o,0,0);
        VL_IN8(ready_i,0,0);
        CData/*0:0*/ sphere_gen_top__DOT__clk;
        CData/*0:0*/ sphere_gen_top__DOT__rst_n;
        CData/*0:0*/ sphere_gen_top__DOT__cfg_we_i;
        CData/*0:0*/ sphere_gen_top__DOT__angles_valid_i;
        CData/*0:0*/ sphere_gen_top__DOT__angles_ready_o;
        CData/*0:0*/ sphere_gen_top__DOT__sphere_valid_o;
        CData/*0:0*/ sphere_gen_top__DOT__ready_i;
        CData/*0:0*/ sphere_gen_top__DOT__fk_pose_valid;
        CData/*0:0*/ sphere_gen_top__DOT__fk_pose_ready;
        CData/*0:0*/ sphere_gen_top__DOT__sram_read_req;
        CData/*3:0*/ sphere_gen_top__DOT__sram_link_id;
        CData/*5:0*/ sphere_gen_top__DOT__sram_row_idx;
        CData/*5:0*/ sphere_gen_top__DOT__sram_count;
        CData/*0:0*/ sphere_gen_top__DOT__pt_valid_in;
        CData/*3:0*/ sphere_gen_top__DOT__pt_mask_in;
        CData/*5:0*/ sphere_gen_top__DOT__pt_base_idx_in;
        CData/*0:0*/ sphere_gen_top__DOT__sram_req_d1;
        CData/*3:0*/ sphere_gen_top__DOT__mask_d1;
        CData/*5:0*/ sphere_gen_top__DOT__base_idx_d1;
        CData/*6:0*/ sphere_gen_top__DOT__remaining_spheres;
        CData/*1:0*/ sphere_gen_top__DOT__state;
        CData/*1:0*/ sphere_gen_top__DOT__next_state;
        CData/*5:0*/ sphere_gen_top__DOT__current_row;
        CData/*5:0*/ sphere_gen_top__DOT__spheres_processed;
        CData/*5:0*/ sphere_gen_top__DOT__global_sphere_cnt;
        CData/*0:0*/ sphere_gen_top__DOT__u_fk_engine__DOT__clk;
        CData/*0:0*/ sphere_gen_top__DOT__u_fk_engine__DOT__rst_n;
        CData/*0:0*/ sphere_gen_top__DOT__u_fk_engine__DOT__valid_i;
        CData/*0:0*/ sphere_gen_top__DOT__u_fk_engine__DOT__ready_o;
        CData/*0:0*/ sphere_gen_top__DOT__u_fk_engine__DOT__pose_valid_o;
        CData/*0:0*/ sphere_gen_top__DOT__u_fk_engine__DOT__pose_ready_i;
        CData/*1:0*/ sphere_gen_top__DOT__u_fk_engine__DOT__state;
        CData/*1:0*/ sphere_gen_top__DOT__u_fk_engine__DOT__next_state;
        CData/*3:0*/ sphere_gen_top__DOT__u_fk_engine__DOT__link_cnt;
        CData/*0:0*/ sphere_gen_top__DOT__u_fk_engine__DOT__pose_valid;
        CData/*0:0*/ sphere_gen_top__DOT__u_local_geom_sram__DOT__clk;
        CData/*0:0*/ sphere_gen_top__DOT__u_local_geom_sram__DOT__rst_n;
        CData/*0:0*/ sphere_gen_top__DOT__u_local_geom_sram__DOT__cfg_we_i;
        CData/*0:0*/ sphere_gen_top__DOT__u_local_geom_sram__DOT__read_req_i;
        CData/*3:0*/ sphere_gen_top__DOT__u_local_geom_sram__DOT__link_id_i;
        CData/*5:0*/ sphere_gen_top__DOT__u_local_geom_sram__DOT__row_idx_i;
        CData/*5:0*/ sphere_gen_top__DOT__u_local_geom_sram__DOT__count_o;
        CData/*2:0*/ sphere_gen_top__DOT__u_local_geom_sram__DOT__asm_ptr;
        CData/*3:0*/ sphere_gen_top__DOT__u_local_geom_sram__DOT__sram_wr_addr;
        CData/*0:0*/ sphere_gen_top__DOT__u_local_geom_sram__DOT__sram_we;
        CData/*3:0*/ sphere_gen_top__DOT__u_local_geom_sram__DOT__abs_row_addr;
        CData/*0:0*/ sphere_gen_top__DOT__u_parallel_transform_engine__DOT__clk;
        CData/*0:0*/ sphere_gen_top__DOT__u_parallel_transform_engine__DOT__rst_n;
        CData/*0:0*/ sphere_gen_top__DOT__u_parallel_transform_engine__DOT__valid_i;
        CData/*3:0*/ sphere_gen_top__DOT__u_parallel_transform_engine__DOT__valid_mask_i;
        CData/*5:0*/ sphere_gen_top__DOT__u_parallel_transform_engine__DOT__base_sphere_idx_i;
        CData/*0:0*/ sphere_gen_top__DOT__u_parallel_transform_engine__DOT__valid_o;
        CData/*3:0*/ sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hbeb5e278__0;
        CData/*5:0*/ sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hbe785f12__0;
        CData/*2:0*/ __Vdly__sphere_gen_top__DOT__u_local_geom_sram__DOT__asm_ptr;
        CData/*0:0*/ __VstlFirstIteration;
        CData/*0:0*/ __VicoFirstIteration;
    };
    struct {
        CData/*0:0*/ __Vtrigprevexpr___TOP__clk__0;
        CData/*0:0*/ __Vtrigprevexpr___TOP__rst_n__0;
        CData/*0:0*/ __VactContinue;
        VL_IN16(cfg_addr_i,11,0);
        SData/*11:0*/ sphere_gen_top__DOT__cfg_addr_i;
        SData/*11:0*/ sphere_gen_top__DOT__u_local_geom_sram__DOT__cfg_addr_i;
        VlWide<5>/*159:0*/ sphere_gen_top__DOT__u_local_geom_sram__DOT__llut;
        SData/*9:0*/ sphere_gen_top__DOT__u_local_geom_sram__DOT__current_entry;
        SData/*9:0*/ sphere_gen_top__DOT__u_local_geom_sram__DOT____Vlvbound_hcac922c0__0;
        SData/*15:0*/ sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hc131585c__0;
        SData/*15:0*/ sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hc0fce32b__0;
        SData/*15:0*/ sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hbeace55a__0;
        SData/*15:0*/ sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hc0feed61__0;
        VL_IN(cfg_wdata_i,31,0);
        VL_OUTW(sphere_data_o,299,0,10);
        IData/*31:0*/ sphere_gen_top__DOT__cfg_wdata_i;
        VlWide<10>/*299:0*/ sphere_gen_top__DOT__sphere_data_o;
        VlWide<8>/*255:0*/ sphere_gen_top__DOT__sram_rdata;
        VlWide<8>/*255:0*/ sphere_gen_top__DOT__pt_spheres_in;
        IData/*31:0*/ sphere_gen_top__DOT__u_local_geom_sram__DOT__cfg_wdata_i;
        VlWide<8>/*255:0*/ sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o;
        VlWide<8>/*255:0*/ sphere_gen_top__DOT__u_local_geom_sram__DOT__asm_buf;
        IData/*31:0*/ sphere_gen_top__DOT__u_local_geom_sram__DOT__unnamedblk1__DOT__i;
        VlWide<8>/*255:0*/ sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres_i;
        VlWide<10>/*299:0*/ sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o;
        IData/*31:0*/ sphere_gen_top__DOT__u_parallel_transform_engine__DOT__unnamedblk1__DOT__i;
        IData/*31:0*/ sphere_gen_top__DOT__u_parallel_transform_engine__DOT__unnamedblk2__DOT__i;
        IData/*31:0*/ __VactIterCount;
        VL_INW(angles_data_i,111,0,4);
        VlWide<4>/*111:0*/ sphere_gen_top__DOT__angles_data_i;
        VlWide<7>/*199:0*/ sphere_gen_top__DOT__fk_pose_data;
        VlWide<7>/*199:0*/ sphere_gen_top__DOT__pt_pose_in;
        VlWide<7>/*199:0*/ sphere_gen_top__DOT__pose_d1;
        VlWide<4>/*111:0*/ sphere_gen_top__DOT__u_fk_engine__DOT__angles_i;
        VlWide<7>/*199:0*/ sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o;
        VlWide<7>/*199:0*/ sphere_gen_top__DOT__u_fk_engine__DOT__pose_out;
        VlWide<7>/*199:0*/ sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i;
        VlWide<8>/*255:0*/ sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres;
        VlWide<10>/*299:0*/ sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal;
        VlUnpacked<VlWide<8>/*255:0*/, 16> sphere_gen_top__DOT__u_local_geom_sram__DOT__mem;
    };
    VlTriggerVec<1> __VstlTriggered;
    VlTriggerVec<1> __VicoTriggered;
    VlTriggerVec<2> __VactTriggered;
    VlTriggerVec<2> __VnbaTriggered;

    // INTERNAL VARIABLES
    Vtop__Syms* const vlSymsp;

    // CONSTRUCTORS
    Vtop___024root(Vtop__Syms* symsp, const char* v__name);
    ~Vtop___024root();
    VL_UNCOPYABLE(Vtop___024root);

    // INTERNAL METHODS
    void __Vconfigure(bool first);
};


#endif  // guard
