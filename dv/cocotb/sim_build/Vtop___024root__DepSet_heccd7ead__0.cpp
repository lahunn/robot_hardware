// Verilated -*- C++ -*-
// DESCRIPTION: Verilator output: Design implementation internals
// See Vtop.h for the primary calling header

#include "Vtop__pch.h"
#include "Vtop___024root.h"

void Vtop___024root___ico_sequent__TOP__0(Vtop___024root* vlSelf);

void Vtop___024root___eval_ico(Vtop___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtop___024root___eval_ico\n"); );
    Vtop__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Body
    if ((1ULL & vlSelfRef.__VicoTriggered.word(0U))) {
        Vtop___024root___ico_sequent__TOP__0(vlSelf);
    }
}

extern const VlUnpacked<CData/*1:0*/, 512> Vtop__ConstPool__TABLE_h06d9f867_0;

VL_INLINE_OPT void Vtop___024root___ico_sequent__TOP__0(Vtop___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtop___024root___ico_sequent__TOP__0\n"); );
    Vtop__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Init
    VlWide<3>/*74:0*/ sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0;
    VL_ZERO_W(75, sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0);
    SData/*8:0*/ __Vtableidx1;
    __Vtableidx1 = 0;
    // Body
    vlSelfRef.sphere_gen_top__DOT__ready_i = vlSelfRef.ready_i;
    vlSelfRef.sphere_valid_o = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__valid_o;
    vlSelfRef.sphere_gen_top__DOT__sphere_valid_o = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__valid_o;
    vlSelfRef.sphere_gen_top__DOT__sram_rdata[0U] = 
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[0U];
    vlSelfRef.sphere_gen_top__DOT__sram_rdata[1U] = 
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[1U];
    vlSelfRef.sphere_gen_top__DOT__sram_rdata[2U] = 
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[2U];
    vlSelfRef.sphere_gen_top__DOT__sram_rdata[3U] = 
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[3U];
    vlSelfRef.sphere_gen_top__DOT__sram_rdata[4U] = 
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[4U];
    vlSelfRef.sphere_gen_top__DOT__sram_rdata[5U] = 
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[5U];
    vlSelfRef.sphere_gen_top__DOT__sram_rdata[6U] = 
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[6U];
    vlSelfRef.sphere_gen_top__DOT__sram_rdata[7U] = 
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[7U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[0U] 
        = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[0U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[1U] 
        = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[1U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[2U] 
        = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[2U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[3U] 
        = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[3U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[4U] 
        = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[4U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[5U] 
        = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[5U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[6U] 
        = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[6U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[7U] 
        = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[7U];
    vlSelfRef.sphere_gen_top__DOT__fk_pose_data[0U] 
        = vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[0U];
    vlSelfRef.sphere_gen_top__DOT__fk_pose_data[1U] 
        = vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[1U];
    vlSelfRef.sphere_gen_top__DOT__fk_pose_data[2U] 
        = vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[2U];
    vlSelfRef.sphere_gen_top__DOT__fk_pose_data[3U] 
        = vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[3U];
    vlSelfRef.sphere_gen_top__DOT__fk_pose_data[4U] 
        = vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[4U];
    vlSelfRef.sphere_gen_top__DOT__fk_pose_data[5U] 
        = vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[5U];
    vlSelfRef.sphere_gen_top__DOT__fk_pose_data[6U] 
        = vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[6U];
    vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[0U] 
        = vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[0U];
    vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[1U] 
        = vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[1U];
    vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[2U] 
        = vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[2U];
    vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[3U] 
        = vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[3U];
    vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[4U] 
        = vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[4U];
    vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[5U] 
        = vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[5U];
    vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[6U] 
        = vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[6U];
    vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_valid_o 
        = vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_valid;
    vlSelfRef.sphere_gen_top__DOT__cfg_we_i = vlSelfRef.cfg_we_i;
    vlSelfRef.sphere_gen_top__DOT__cfg_addr_i = vlSelfRef.cfg_addr_i;
    vlSelfRef.sphere_gen_top__DOT__cfg_wdata_i = vlSelfRef.cfg_wdata_i;
    vlSelfRef.sphere_gen_top__DOT__angles_valid_i = vlSelfRef.angles_valid_i;
    vlSelfRef.sphere_gen_top__DOT__angles_data_i[0U] 
        = vlSelfRef.angles_data_i[0U];
    vlSelfRef.sphere_gen_top__DOT__angles_data_i[1U] 
        = vlSelfRef.angles_data_i[1U];
    vlSelfRef.sphere_gen_top__DOT__angles_data_i[2U] 
        = vlSelfRef.angles_data_i[2U];
    vlSelfRef.sphere_gen_top__DOT__angles_data_i[3U] 
        = vlSelfRef.angles_data_i[3U];
    vlSelfRef.sphere_gen_top__DOT__pt_base_idx_in = vlSelfRef.sphere_gen_top__DOT__base_idx_d1;
    vlSelfRef.sphere_gen_top__DOT__pt_mask_in = vlSelfRef.sphere_gen_top__DOT__mask_d1;
    vlSelfRef.sphere_gen_top__DOT__pt_spheres_in[0U] 
        = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[0U];
    vlSelfRef.sphere_gen_top__DOT__pt_spheres_in[1U] 
        = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[1U];
    vlSelfRef.sphere_gen_top__DOT__pt_spheres_in[2U] 
        = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[2U];
    vlSelfRef.sphere_gen_top__DOT__pt_spheres_in[3U] 
        = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[3U];
    vlSelfRef.sphere_gen_top__DOT__pt_spheres_in[4U] 
        = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[4U];
    vlSelfRef.sphere_gen_top__DOT__pt_spheres_in[5U] 
        = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[5U];
    vlSelfRef.sphere_gen_top__DOT__pt_spheres_in[6U] 
        = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[6U];
    vlSelfRef.sphere_gen_top__DOT__pt_spheres_in[7U] 
        = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[7U];
    vlSelfRef.sphere_gen_top__DOT__pt_pose_in[0U] = 
        vlSelfRef.sphere_gen_top__DOT__pose_d1[0U];
    vlSelfRef.sphere_gen_top__DOT__pt_pose_in[1U] = 
        vlSelfRef.sphere_gen_top__DOT__pose_d1[1U];
    vlSelfRef.sphere_gen_top__DOT__pt_pose_in[2U] = 
        vlSelfRef.sphere_gen_top__DOT__pose_d1[2U];
    vlSelfRef.sphere_gen_top__DOT__pt_pose_in[3U] = 
        vlSelfRef.sphere_gen_top__DOT__pose_d1[3U];
    vlSelfRef.sphere_gen_top__DOT__pt_pose_in[4U] = 
        vlSelfRef.sphere_gen_top__DOT__pose_d1[4U];
    vlSelfRef.sphere_gen_top__DOT__pt_pose_in[5U] = 
        vlSelfRef.sphere_gen_top__DOT__pose_d1[5U];
    vlSelfRef.sphere_gen_top__DOT__pt_pose_in[6U] = 
        vlSelfRef.sphere_gen_top__DOT__pose_d1[6U];
    vlSelfRef.sphere_gen_top__DOT__pt_valid_in = vlSelfRef.sphere_gen_top__DOT__sram_req_d1;
    vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__ready_o 
        = (0U == (IData)(vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__state));
    sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[0U] 
        = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[0U];
    sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[1U] 
        = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[1U];
    sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[2U] 
        = (0x7ffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[2U]);
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[0U] 
        = sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[0U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[1U] 
        = sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[1U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[2U] 
        = ((0xfffff800U & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[2U]) 
           | sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[2U]);
    sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[0U] 
        = ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[3U] 
            << 0x15U) | (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[2U] 
                         >> 0xbU));
    sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[1U] 
        = ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[4U] 
            << 0x15U) | (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[3U] 
                         >> 0xbU));
    sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[2U] 
        = (0x7ffU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[4U] 
                     >> 0xbU));
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[2U] 
        = ((0x7ffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[2U]) 
           | (sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[0U] 
              << 0xbU));
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[3U] 
        = ((sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[0U] 
            >> 0x15U) | (sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[1U] 
                         << 0xbU));
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[4U] 
        = ((0xffc00000U & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[4U]) 
           | ((sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[1U] 
               >> 0x15U) | (sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[2U] 
                            << 0xbU)));
    sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[0U] 
        = ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[5U] 
            << 0xaU) | (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[4U] 
                        >> 0x16U));
    sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[1U] 
        = ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[6U] 
            << 0xaU) | (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[5U] 
                        >> 0x16U));
    sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[2U] 
        = (0x7ffU & ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[7U] 
                      << 0xaU) | (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[6U] 
                                  >> 0x16U)));
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[4U] 
        = ((0x3fffffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[4U]) 
           | (sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[0U] 
              << 0x16U));
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[5U] 
        = ((sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[0U] 
            >> 0xaU) | (sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[1U] 
                        << 0x16U));
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[6U] 
        = ((sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[1U] 
            >> 0xaU) | (sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[2U] 
                        << 0x16U));
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[7U] 
        = ((0xfffffffeU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[7U]) 
           | (sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[2U] 
              >> 0xaU));
    sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[0U] 
        = ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[8U] 
            << 0x1fU) | (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[7U] 
                         >> 1U));
    sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[1U] 
        = ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[9U] 
            << 0x1fU) | (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[8U] 
                         >> 1U));
    sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[2U] 
        = (0x7ffU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[9U] 
                     >> 1U));
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[7U] 
        = ((1U & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[7U]) 
           | (sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[0U] 
              << 1U));
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[8U] 
        = ((sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[0U] 
            >> 0x1fU) | (sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[1U] 
                         << 1U));
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[9U] 
        = (0xfffU & ((sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[1U] 
                      >> 0x1fU) | (sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[2U] 
                                   << 1U)));
    vlSelfRef.sphere_gen_top__DOT__clk = vlSelfRef.clk;
    vlSelfRef.sphere_gen_top__DOT__rst_n = vlSelfRef.rst_n;
    vlSelfRef.sphere_gen_top__DOT__fk_pose_valid = vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_valid;
    vlSelfRef.sphere_gen_top__DOT__sram_row_idx = vlSelfRef.sphere_gen_top__DOT__current_row;
    vlSelfRef.sphere_gen_top__DOT__sram_link_id = (0xfU 
                                                   & (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[0U] 
                                                      >> 4U));
    vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__cfg_we_i 
        = vlSelfRef.sphere_gen_top__DOT__cfg_we_i;
    vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__cfg_addr_i 
        = vlSelfRef.sphere_gen_top__DOT__cfg_addr_i;
    vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__cfg_wdata_i 
        = vlSelfRef.sphere_gen_top__DOT__cfg_wdata_i;
    vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__valid_i 
        = vlSelfRef.sphere_gen_top__DOT__angles_valid_i;
    vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__angles_i[0U] 
        = vlSelfRef.sphere_gen_top__DOT__angles_data_i[0U];
    vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__angles_i[1U] 
        = vlSelfRef.sphere_gen_top__DOT__angles_data_i[1U];
    vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__angles_i[2U] 
        = vlSelfRef.sphere_gen_top__DOT__angles_data_i[2U];
    vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__angles_i[3U] 
        = vlSelfRef.sphere_gen_top__DOT__angles_data_i[3U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__base_sphere_idx_i 
        = vlSelfRef.sphere_gen_top__DOT__pt_base_idx_in;
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__valid_mask_i 
        = vlSelfRef.sphere_gen_top__DOT__pt_mask_in;
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres_i[0U] 
        = vlSelfRef.sphere_gen_top__DOT__pt_spheres_in[0U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres_i[1U] 
        = vlSelfRef.sphere_gen_top__DOT__pt_spheres_in[1U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres_i[2U] 
        = vlSelfRef.sphere_gen_top__DOT__pt_spheres_in[2U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres_i[3U] 
        = vlSelfRef.sphere_gen_top__DOT__pt_spheres_in[3U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres_i[4U] 
        = vlSelfRef.sphere_gen_top__DOT__pt_spheres_in[4U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres_i[5U] 
        = vlSelfRef.sphere_gen_top__DOT__pt_spheres_in[5U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres_i[6U] 
        = vlSelfRef.sphere_gen_top__DOT__pt_spheres_in[6U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres_i[7U] 
        = vlSelfRef.sphere_gen_top__DOT__pt_spheres_in[7U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[0U] 
        = vlSelfRef.sphere_gen_top__DOT__pt_pose_in[0U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[1U] 
        = vlSelfRef.sphere_gen_top__DOT__pt_pose_in[1U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[2U] 
        = vlSelfRef.sphere_gen_top__DOT__pt_pose_in[2U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[3U] 
        = vlSelfRef.sphere_gen_top__DOT__pt_pose_in[3U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[4U] 
        = vlSelfRef.sphere_gen_top__DOT__pt_pose_in[4U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[5U] 
        = vlSelfRef.sphere_gen_top__DOT__pt_pose_in[5U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[6U] 
        = vlSelfRef.sphere_gen_top__DOT__pt_pose_in[6U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__valid_i 
        = vlSelfRef.sphere_gen_top__DOT__pt_valid_in;
    vlSelfRef.angles_ready_o = vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__ready_o;
    vlSelfRef.sphere_gen_top__DOT__angles_ready_o = vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__ready_o;
    vlSelfRef.sphere_data_o[0U] = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[0U];
    vlSelfRef.sphere_data_o[1U] = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[1U];
    vlSelfRef.sphere_data_o[2U] = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[2U];
    vlSelfRef.sphere_data_o[3U] = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[3U];
    vlSelfRef.sphere_data_o[4U] = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[4U];
    vlSelfRef.sphere_data_o[5U] = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[5U];
    vlSelfRef.sphere_data_o[6U] = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[6U];
    vlSelfRef.sphere_data_o[7U] = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[7U];
    vlSelfRef.sphere_data_o[8U] = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[8U];
    vlSelfRef.sphere_data_o[9U] = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[9U];
    vlSelfRef.sphere_gen_top__DOT__sphere_data_o[0U] 
        = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[0U];
    vlSelfRef.sphere_gen_top__DOT__sphere_data_o[1U] 
        = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[1U];
    vlSelfRef.sphere_gen_top__DOT__sphere_data_o[2U] 
        = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[2U];
    vlSelfRef.sphere_gen_top__DOT__sphere_data_o[3U] 
        = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[3U];
    vlSelfRef.sphere_gen_top__DOT__sphere_data_o[4U] 
        = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[4U];
    vlSelfRef.sphere_gen_top__DOT__sphere_data_o[5U] 
        = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[5U];
    vlSelfRef.sphere_gen_top__DOT__sphere_data_o[6U] 
        = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[6U];
    vlSelfRef.sphere_gen_top__DOT__sphere_data_o[7U] 
        = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[7U];
    vlSelfRef.sphere_gen_top__DOT__sphere_data_o[8U] 
        = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[8U];
    vlSelfRef.sphere_gen_top__DOT__sphere_data_o[9U] 
        = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[9U];
    vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__clk 
        = vlSelfRef.sphere_gen_top__DOT__clk;
    vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__clk 
        = vlSelfRef.sphere_gen_top__DOT__clk;
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__clk 
        = vlSelfRef.sphere_gen_top__DOT__clk;
    vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__rst_n 
        = vlSelfRef.sphere_gen_top__DOT__rst_n;
    vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rst_n 
        = vlSelfRef.sphere_gen_top__DOT__rst_n;
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__rst_n 
        = vlSelfRef.sphere_gen_top__DOT__rst_n;
    vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__row_idx_i 
        = vlSelfRef.sphere_gen_top__DOT__sram_row_idx;
    vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__link_id_i 
        = vlSelfRef.sphere_gen_top__DOT__sram_link_id;
    vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__current_entry 
        = ((0x9fU >= (0xffU & ((IData)(0xaU) * (IData)(vlSelfRef.sphere_gen_top__DOT__sram_link_id))))
            ? (0x3ffU & (((0U == (0x1fU & ((IData)(0xaU) 
                                           * (IData)(vlSelfRef.sphere_gen_top__DOT__sram_link_id))))
                           ? 0U : (vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[
                                   (((IData)(9U) + 
                                     (0xffU & ((IData)(0xaU) 
                                               * (IData)(vlSelfRef.sphere_gen_top__DOT__sram_link_id)))) 
                                    >> 5U)] << ((IData)(0x20U) 
                                                - (0x1fU 
                                                   & ((IData)(0xaU) 
                                                      * (IData)(vlSelfRef.sphere_gen_top__DOT__sram_link_id)))))) 
                         | (vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[
                            (7U & (((IData)(0xaU) * (IData)(vlSelfRef.sphere_gen_top__DOT__sram_link_id)) 
                                   >> 5U))] >> (0x1fU 
                                                & ((IData)(0xaU) 
                                                   * (IData)(vlSelfRef.sphere_gen_top__DOT__sram_link_id))))))
            : 0U);
    vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__abs_row_addr 
        = (0xfU & (((IData)(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__current_entry) 
                    >> 6U) + (IData)(vlSelfRef.sphere_gen_top__DOT__sram_row_idx)));
    vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__count_o 
        = (0x3fU & (IData)(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__current_entry));
    vlSelfRef.sphere_gen_top__DOT__remaining_spheres 
        = (0x7fU & ((IData)(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__count_o) 
                    - VL_SHIFTL_III(7,7,32, (IData)(vlSelfRef.sphere_gen_top__DOT__current_row), 2U)));
    vlSelfRef.sphere_gen_top__DOT__sram_count = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__count_o;
    vlSelfRef.sphere_gen_top__DOT__next_state = vlSelfRef.sphere_gen_top__DOT__state;
    vlSelfRef.sphere_gen_top__DOT__sram_read_req = 0U;
    vlSelfRef.sphere_gen_top__DOT__fk_pose_ready = 0U;
    if ((0U == (IData)(vlSelfRef.sphere_gen_top__DOT__state))) {
        if (vlSelfRef.sphere_gen_top__DOT__fk_pose_valid) {
            if ((0U < (IData)(vlSelfRef.sphere_gen_top__DOT__sram_count))) {
                vlSelfRef.sphere_gen_top__DOT__next_state = 1U;
                vlSelfRef.sphere_gen_top__DOT__sram_read_req = 1U;
            }
            if ((0U >= (IData)(vlSelfRef.sphere_gen_top__DOT__sram_count))) {
                vlSelfRef.sphere_gen_top__DOT__fk_pose_ready = 1U;
            }
        }
    } else if ((1U == (IData)(vlSelfRef.sphere_gen_top__DOT__state))) {
        if ((VL_SHIFTL_III(32,32,32, ((IData)(1U) + (IData)(vlSelfRef.sphere_gen_top__DOT__current_row)), 2U) 
             >= (IData)(vlSelfRef.sphere_gen_top__DOT__sram_count))) {
            vlSelfRef.sphere_gen_top__DOT__next_state = 0U;
            vlSelfRef.sphere_gen_top__DOT__fk_pose_ready = 1U;
        } else {
            vlSelfRef.sphere_gen_top__DOT__next_state = 1U;
        }
        vlSelfRef.sphere_gen_top__DOT__sram_read_req = 1U;
    } else {
        vlSelfRef.sphere_gen_top__DOT__next_state = 0U;
    }
    vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__read_req_i 
        = vlSelfRef.sphere_gen_top__DOT__sram_read_req;
    vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_ready_i 
        = vlSelfRef.sphere_gen_top__DOT__fk_pose_ready;
    __Vtableidx1 = ((((IData)(vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_valid) 
                      << 8U) | ((IData)(vlSelfRef.sphere_gen_top__DOT__fk_pose_ready) 
                                << 7U)) | (((IData)(vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__link_cnt) 
                                            << 3U) 
                                           | (((IData)(vlSelfRef.angles_valid_i) 
                                               << 2U) 
                                              | (IData)(vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__state))));
    vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__next_state 
        = Vtop__ConstPool__TABLE_h06d9f867_0[__Vtableidx1];
}

void Vtop___024root___eval_triggers__ico(Vtop___024root* vlSelf);

bool Vtop___024root___eval_phase__ico(Vtop___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtop___024root___eval_phase__ico\n"); );
    Vtop__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Init
    CData/*0:0*/ __VicoExecute;
    // Body
    Vtop___024root___eval_triggers__ico(vlSelf);
    __VicoExecute = vlSelfRef.__VicoTriggered.any();
    if (__VicoExecute) {
        Vtop___024root___eval_ico(vlSelf);
    }
    return (__VicoExecute);
}

void Vtop___024root___eval_act(Vtop___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtop___024root___eval_act\n"); );
    Vtop__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
}

void Vtop___024root___nba_sequent__TOP__0(Vtop___024root* vlSelf);
void Vtop___024root___nba_sequent__TOP__1(Vtop___024root* vlSelf);
void Vtop___024root___nba_sequent__TOP__2(Vtop___024root* vlSelf);

void Vtop___024root___eval_nba(Vtop___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtop___024root___eval_nba\n"); );
    Vtop__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Body
    if ((3ULL & vlSelfRef.__VnbaTriggered.word(0U))) {
        Vtop___024root___nba_sequent__TOP__0(vlSelf);
    }
    if ((1ULL & vlSelfRef.__VnbaTriggered.word(0U))) {
        Vtop___024root___nba_sequent__TOP__1(vlSelf);
    }
    if ((3ULL & vlSelfRef.__VnbaTriggered.word(0U))) {
        Vtop___024root___nba_sequent__TOP__2(vlSelf);
    }
}

extern const VlWide<8>/*255:0*/ Vtop__ConstPool__CONST_h9e67c271_0;
extern const VlWide<10>/*319:0*/ Vtop__ConstPool__CONST_hc019ca60_0;

VL_INLINE_OPT void Vtop___024root___nba_sequent__TOP__0(Vtop___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtop___024root___nba_sequent__TOP__0\n"); );
    Vtop__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Init
    VlWide<3>/*74:0*/ sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0;
    VL_ZERO_W(75, sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0);
    SData/*15:0*/ __Vfunc_sat_add16__0__Vfuncout;
    __Vfunc_sat_add16__0__Vfuncout = 0;
    SData/*15:0*/ __Vfunc_sat_add16__0__a;
    __Vfunc_sat_add16__0__a = 0;
    SData/*15:0*/ __Vfunc_sat_add16__0__b;
    __Vfunc_sat_add16__0__b = 0;
    IData/*31:0*/ __Vfunc_sat_add16__0__sum_ext;
    __Vfunc_sat_add16__0__sum_ext = 0;
    SData/*15:0*/ __Vfunc_sat16__1__Vfuncout;
    __Vfunc_sat16__1__Vfuncout = 0;
    IData/*31:0*/ __Vfunc_sat16__1__val;
    __Vfunc_sat16__1__val = 0;
    SData/*15:0*/ __Vfunc_sat_add16__2__Vfuncout;
    __Vfunc_sat_add16__2__Vfuncout = 0;
    SData/*15:0*/ __Vfunc_sat_add16__2__a;
    __Vfunc_sat_add16__2__a = 0;
    SData/*15:0*/ __Vfunc_sat_add16__2__b;
    __Vfunc_sat_add16__2__b = 0;
    IData/*31:0*/ __Vfunc_sat_add16__2__sum_ext;
    __Vfunc_sat_add16__2__sum_ext = 0;
    SData/*15:0*/ __Vfunc_sat16__3__Vfuncout;
    __Vfunc_sat16__3__Vfuncout = 0;
    IData/*31:0*/ __Vfunc_sat16__3__val;
    __Vfunc_sat16__3__val = 0;
    SData/*15:0*/ __Vfunc_sat_add16__4__Vfuncout;
    __Vfunc_sat_add16__4__Vfuncout = 0;
    SData/*15:0*/ __Vfunc_sat_add16__4__a;
    __Vfunc_sat_add16__4__a = 0;
    SData/*15:0*/ __Vfunc_sat_add16__4__b;
    __Vfunc_sat_add16__4__b = 0;
    IData/*31:0*/ __Vfunc_sat_add16__4__sum_ext;
    __Vfunc_sat_add16__4__sum_ext = 0;
    SData/*15:0*/ __Vfunc_sat16__5__Vfuncout;
    __Vfunc_sat16__5__Vfuncout = 0;
    IData/*31:0*/ __Vfunc_sat16__5__val;
    __Vfunc_sat16__5__val = 0;
    SData/*8:0*/ __Vtableidx1;
    __Vtableidx1 = 0;
    CData/*5:0*/ __Vdly__sphere_gen_top__DOT__global_sphere_cnt;
    __Vdly__sphere_gen_top__DOT__global_sphere_cnt = 0;
    CData/*5:0*/ __Vdly__sphere_gen_top__DOT__current_row;
    __Vdly__sphere_gen_top__DOT__current_row = 0;
    CData/*5:0*/ __Vdly__sphere_gen_top__DOT__spheres_processed;
    __Vdly__sphere_gen_top__DOT__spheres_processed = 0;
    CData/*0:0*/ __Vdly__sphere_gen_top__DOT__u_fk_engine__DOT__pose_valid;
    __Vdly__sphere_gen_top__DOT__u_fk_engine__DOT__pose_valid = 0;
    CData/*3:0*/ __Vdly__sphere_gen_top__DOT__u_fk_engine__DOT__link_cnt;
    __Vdly__sphere_gen_top__DOT__u_fk_engine__DOT__link_cnt = 0;
    // Body
    vlSelfRef.__Vdly__sphere_gen_top__DOT__u_local_geom_sram__DOT__asm_ptr 
        = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__asm_ptr;
    __Vdly__sphere_gen_top__DOT__u_fk_engine__DOT__link_cnt 
        = vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__link_cnt;
    __Vdly__sphere_gen_top__DOT__u_fk_engine__DOT__pose_valid 
        = vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_valid;
    __Vdly__sphere_gen_top__DOT__global_sphere_cnt 
        = vlSelfRef.sphere_gen_top__DOT__global_sphere_cnt;
    __Vdly__sphere_gen_top__DOT__spheres_processed 
        = vlSelfRef.sphere_gen_top__DOT__spheres_processed;
    __Vdly__sphere_gen_top__DOT__current_row = vlSelfRef.sphere_gen_top__DOT__current_row;
    if ((1U & (~ (IData)(vlSelfRef.rst_n)))) {
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__unnamedblk1__DOT__i = 1U;
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__unnamedblk1__DOT__i = 2U;
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__unnamedblk1__DOT__i = 3U;
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__unnamedblk1__DOT__i = 4U;
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__unnamedblk1__DOT__i = 5U;
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__unnamedblk1__DOT__i = 6U;
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__unnamedblk1__DOT__i = 7U;
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__unnamedblk1__DOT__i = 8U;
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__unnamedblk1__DOT__i = 9U;
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__unnamedblk1__DOT__i = 0xaU;
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__unnamedblk1__DOT__i = 0xbU;
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__unnamedblk1__DOT__i = 0xcU;
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__unnamedblk1__DOT__i = 0xdU;
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__unnamedblk1__DOT__i = 0xeU;
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__unnamedblk1__DOT__i = 0xfU;
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__unnamedblk1__DOT__i = 0x10U;
    }
    if (vlSelfRef.rst_n) {
        vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__unnamedblk2__DOT__i = 1U;
        vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__unnamedblk2__DOT__i = 2U;
        vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__unnamedblk2__DOT__i = 3U;
        vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__unnamedblk2__DOT__i = 4U;
        if ((((IData)(vlSelfRef.sphere_gen_top__DOT__fk_pose_valid) 
              & (0U == (0xf0U & vlSelfRef.sphere_gen_top__DOT__fk_pose_data[0U]))) 
             & (0U == (IData)(vlSelfRef.sphere_gen_top__DOT__state)))) {
            __Vdly__sphere_gen_top__DOT__global_sphere_cnt = 0U;
        }
        if ((0U == (IData)(vlSelfRef.sphere_gen_top__DOT__state))) {
            __Vdly__sphere_gen_top__DOT__current_row = 0U;
            __Vdly__sphere_gen_top__DOT__spheres_processed = 0U;
            if (((IData)(vlSelfRef.sphere_gen_top__DOT__fk_pose_valid) 
                 & (0U < (IData)(vlSelfRef.sphere_gen_top__DOT__sram_count)))) {
                __Vdly__sphere_gen_top__DOT__current_row = 1U;
                __Vdly__sphere_gen_top__DOT__spheres_processed = 4U;
            }
        } else if ((1U == (IData)(vlSelfRef.sphere_gen_top__DOT__state))) {
            if (vlSelfRef.sphere_gen_top__DOT__sram_read_req) {
                __Vdly__sphere_gen_top__DOT__current_row 
                    = (0x3fU & ((IData)(1U) + (IData)(vlSelfRef.sphere_gen_top__DOT__current_row)));
                __Vdly__sphere_gen_top__DOT__spheres_processed 
                    = (0x3fU & ((IData)(4U) + (IData)(vlSelfRef.sphere_gen_top__DOT__spheres_processed)));
                __Vdly__sphere_gen_top__DOT__global_sphere_cnt 
                    = (0x3fU & ((IData)(4U) + (IData)(vlSelfRef.sphere_gen_top__DOT__global_sphere_cnt)));
            }
        }
        if (vlSelfRef.sphere_gen_top__DOT__sram_read_req) {
            vlSelfRef.sphere_gen_top__DOT__mask_d1 
                = (VL_LTES_III(32, 4U, VL_EXTENDS_II(32,7, (IData)(vlSelfRef.sphere_gen_top__DOT__remaining_spheres)))
                    ? 0xfU : ((3U == VL_EXTENDS_II(32,7, (IData)(vlSelfRef.sphere_gen_top__DOT__remaining_spheres)))
                               ? 7U : ((2U == VL_EXTENDS_II(32,7, (IData)(vlSelfRef.sphere_gen_top__DOT__remaining_spheres)))
                                        ? 3U : ((1U 
                                                 == 
                                                 VL_EXTENDS_II(32,7, (IData)(vlSelfRef.sphere_gen_top__DOT__remaining_spheres)))
                                                 ? 1U
                                                 : 0U))));
            vlSelfRef.sphere_gen_top__DOT__pose_d1[0U] 
                = vlSelfRef.sphere_gen_top__DOT__fk_pose_data[0U];
            vlSelfRef.sphere_gen_top__DOT__pose_d1[1U] 
                = vlSelfRef.sphere_gen_top__DOT__fk_pose_data[1U];
            vlSelfRef.sphere_gen_top__DOT__pose_d1[2U] 
                = vlSelfRef.sphere_gen_top__DOT__fk_pose_data[2U];
            vlSelfRef.sphere_gen_top__DOT__pose_d1[3U] 
                = vlSelfRef.sphere_gen_top__DOT__fk_pose_data[3U];
            vlSelfRef.sphere_gen_top__DOT__pose_d1[4U] 
                = vlSelfRef.sphere_gen_top__DOT__fk_pose_data[4U];
            vlSelfRef.sphere_gen_top__DOT__pose_d1[5U] 
                = vlSelfRef.sphere_gen_top__DOT__fk_pose_data[5U];
            vlSelfRef.sphere_gen_top__DOT__pose_d1[6U] 
                = vlSelfRef.sphere_gen_top__DOT__fk_pose_data[6U];
            vlSelfRef.sphere_gen_top__DOT__base_idx_d1 
                = vlSelfRef.sphere_gen_top__DOT__global_sphere_cnt;
            vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[0U] 
                = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem
                [vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__abs_row_addr][0U];
            vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[1U] 
                = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem
                [vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__abs_row_addr][1U];
            vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[2U] 
                = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem
                [vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__abs_row_addr][2U];
            vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[3U] 
                = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem
                [vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__abs_row_addr][3U];
            vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[4U] 
                = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem
                [vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__abs_row_addr][4U];
            vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[5U] 
                = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem
                [vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__abs_row_addr][5U];
            vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[6U] 
                = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem
                [vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__abs_row_addr][6U];
            vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[7U] 
                = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem
                [vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__abs_row_addr][7U];
        }
        if (vlSelfRef.cfg_we_i) {
            if ((0x80U > (IData)(vlSelfRef.cfg_addr_i))) {
                vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT____Vlvbound_hcac922c0__0 
                    = (0x3ffU & vlSelfRef.cfg_wdata_i);
                if ((0x9fU >= (0xffU & ((IData)(0xaU) 
                                        * (0xfU & ((IData)(vlSelfRef.cfg_addr_i) 
                                                   >> 2U)))))) {
                    VL_ASSIGNSEL_WI(160,10,(0xffU & 
                                            ((IData)(0xaU) 
                                             * (0xfU 
                                                & ((IData)(vlSelfRef.cfg_addr_i) 
                                                   >> 2U)))), vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut, vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT____Vlvbound_hcac922c0__0);
                }
            }
        }
        if ((1U & (IData)(vlSelfRef.sphere_gen_top__DOT__pt_mask_in))) {
            __Vfunc_sat_add16__0__b = (0xffffU & (vlSelfRef.sphere_gen_top__DOT__pt_pose_in[1U] 
                                                  >> 8U));
            __Vfunc_sat_add16__0__a = (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[1U] 
                                       >> 0x10U);
            __Vfunc_sat_add16__0__sum_ext = ((((- (IData)(
                                                          (1U 
                                                           & ((IData)(__Vfunc_sat_add16__0__a) 
                                                              >> 0xfU)))) 
                                               << 0x10U) 
                                              | (IData)(__Vfunc_sat_add16__0__a)) 
                                             + (((- (IData)(
                                                            (1U 
                                                             & ((IData)(__Vfunc_sat_add16__0__b) 
                                                                >> 0xfU)))) 
                                                 << 0x10U) 
                                                | (IData)(__Vfunc_sat_add16__0__b)));
            __Vfunc_sat16__1__val = __Vfunc_sat_add16__0__sum_ext;
            __Vfunc_sat16__1__Vfuncout = (VL_LTS_III(32, 0x7fffU, __Vfunc_sat16__1__val)
                                           ? 0x7fffU
                                           : (VL_GTS_III(32, 0xffff8000U, __Vfunc_sat16__1__val)
                                               ? 0x8000U
                                               : (0xffffU 
                                                  & __Vfunc_sat16__1__val)));
            __Vfunc_sat_add16__0__Vfuncout = __Vfunc_sat16__1__Vfuncout;
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hc131585c__0 
                = __Vfunc_sat_add16__0__Vfuncout;
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[1U] 
                = ((0x7ffffffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[1U]) 
                   | ((IData)(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hc131585c__0) 
                      << 0x1bU));
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[2U] 
                = ((0xfffff800U & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[2U]) 
                   | ((IData)(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hc131585c__0) 
                      >> 5U));
            __Vfunc_sat_add16__2__b = (0xffffU & ((
                                                   vlSelfRef.sphere_gen_top__DOT__pt_pose_in[1U] 
                                                   << 8U) 
                                                  | (vlSelfRef.sphere_gen_top__DOT__pt_pose_in[0U] 
                                                     >> 0x18U)));
            __Vfunc_sat_add16__2__a = (0xffffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[1U]);
            __Vfunc_sat_add16__2__sum_ext = ((((- (IData)(
                                                          (1U 
                                                           & ((IData)(__Vfunc_sat_add16__2__a) 
                                                              >> 0xfU)))) 
                                               << 0x10U) 
                                              | (IData)(__Vfunc_sat_add16__2__a)) 
                                             + (((- (IData)(
                                                            (1U 
                                                             & ((IData)(__Vfunc_sat_add16__2__b) 
                                                                >> 0xfU)))) 
                                                 << 0x10U) 
                                                | (IData)(__Vfunc_sat_add16__2__b)));
            __Vfunc_sat16__3__val = __Vfunc_sat_add16__2__sum_ext;
            __Vfunc_sat16__3__Vfuncout = (VL_LTS_III(32, 0x7fffU, __Vfunc_sat16__3__val)
                                           ? 0x7fffU
                                           : (VL_GTS_III(32, 0xffff8000U, __Vfunc_sat16__3__val)
                                               ? 0x8000U
                                               : (0xffffU 
                                                  & __Vfunc_sat16__3__val)));
            __Vfunc_sat_add16__2__Vfuncout = __Vfunc_sat16__3__Vfuncout;
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hc0fce32b__0 
                = __Vfunc_sat_add16__2__Vfuncout;
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[1U] 
                = ((0xf80007ffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[1U]) 
                   | ((IData)(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hc0fce32b__0) 
                      << 0xbU));
            __Vfunc_sat_add16__4__b = (0xffffU & (vlSelfRef.sphere_gen_top__DOT__pt_pose_in[0U] 
                                                  >> 8U));
            __Vfunc_sat_add16__4__a = (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[0U] 
                                       >> 0x10U);
            __Vfunc_sat_add16__4__sum_ext = ((((- (IData)(
                                                          (1U 
                                                           & ((IData)(__Vfunc_sat_add16__4__a) 
                                                              >> 0xfU)))) 
                                               << 0x10U) 
                                              | (IData)(__Vfunc_sat_add16__4__a)) 
                                             + (((- (IData)(
                                                            (1U 
                                                             & ((IData)(__Vfunc_sat_add16__4__b) 
                                                                >> 0xfU)))) 
                                                 << 0x10U) 
                                                | (IData)(__Vfunc_sat_add16__4__b)));
            __Vfunc_sat16__5__val = __Vfunc_sat_add16__4__sum_ext;
            __Vfunc_sat16__5__Vfuncout = (VL_LTS_III(32, 0x7fffU, __Vfunc_sat16__5__val)
                                           ? 0x7fffU
                                           : (VL_GTS_III(32, 0xffff8000U, __Vfunc_sat16__5__val)
                                               ? 0x8000U
                                               : (0xffffU 
                                                  & __Vfunc_sat16__5__val)));
            __Vfunc_sat_add16__4__Vfuncout = __Vfunc_sat16__5__Vfuncout;
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hbeace55a__0 
                = __Vfunc_sat_add16__4__Vfuncout;
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[0U] 
                = ((0x7ffffffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[0U]) 
                   | ((IData)(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hbeace55a__0) 
                      << 0x1bU));
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[1U] 
                = ((0xfffff800U & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[1U]) 
                   | ((IData)(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hbeace55a__0) 
                      >> 5U));
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hc0feed61__0 
                = (0xffffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[0U]);
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[0U] 
                = ((0xf80007ffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[0U]) 
                   | ((IData)(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hc0feed61__0) 
                      << 0xbU));
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hbeb5e278__0 
                = (0xfU & (vlSelfRef.sphere_gen_top__DOT__pt_pose_in[0U] 
                           >> 4U));
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[0U] 
                = ((0xffffffe1U & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[0U]) 
                   | ((IData)(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hbeb5e278__0) 
                      << 1U));
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hbe785f12__0 
                = vlSelfRef.sphere_gen_top__DOT__pt_base_idx_in;
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[0U] 
                = ((0xfffff81fU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[0U]) 
                   | ((IData)(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hbe785f12__0) 
                      << 5U));
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[0U] 
                = (1U | vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[0U]);
        } else {
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[0U] = 0U;
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[1U] = 0U;
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[2U] 
                = (0xfffff800U & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[2U]);
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[0U] 
                = (0xfffffffeU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[0U]);
        }
        if ((2U & (IData)(vlSelfRef.sphere_gen_top__DOT__pt_mask_in))) {
            __Vfunc_sat_add16__0__b = (0xffffU & (vlSelfRef.sphere_gen_top__DOT__pt_pose_in[1U] 
                                                  >> 8U));
            __Vfunc_sat_add16__0__a = (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[3U] 
                                       >> 0x10U);
            __Vfunc_sat_add16__0__sum_ext = ((((- (IData)(
                                                          (1U 
                                                           & ((IData)(__Vfunc_sat_add16__0__a) 
                                                              >> 0xfU)))) 
                                               << 0x10U) 
                                              | (IData)(__Vfunc_sat_add16__0__a)) 
                                             + (((- (IData)(
                                                            (1U 
                                                             & ((IData)(__Vfunc_sat_add16__0__b) 
                                                                >> 0xfU)))) 
                                                 << 0x10U) 
                                                | (IData)(__Vfunc_sat_add16__0__b)));
            __Vfunc_sat16__1__val = __Vfunc_sat_add16__0__sum_ext;
            __Vfunc_sat16__1__Vfuncout = (VL_LTS_III(32, 0x7fffU, __Vfunc_sat16__1__val)
                                           ? 0x7fffU
                                           : (VL_GTS_III(32, 0xffff8000U, __Vfunc_sat16__1__val)
                                               ? 0x8000U
                                               : (0xffffU 
                                                  & __Vfunc_sat16__1__val)));
            __Vfunc_sat_add16__0__Vfuncout = __Vfunc_sat16__1__Vfuncout;
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hc131585c__0 
                = __Vfunc_sat_add16__0__Vfuncout;
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[4U] 
                = ((0xffc0003fU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[4U]) 
                   | ((IData)(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hc131585c__0) 
                      << 6U));
            __Vfunc_sat_add16__2__b = (0xffffU & ((
                                                   vlSelfRef.sphere_gen_top__DOT__pt_pose_in[1U] 
                                                   << 8U) 
                                                  | (vlSelfRef.sphere_gen_top__DOT__pt_pose_in[0U] 
                                                     >> 0x18U)));
            __Vfunc_sat_add16__2__a = (0xffffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[3U]);
            __Vfunc_sat_add16__2__sum_ext = ((((- (IData)(
                                                          (1U 
                                                           & ((IData)(__Vfunc_sat_add16__2__a) 
                                                              >> 0xfU)))) 
                                               << 0x10U) 
                                              | (IData)(__Vfunc_sat_add16__2__a)) 
                                             + (((- (IData)(
                                                            (1U 
                                                             & ((IData)(__Vfunc_sat_add16__2__b) 
                                                                >> 0xfU)))) 
                                                 << 0x10U) 
                                                | (IData)(__Vfunc_sat_add16__2__b)));
            __Vfunc_sat16__3__val = __Vfunc_sat_add16__2__sum_ext;
            __Vfunc_sat16__3__Vfuncout = (VL_LTS_III(32, 0x7fffU, __Vfunc_sat16__3__val)
                                           ? 0x7fffU
                                           : (VL_GTS_III(32, 0xffff8000U, __Vfunc_sat16__3__val)
                                               ? 0x8000U
                                               : (0xffffU 
                                                  & __Vfunc_sat16__3__val)));
            __Vfunc_sat_add16__2__Vfuncout = __Vfunc_sat16__3__Vfuncout;
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hc0fce32b__0 
                = __Vfunc_sat_add16__2__Vfuncout;
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[3U] 
                = ((0x3fffffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[3U]) 
                   | ((IData)(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hc0fce32b__0) 
                      << 0x16U));
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[4U] 
                = ((0xffffffc0U & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[4U]) 
                   | ((IData)(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hc0fce32b__0) 
                      >> 0xaU));
            __Vfunc_sat_add16__4__b = (0xffffU & (vlSelfRef.sphere_gen_top__DOT__pt_pose_in[0U] 
                                                  >> 8U));
            __Vfunc_sat_add16__4__a = (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[2U] 
                                       >> 0x10U);
            __Vfunc_sat_add16__4__sum_ext = ((((- (IData)(
                                                          (1U 
                                                           & ((IData)(__Vfunc_sat_add16__4__a) 
                                                              >> 0xfU)))) 
                                               << 0x10U) 
                                              | (IData)(__Vfunc_sat_add16__4__a)) 
                                             + (((- (IData)(
                                                            (1U 
                                                             & ((IData)(__Vfunc_sat_add16__4__b) 
                                                                >> 0xfU)))) 
                                                 << 0x10U) 
                                                | (IData)(__Vfunc_sat_add16__4__b)));
            __Vfunc_sat16__5__val = __Vfunc_sat_add16__4__sum_ext;
            __Vfunc_sat16__5__Vfuncout = (VL_LTS_III(32, 0x7fffU, __Vfunc_sat16__5__val)
                                           ? 0x7fffU
                                           : (VL_GTS_III(32, 0xffff8000U, __Vfunc_sat16__5__val)
                                               ? 0x8000U
                                               : (0xffffU 
                                                  & __Vfunc_sat16__5__val)));
            __Vfunc_sat_add16__4__Vfuncout = __Vfunc_sat16__5__Vfuncout;
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hbeace55a__0 
                = __Vfunc_sat_add16__4__Vfuncout;
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[3U] 
                = ((0xffc0003fU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[3U]) 
                   | ((IData)(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hbeace55a__0) 
                      << 6U));
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hc0feed61__0 
                = (0xffffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[2U]);
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[2U] 
                = ((0x3fffffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[2U]) 
                   | ((IData)(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hc0feed61__0) 
                      << 0x16U));
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[3U] 
                = ((0xffffffc0U & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[3U]) 
                   | ((IData)(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hc0feed61__0) 
                      >> 0xaU));
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hbeb5e278__0 
                = (0xfU & (vlSelfRef.sphere_gen_top__DOT__pt_pose_in[0U] 
                           >> 4U));
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[2U] 
                = ((0xffff0fffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[2U]) 
                   | ((IData)(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hbeb5e278__0) 
                      << 0xcU));
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hbe785f12__0 
                = (0x3fU & ((IData)(1U) + (IData)(vlSelfRef.sphere_gen_top__DOT__pt_base_idx_in)));
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[2U] 
                = ((0xffc0ffffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[2U]) 
                   | ((IData)(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hbe785f12__0) 
                      << 0x10U));
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[2U] 
                = (0x800U | vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[2U]);
        } else {
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[2U] 
                = (0x7ffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[2U]);
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[3U] = 0U;
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[4U] 
                = (0xffc00000U & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[4U]);
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[2U] 
                = (0xfffff7ffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[2U]);
        }
        if ((4U & (IData)(vlSelfRef.sphere_gen_top__DOT__pt_mask_in))) {
            __Vfunc_sat_add16__0__b = (0xffffU & (vlSelfRef.sphere_gen_top__DOT__pt_pose_in[1U] 
                                                  >> 8U));
            __Vfunc_sat_add16__0__a = (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[5U] 
                                       >> 0x10U);
            __Vfunc_sat_add16__0__sum_ext = ((((- (IData)(
                                                          (1U 
                                                           & ((IData)(__Vfunc_sat_add16__0__a) 
                                                              >> 0xfU)))) 
                                               << 0x10U) 
                                              | (IData)(__Vfunc_sat_add16__0__a)) 
                                             + (((- (IData)(
                                                            (1U 
                                                             & ((IData)(__Vfunc_sat_add16__0__b) 
                                                                >> 0xfU)))) 
                                                 << 0x10U) 
                                                | (IData)(__Vfunc_sat_add16__0__b)));
            __Vfunc_sat16__1__val = __Vfunc_sat_add16__0__sum_ext;
            __Vfunc_sat16__1__Vfuncout = (VL_LTS_III(32, 0x7fffU, __Vfunc_sat16__1__val)
                                           ? 0x7fffU
                                           : (VL_GTS_III(32, 0xffff8000U, __Vfunc_sat16__1__val)
                                               ? 0x8000U
                                               : (0xffffU 
                                                  & __Vfunc_sat16__1__val)));
            __Vfunc_sat_add16__0__Vfuncout = __Vfunc_sat16__1__Vfuncout;
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hc131585c__0 
                = __Vfunc_sat_add16__0__Vfuncout;
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[6U] 
                = ((0x1ffffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[6U]) 
                   | ((IData)(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hc131585c__0) 
                      << 0x11U));
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[7U] 
                = ((0xfffffffeU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[7U]) 
                   | ((IData)(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hc131585c__0) 
                      >> 0xfU));
            __Vfunc_sat_add16__2__b = (0xffffU & ((
                                                   vlSelfRef.sphere_gen_top__DOT__pt_pose_in[1U] 
                                                   << 8U) 
                                                  | (vlSelfRef.sphere_gen_top__DOT__pt_pose_in[0U] 
                                                     >> 0x18U)));
            __Vfunc_sat_add16__2__a = (0xffffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[5U]);
            __Vfunc_sat_add16__2__sum_ext = ((((- (IData)(
                                                          (1U 
                                                           & ((IData)(__Vfunc_sat_add16__2__a) 
                                                              >> 0xfU)))) 
                                               << 0x10U) 
                                              | (IData)(__Vfunc_sat_add16__2__a)) 
                                             + (((- (IData)(
                                                            (1U 
                                                             & ((IData)(__Vfunc_sat_add16__2__b) 
                                                                >> 0xfU)))) 
                                                 << 0x10U) 
                                                | (IData)(__Vfunc_sat_add16__2__b)));
            __Vfunc_sat16__3__val = __Vfunc_sat_add16__2__sum_ext;
            __Vfunc_sat16__3__Vfuncout = (VL_LTS_III(32, 0x7fffU, __Vfunc_sat16__3__val)
                                           ? 0x7fffU
                                           : (VL_GTS_III(32, 0xffff8000U, __Vfunc_sat16__3__val)
                                               ? 0x8000U
                                               : (0xffffU 
                                                  & __Vfunc_sat16__3__val)));
            __Vfunc_sat_add16__2__Vfuncout = __Vfunc_sat16__3__Vfuncout;
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hc0fce32b__0 
                = __Vfunc_sat_add16__2__Vfuncout;
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[6U] 
                = ((0xfffe0001U & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[6U]) 
                   | ((IData)(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hc0fce32b__0) 
                      << 1U));
            __Vfunc_sat_add16__4__b = (0xffffU & (vlSelfRef.sphere_gen_top__DOT__pt_pose_in[0U] 
                                                  >> 8U));
            __Vfunc_sat_add16__4__a = (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[4U] 
                                       >> 0x10U);
            __Vfunc_sat_add16__4__sum_ext = ((((- (IData)(
                                                          (1U 
                                                           & ((IData)(__Vfunc_sat_add16__4__a) 
                                                              >> 0xfU)))) 
                                               << 0x10U) 
                                              | (IData)(__Vfunc_sat_add16__4__a)) 
                                             + (((- (IData)(
                                                            (1U 
                                                             & ((IData)(__Vfunc_sat_add16__4__b) 
                                                                >> 0xfU)))) 
                                                 << 0x10U) 
                                                | (IData)(__Vfunc_sat_add16__4__b)));
            __Vfunc_sat16__5__val = __Vfunc_sat_add16__4__sum_ext;
            __Vfunc_sat16__5__Vfuncout = (VL_LTS_III(32, 0x7fffU, __Vfunc_sat16__5__val)
                                           ? 0x7fffU
                                           : (VL_GTS_III(32, 0xffff8000U, __Vfunc_sat16__5__val)
                                               ? 0x8000U
                                               : (0xffffU 
                                                  & __Vfunc_sat16__5__val)));
            __Vfunc_sat_add16__4__Vfuncout = __Vfunc_sat16__5__Vfuncout;
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hbeace55a__0 
                = __Vfunc_sat_add16__4__Vfuncout;
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[5U] 
                = ((0x1ffffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[5U]) 
                   | ((IData)(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hbeace55a__0) 
                      << 0x11U));
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[6U] 
                = ((0xfffffffeU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[6U]) 
                   | ((IData)(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hbeace55a__0) 
                      >> 0xfU));
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hc0feed61__0 
                = (0xffffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[4U]);
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[5U] 
                = ((0xfffe0001U & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[5U]) 
                   | ((IData)(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hc0feed61__0) 
                      << 1U));
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hbeb5e278__0 
                = (0xfU & (vlSelfRef.sphere_gen_top__DOT__pt_pose_in[0U] 
                           >> 4U));
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[4U] 
                = ((0xf87fffffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[4U]) 
                   | ((IData)(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hbeb5e278__0) 
                      << 0x17U));
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hbe785f12__0 
                = (0x3fU & ((IData)(2U) + (IData)(vlSelfRef.sphere_gen_top__DOT__pt_base_idx_in)));
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[4U] 
                = ((0x7ffffffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[4U]) 
                   | ((IData)(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hbe785f12__0) 
                      << 0x1bU));
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[5U] 
                = ((0xfffffffeU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[5U]) 
                   | ((IData)(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hbe785f12__0) 
                      >> 5U));
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[4U] 
                = (0x400000U | vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[4U]);
        } else {
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[4U] 
                = (0x3fffffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[4U]);
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[5U] = 0U;
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[6U] = 0U;
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[7U] 
                = (0xfffffffeU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[7U]);
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[4U] 
                = (0xffbfffffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[4U]);
        }
        if ((8U & (IData)(vlSelfRef.sphere_gen_top__DOT__pt_mask_in))) {
            __Vfunc_sat_add16__0__b = (0xffffU & (vlSelfRef.sphere_gen_top__DOT__pt_pose_in[1U] 
                                                  >> 8U));
            __Vfunc_sat_add16__0__a = (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[7U] 
                                       >> 0x10U);
            __Vfunc_sat_add16__0__sum_ext = ((((- (IData)(
                                                          (1U 
                                                           & ((IData)(__Vfunc_sat_add16__0__a) 
                                                              >> 0xfU)))) 
                                               << 0x10U) 
                                              | (IData)(__Vfunc_sat_add16__0__a)) 
                                             + (((- (IData)(
                                                            (1U 
                                                             & ((IData)(__Vfunc_sat_add16__0__b) 
                                                                >> 0xfU)))) 
                                                 << 0x10U) 
                                                | (IData)(__Vfunc_sat_add16__0__b)));
            __Vfunc_sat16__1__val = __Vfunc_sat_add16__0__sum_ext;
            __Vfunc_sat16__1__Vfuncout = (VL_LTS_III(32, 0x7fffU, __Vfunc_sat16__1__val)
                                           ? 0x7fffU
                                           : (VL_GTS_III(32, 0xffff8000U, __Vfunc_sat16__1__val)
                                               ? 0x8000U
                                               : (0xffffU 
                                                  & __Vfunc_sat16__1__val)));
            __Vfunc_sat_add16__0__Vfuncout = __Vfunc_sat16__1__Vfuncout;
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hc131585c__0 
                = __Vfunc_sat_add16__0__Vfuncout;
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[8U] 
                = ((0xfffffffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[8U]) 
                   | ((IData)(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hc131585c__0) 
                      << 0x1cU));
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[9U] 
                = (0xfffU & ((IData)(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hc131585c__0) 
                             >> 4U));
            __Vfunc_sat_add16__2__b = (0xffffU & ((
                                                   vlSelfRef.sphere_gen_top__DOT__pt_pose_in[1U] 
                                                   << 8U) 
                                                  | (vlSelfRef.sphere_gen_top__DOT__pt_pose_in[0U] 
                                                     >> 0x18U)));
            __Vfunc_sat_add16__2__a = (0xffffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[7U]);
            __Vfunc_sat_add16__2__sum_ext = ((((- (IData)(
                                                          (1U 
                                                           & ((IData)(__Vfunc_sat_add16__2__a) 
                                                              >> 0xfU)))) 
                                               << 0x10U) 
                                              | (IData)(__Vfunc_sat_add16__2__a)) 
                                             + (((- (IData)(
                                                            (1U 
                                                             & ((IData)(__Vfunc_sat_add16__2__b) 
                                                                >> 0xfU)))) 
                                                 << 0x10U) 
                                                | (IData)(__Vfunc_sat_add16__2__b)));
            __Vfunc_sat16__3__val = __Vfunc_sat_add16__2__sum_ext;
            __Vfunc_sat16__3__Vfuncout = (VL_LTS_III(32, 0x7fffU, __Vfunc_sat16__3__val)
                                           ? 0x7fffU
                                           : (VL_GTS_III(32, 0xffff8000U, __Vfunc_sat16__3__val)
                                               ? 0x8000U
                                               : (0xffffU 
                                                  & __Vfunc_sat16__3__val)));
            __Vfunc_sat_add16__2__Vfuncout = __Vfunc_sat16__3__Vfuncout;
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hc0fce32b__0 
                = __Vfunc_sat_add16__2__Vfuncout;
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[8U] 
                = ((0xf0000fffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[8U]) 
                   | ((IData)(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hc0fce32b__0) 
                      << 0xcU));
            __Vfunc_sat_add16__4__b = (0xffffU & (vlSelfRef.sphere_gen_top__DOT__pt_pose_in[0U] 
                                                  >> 8U));
            __Vfunc_sat_add16__4__a = (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[6U] 
                                       >> 0x10U);
            __Vfunc_sat_add16__4__sum_ext = ((((- (IData)(
                                                          (1U 
                                                           & ((IData)(__Vfunc_sat_add16__4__a) 
                                                              >> 0xfU)))) 
                                               << 0x10U) 
                                              | (IData)(__Vfunc_sat_add16__4__a)) 
                                             + (((- (IData)(
                                                            (1U 
                                                             & ((IData)(__Vfunc_sat_add16__4__b) 
                                                                >> 0xfU)))) 
                                                 << 0x10U) 
                                                | (IData)(__Vfunc_sat_add16__4__b)));
            __Vfunc_sat16__5__val = __Vfunc_sat_add16__4__sum_ext;
            __Vfunc_sat16__5__Vfuncout = (VL_LTS_III(32, 0x7fffU, __Vfunc_sat16__5__val)
                                           ? 0x7fffU
                                           : (VL_GTS_III(32, 0xffff8000U, __Vfunc_sat16__5__val)
                                               ? 0x8000U
                                               : (0xffffU 
                                                  & __Vfunc_sat16__5__val)));
            __Vfunc_sat_add16__4__Vfuncout = __Vfunc_sat16__5__Vfuncout;
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hbeace55a__0 
                = __Vfunc_sat_add16__4__Vfuncout;
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[7U] 
                = ((0xfffffffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[7U]) 
                   | ((IData)(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hbeace55a__0) 
                      << 0x1cU));
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[8U] 
                = ((0xfffff000U & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[8U]) 
                   | ((IData)(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hbeace55a__0) 
                      >> 4U));
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hc0feed61__0 
                = (0xffffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[6U]);
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[7U] 
                = ((0xf0000fffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[7U]) 
                   | ((IData)(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hc0feed61__0) 
                      << 0xcU));
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hbeb5e278__0 
                = (0xfU & (vlSelfRef.sphere_gen_top__DOT__pt_pose_in[0U] 
                           >> 4U));
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[7U] 
                = ((0xffffffc3U & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[7U]) 
                   | ((IData)(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hbeb5e278__0) 
                      << 2U));
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hbe785f12__0 
                = (0x3fU & ((IData)(3U) + (IData)(vlSelfRef.sphere_gen_top__DOT__pt_base_idx_in)));
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[7U] 
                = ((0xfffff03fU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[7U]) 
                   | ((IData)(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hbe785f12__0) 
                      << 6U));
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[7U] 
                = (2U | vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[7U]);
        } else {
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[7U] 
                = (1U & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[7U]);
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[8U] = 0U;
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[9U] = 0U;
            vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[7U] 
                = (0xfffffffdU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[7U]);
        }
        if ((0U == (IData)(vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__state))) {
            __Vdly__sphere_gen_top__DOT__u_fk_engine__DOT__pose_valid = 0U;
            if (vlSelfRef.angles_valid_i) {
                __Vdly__sphere_gen_top__DOT__u_fk_engine__DOT__link_cnt = 0U;
            }
        } else if ((1U == (IData)(vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__state))) {
            if ((1U & ((IData)(vlSelfRef.sphere_gen_top__DOT__fk_pose_ready) 
                       | (~ (IData)(vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_valid))))) {
                __Vdly__sphere_gen_top__DOT__u_fk_engine__DOT__pose_valid = 1U;
                vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[0U] 
                    = ((0xffffff0fU & vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[0U]) 
                       | ((IData)(vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__link_cnt) 
                          << 4U));
                vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[5U] 
                    = (0xffffffU & vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[5U]);
                vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[6U] = 0x40U;
                vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[3U] 
                    = (0xffffffU & vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[3U]);
                vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[4U] 
                    = (0x40U | (0xffffff00U & vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[4U]));
                vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[1U] 
                    = (0xffffffU & vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[1U]);
                vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[2U] 
                    = (0x40U | (0xffffff00U & vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[2U]));
                vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[4U] 
                    = (0xffU & vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[4U]);
                vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[5U] 
                    = (0xff000000U & vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[5U]);
                vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[2U] 
                    = (0xffU & vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[2U]);
                vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[3U] 
                    = (0xff000000U & vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[3U]);
                vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[0U] 
                    = ((0xffU & vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[0U]) 
                       | ((IData)(((QData)((IData)(vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__link_cnt)) 
                                   << 0x20U)) << 8U));
                vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[1U] 
                    = ((0xff000000U & vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[1U]) 
                       | (((IData)(((QData)((IData)(vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__link_cnt)) 
                                    << 0x20U)) >> 0x18U) 
                          | ((IData)((((QData)((IData)(vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__link_cnt)) 
                                       << 0x20U) >> 0x20U)) 
                             << 8U)));
                if ((0xfU != (IData)(vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__link_cnt))) {
                    __Vdly__sphere_gen_top__DOT__u_fk_engine__DOT__link_cnt 
                        = (0xfU & ((IData)(1U) + (IData)(vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__link_cnt)));
                }
            }
        } else if ((2U == (IData)(vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__state))) {
            __Vdly__sphere_gen_top__DOT__u_fk_engine__DOT__pose_valid = 0U;
        }
        vlSelfRef.sphere_gen_top__DOT__state = vlSelfRef.sphere_gen_top__DOT__next_state;
        vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__state 
            = vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__next_state;
    } else {
        __Vdly__sphere_gen_top__DOT__global_sphere_cnt = 0U;
        __Vdly__sphere_gen_top__DOT__current_row = 0U;
        __Vdly__sphere_gen_top__DOT__spheres_processed = 0U;
        vlSelfRef.sphere_gen_top__DOT__mask_d1 = 0U;
        vlSelfRef.sphere_gen_top__DOT__pose_d1[0U] = 0U;
        vlSelfRef.sphere_gen_top__DOT__pose_d1[1U] = 0U;
        vlSelfRef.sphere_gen_top__DOT__pose_d1[2U] = 0U;
        vlSelfRef.sphere_gen_top__DOT__pose_d1[3U] = 0U;
        vlSelfRef.sphere_gen_top__DOT__pose_d1[4U] = 0U;
        vlSelfRef.sphere_gen_top__DOT__pose_d1[5U] = 0U;
        vlSelfRef.sphere_gen_top__DOT__pose_d1[6U] = 0U;
        vlSelfRef.sphere_gen_top__DOT__base_idx_d1 = 0U;
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[0U] 
            = Vtop__ConstPool__CONST_h9e67c271_0[0U];
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[1U] 
            = Vtop__ConstPool__CONST_h9e67c271_0[1U];
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[2U] 
            = Vtop__ConstPool__CONST_h9e67c271_0[2U];
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[3U] 
            = Vtop__ConstPool__CONST_h9e67c271_0[3U];
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[4U] 
            = Vtop__ConstPool__CONST_h9e67c271_0[4U];
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[5U] 
            = Vtop__ConstPool__CONST_h9e67c271_0[5U];
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[6U] 
            = Vtop__ConstPool__CONST_h9e67c271_0[6U];
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[7U] 
            = Vtop__ConstPool__CONST_h9e67c271_0[7U];
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[0U] = 0U;
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[1U] = 0U;
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[2U] = 0U;
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[3U] = 0U;
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[4U] = 0U;
        vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[0U] 
            = Vtop__ConstPool__CONST_hc019ca60_0[0U];
        vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[1U] 
            = Vtop__ConstPool__CONST_hc019ca60_0[1U];
        vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[2U] 
            = Vtop__ConstPool__CONST_hc019ca60_0[2U];
        vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[3U] 
            = Vtop__ConstPool__CONST_hc019ca60_0[3U];
        vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[4U] 
            = Vtop__ConstPool__CONST_hc019ca60_0[4U];
        vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[5U] 
            = Vtop__ConstPool__CONST_hc019ca60_0[5U];
        vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[6U] 
            = Vtop__ConstPool__CONST_hc019ca60_0[6U];
        vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[7U] 
            = Vtop__ConstPool__CONST_hc019ca60_0[7U];
        vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[8U] 
            = Vtop__ConstPool__CONST_hc019ca60_0[8U];
        vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[9U] 
            = Vtop__ConstPool__CONST_hc019ca60_0[9U];
        __Vdly__sphere_gen_top__DOT__u_fk_engine__DOT__link_cnt = 0U;
        __Vdly__sphere_gen_top__DOT__u_fk_engine__DOT__pose_valid = 0U;
        vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[0U] = 0U;
        vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[1U] = 0U;
        vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[2U] = 0U;
        vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[3U] = 0U;
        vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[4U] = 0U;
        vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[5U] = 0U;
        vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[6U] = 0U;
        vlSelfRef.sphere_gen_top__DOT__state = 0U;
        vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__state = 0U;
    }
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__valid_o 
        = ((IData)(vlSelfRef.rst_n) && (IData)(vlSelfRef.sphere_gen_top__DOT__pt_valid_in));
    vlSelfRef.sphere_gen_top__DOT__sram_req_d1 = ((IData)(vlSelfRef.rst_n) 
                                                  && (IData)(vlSelfRef.sphere_gen_top__DOT__sram_read_req));
    vlSelfRef.sphere_gen_top__DOT__spheres_processed 
        = __Vdly__sphere_gen_top__DOT__spheres_processed;
    vlSelfRef.sphere_gen_top__DOT__current_row = __Vdly__sphere_gen_top__DOT__current_row;
    vlSelfRef.sphere_gen_top__DOT__global_sphere_cnt 
        = __Vdly__sphere_gen_top__DOT__global_sphere_cnt;
    vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__link_cnt 
        = __Vdly__sphere_gen_top__DOT__u_fk_engine__DOT__link_cnt;
    vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_valid 
        = __Vdly__sphere_gen_top__DOT__u_fk_engine__DOT__pose_valid;
    vlSelfRef.sphere_gen_top__DOT__sram_row_idx = vlSelfRef.sphere_gen_top__DOT__current_row;
    vlSelfRef.sphere_valid_o = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__valid_o;
    vlSelfRef.sphere_gen_top__DOT__sphere_valid_o = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__valid_o;
    vlSelfRef.sphere_gen_top__DOT__pt_valid_in = vlSelfRef.sphere_gen_top__DOT__sram_req_d1;
    vlSelfRef.sphere_gen_top__DOT__pt_mask_in = vlSelfRef.sphere_gen_top__DOT__mask_d1;
    vlSelfRef.sphere_gen_top__DOT__pt_pose_in[0U] = 
        vlSelfRef.sphere_gen_top__DOT__pose_d1[0U];
    vlSelfRef.sphere_gen_top__DOT__pt_pose_in[1U] = 
        vlSelfRef.sphere_gen_top__DOT__pose_d1[1U];
    vlSelfRef.sphere_gen_top__DOT__pt_pose_in[2U] = 
        vlSelfRef.sphere_gen_top__DOT__pose_d1[2U];
    vlSelfRef.sphere_gen_top__DOT__pt_pose_in[3U] = 
        vlSelfRef.sphere_gen_top__DOT__pose_d1[3U];
    vlSelfRef.sphere_gen_top__DOT__pt_pose_in[4U] = 
        vlSelfRef.sphere_gen_top__DOT__pose_d1[4U];
    vlSelfRef.sphere_gen_top__DOT__pt_pose_in[5U] = 
        vlSelfRef.sphere_gen_top__DOT__pose_d1[5U];
    vlSelfRef.sphere_gen_top__DOT__pt_pose_in[6U] = 
        vlSelfRef.sphere_gen_top__DOT__pose_d1[6U];
    vlSelfRef.sphere_gen_top__DOT__pt_base_idx_in = vlSelfRef.sphere_gen_top__DOT__base_idx_d1;
    vlSelfRef.sphere_gen_top__DOT__sram_rdata[0U] = 
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[0U];
    vlSelfRef.sphere_gen_top__DOT__sram_rdata[1U] = 
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[1U];
    vlSelfRef.sphere_gen_top__DOT__sram_rdata[2U] = 
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[2U];
    vlSelfRef.sphere_gen_top__DOT__sram_rdata[3U] = 
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[3U];
    vlSelfRef.sphere_gen_top__DOT__sram_rdata[4U] = 
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[4U];
    vlSelfRef.sphere_gen_top__DOT__sram_rdata[5U] = 
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[5U];
    vlSelfRef.sphere_gen_top__DOT__sram_rdata[6U] = 
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[6U];
    vlSelfRef.sphere_gen_top__DOT__sram_rdata[7U] = 
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[7U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[0U] 
        = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[0U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[1U] 
        = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[1U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[2U] 
        = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[2U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[3U] 
        = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[3U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[4U] 
        = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[4U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[5U] 
        = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[5U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[6U] 
        = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[6U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[7U] 
        = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[7U];
    vlSelfRef.sphere_gen_top__DOT__pt_spheres_in[0U] 
        = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[0U];
    vlSelfRef.sphere_gen_top__DOT__pt_spheres_in[1U] 
        = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[1U];
    vlSelfRef.sphere_gen_top__DOT__pt_spheres_in[2U] 
        = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[2U];
    vlSelfRef.sphere_gen_top__DOT__pt_spheres_in[3U] 
        = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[3U];
    vlSelfRef.sphere_gen_top__DOT__pt_spheres_in[4U] 
        = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[4U];
    vlSelfRef.sphere_gen_top__DOT__pt_spheres_in[5U] 
        = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[5U];
    vlSelfRef.sphere_gen_top__DOT__pt_spheres_in[6U] 
        = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[6U];
    vlSelfRef.sphere_gen_top__DOT__pt_spheres_in[7U] 
        = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o[7U];
    sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[0U] 
        = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[0U];
    sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[1U] 
        = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[1U];
    sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[2U] 
        = (0x7ffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[2U]);
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[0U] 
        = sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[0U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[1U] 
        = sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[1U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[2U] 
        = ((0xfffff800U & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[2U]) 
           | sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[2U]);
    sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[0U] 
        = ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[3U] 
            << 0x15U) | (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[2U] 
                         >> 0xbU));
    sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[1U] 
        = ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[4U] 
            << 0x15U) | (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[3U] 
                         >> 0xbU));
    sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[2U] 
        = (0x7ffU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[4U] 
                     >> 0xbU));
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[2U] 
        = ((0x7ffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[2U]) 
           | (sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[0U] 
              << 0xbU));
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[3U] 
        = ((sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[0U] 
            >> 0x15U) | (sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[1U] 
                         << 0xbU));
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[4U] 
        = ((0xffc00000U & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[4U]) 
           | ((sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[1U] 
               >> 0x15U) | (sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[2U] 
                            << 0xbU)));
    sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[0U] 
        = ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[5U] 
            << 0xaU) | (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[4U] 
                        >> 0x16U));
    sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[1U] 
        = ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[6U] 
            << 0xaU) | (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[5U] 
                        >> 0x16U));
    sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[2U] 
        = (0x7ffU & ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[7U] 
                      << 0xaU) | (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[6U] 
                                  >> 0x16U)));
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[4U] 
        = ((0x3fffffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[4U]) 
           | (sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[0U] 
              << 0x16U));
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[5U] 
        = ((sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[0U] 
            >> 0xaU) | (sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[1U] 
                        << 0x16U));
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[6U] 
        = ((sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[1U] 
            >> 0xaU) | (sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[2U] 
                        << 0x16U));
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[7U] 
        = ((0xfffffffeU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[7U]) 
           | (sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[2U] 
              >> 0xaU));
    sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[0U] 
        = ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[8U] 
            << 0x1fU) | (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[7U] 
                         >> 1U));
    sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[1U] 
        = ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[9U] 
            << 0x1fU) | (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[8U] 
                         >> 1U));
    sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[2U] 
        = (0x7ffU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[9U] 
                     >> 1U));
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[7U] 
        = ((1U & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[7U]) 
           | (sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[0U] 
              << 1U));
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[8U] 
        = ((sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[0U] 
            >> 0x1fU) | (sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[1U] 
                         << 1U));
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[9U] 
        = (0xfffU & ((sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[1U] 
                      >> 0x1fU) | (sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hf1354dd5__0[2U] 
                                   << 1U)));
    vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_valid_o 
        = vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_valid;
    vlSelfRef.sphere_gen_top__DOT__fk_pose_valid = vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_valid;
    vlSelfRef.sphere_gen_top__DOT__fk_pose_data[0U] 
        = vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[0U];
    vlSelfRef.sphere_gen_top__DOT__fk_pose_data[1U] 
        = vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[1U];
    vlSelfRef.sphere_gen_top__DOT__fk_pose_data[2U] 
        = vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[2U];
    vlSelfRef.sphere_gen_top__DOT__fk_pose_data[3U] 
        = vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[3U];
    vlSelfRef.sphere_gen_top__DOT__fk_pose_data[4U] 
        = vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[4U];
    vlSelfRef.sphere_gen_top__DOT__fk_pose_data[5U] 
        = vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[5U];
    vlSelfRef.sphere_gen_top__DOT__fk_pose_data[6U] 
        = vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[6U];
    vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[0U] 
        = vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[0U];
    vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[1U] 
        = vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[1U];
    vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[2U] 
        = vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[2U];
    vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[3U] 
        = vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[3U];
    vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[4U] 
        = vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[4U];
    vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[5U] 
        = vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[5U];
    vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[6U] 
        = vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[6U];
    vlSelfRef.sphere_gen_top__DOT__sram_link_id = (0xfU 
                                                   & (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[0U] 
                                                      >> 4U));
    vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__row_idx_i 
        = vlSelfRef.sphere_gen_top__DOT__sram_row_idx;
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__valid_i 
        = vlSelfRef.sphere_gen_top__DOT__pt_valid_in;
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__valid_mask_i 
        = vlSelfRef.sphere_gen_top__DOT__pt_mask_in;
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[0U] 
        = vlSelfRef.sphere_gen_top__DOT__pt_pose_in[0U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[1U] 
        = vlSelfRef.sphere_gen_top__DOT__pt_pose_in[1U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[2U] 
        = vlSelfRef.sphere_gen_top__DOT__pt_pose_in[2U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[3U] 
        = vlSelfRef.sphere_gen_top__DOT__pt_pose_in[3U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[4U] 
        = vlSelfRef.sphere_gen_top__DOT__pt_pose_in[4U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[5U] 
        = vlSelfRef.sphere_gen_top__DOT__pt_pose_in[5U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[6U] 
        = vlSelfRef.sphere_gen_top__DOT__pt_pose_in[6U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__base_sphere_idx_i 
        = vlSelfRef.sphere_gen_top__DOT__pt_base_idx_in;
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres_i[0U] 
        = vlSelfRef.sphere_gen_top__DOT__pt_spheres_in[0U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres_i[1U] 
        = vlSelfRef.sphere_gen_top__DOT__pt_spheres_in[1U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres_i[2U] 
        = vlSelfRef.sphere_gen_top__DOT__pt_spheres_in[2U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres_i[3U] 
        = vlSelfRef.sphere_gen_top__DOT__pt_spheres_in[3U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres_i[4U] 
        = vlSelfRef.sphere_gen_top__DOT__pt_spheres_in[4U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres_i[5U] 
        = vlSelfRef.sphere_gen_top__DOT__pt_spheres_in[5U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres_i[6U] 
        = vlSelfRef.sphere_gen_top__DOT__pt_spheres_in[6U];
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres_i[7U] 
        = vlSelfRef.sphere_gen_top__DOT__pt_spheres_in[7U];
    vlSelfRef.sphere_data_o[0U] = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[0U];
    vlSelfRef.sphere_data_o[1U] = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[1U];
    vlSelfRef.sphere_data_o[2U] = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[2U];
    vlSelfRef.sphere_data_o[3U] = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[3U];
    vlSelfRef.sphere_data_o[4U] = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[4U];
    vlSelfRef.sphere_data_o[5U] = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[5U];
    vlSelfRef.sphere_data_o[6U] = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[6U];
    vlSelfRef.sphere_data_o[7U] = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[7U];
    vlSelfRef.sphere_data_o[8U] = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[8U];
    vlSelfRef.sphere_data_o[9U] = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[9U];
    vlSelfRef.sphere_gen_top__DOT__sphere_data_o[0U] 
        = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[0U];
    vlSelfRef.sphere_gen_top__DOT__sphere_data_o[1U] 
        = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[1U];
    vlSelfRef.sphere_gen_top__DOT__sphere_data_o[2U] 
        = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[2U];
    vlSelfRef.sphere_gen_top__DOT__sphere_data_o[3U] 
        = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[3U];
    vlSelfRef.sphere_gen_top__DOT__sphere_data_o[4U] 
        = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[4U];
    vlSelfRef.sphere_gen_top__DOT__sphere_data_o[5U] 
        = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[5U];
    vlSelfRef.sphere_gen_top__DOT__sphere_data_o[6U] 
        = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[6U];
    vlSelfRef.sphere_gen_top__DOT__sphere_data_o[7U] 
        = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[7U];
    vlSelfRef.sphere_gen_top__DOT__sphere_data_o[8U] 
        = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[8U];
    vlSelfRef.sphere_gen_top__DOT__sphere_data_o[9U] 
        = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[9U];
    vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__link_id_i 
        = vlSelfRef.sphere_gen_top__DOT__sram_link_id;
    vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__current_entry 
        = ((0x9fU >= (0xffU & ((IData)(0xaU) * (IData)(vlSelfRef.sphere_gen_top__DOT__sram_link_id))))
            ? (0x3ffU & (((0U == (0x1fU & ((IData)(0xaU) 
                                           * (IData)(vlSelfRef.sphere_gen_top__DOT__sram_link_id))))
                           ? 0U : (vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[
                                   (((IData)(9U) + 
                                     (0xffU & ((IData)(0xaU) 
                                               * (IData)(vlSelfRef.sphere_gen_top__DOT__sram_link_id)))) 
                                    >> 5U)] << ((IData)(0x20U) 
                                                - (0x1fU 
                                                   & ((IData)(0xaU) 
                                                      * (IData)(vlSelfRef.sphere_gen_top__DOT__sram_link_id)))))) 
                         | (vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[
                            (7U & (((IData)(0xaU) * (IData)(vlSelfRef.sphere_gen_top__DOT__sram_link_id)) 
                                   >> 5U))] >> (0x1fU 
                                                & ((IData)(0xaU) 
                                                   * (IData)(vlSelfRef.sphere_gen_top__DOT__sram_link_id))))))
            : 0U);
    vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__abs_row_addr 
        = (0xfU & (((IData)(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__current_entry) 
                    >> 6U) + (IData)(vlSelfRef.sphere_gen_top__DOT__sram_row_idx)));
    vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__count_o 
        = (0x3fU & (IData)(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__current_entry));
    vlSelfRef.sphere_gen_top__DOT__remaining_spheres 
        = (0x7fU & ((IData)(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__count_o) 
                    - VL_SHIFTL_III(7,7,32, (IData)(vlSelfRef.sphere_gen_top__DOT__current_row), 2U)));
    vlSelfRef.sphere_gen_top__DOT__sram_count = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__count_o;
    vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__ready_o 
        = (0U == (IData)(vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__state));
    vlSelfRef.sphere_gen_top__DOT__next_state = vlSelfRef.sphere_gen_top__DOT__state;
    vlSelfRef.sphere_gen_top__DOT__sram_read_req = 0U;
    vlSelfRef.sphere_gen_top__DOT__fk_pose_ready = 0U;
    if ((0U == (IData)(vlSelfRef.sphere_gen_top__DOT__state))) {
        if (vlSelfRef.sphere_gen_top__DOT__fk_pose_valid) {
            if ((0U < (IData)(vlSelfRef.sphere_gen_top__DOT__sram_count))) {
                vlSelfRef.sphere_gen_top__DOT__next_state = 1U;
                vlSelfRef.sphere_gen_top__DOT__sram_read_req = 1U;
            }
            if ((0U >= (IData)(vlSelfRef.sphere_gen_top__DOT__sram_count))) {
                vlSelfRef.sphere_gen_top__DOT__fk_pose_ready = 1U;
            }
        }
    } else if ((1U == (IData)(vlSelfRef.sphere_gen_top__DOT__state))) {
        if ((VL_SHIFTL_III(32,32,32, ((IData)(1U) + (IData)(vlSelfRef.sphere_gen_top__DOT__current_row)), 2U) 
             >= (IData)(vlSelfRef.sphere_gen_top__DOT__sram_count))) {
            vlSelfRef.sphere_gen_top__DOT__next_state = 0U;
            vlSelfRef.sphere_gen_top__DOT__fk_pose_ready = 1U;
        } else {
            vlSelfRef.sphere_gen_top__DOT__next_state = 1U;
        }
        vlSelfRef.sphere_gen_top__DOT__sram_read_req = 1U;
    } else {
        vlSelfRef.sphere_gen_top__DOT__next_state = 0U;
    }
    vlSelfRef.angles_ready_o = vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__ready_o;
    vlSelfRef.sphere_gen_top__DOT__angles_ready_o = vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__ready_o;
    vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__read_req_i 
        = vlSelfRef.sphere_gen_top__DOT__sram_read_req;
    vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_ready_i 
        = vlSelfRef.sphere_gen_top__DOT__fk_pose_ready;
    __Vtableidx1 = ((((IData)(vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_valid) 
                      << 8U) | ((IData)(vlSelfRef.sphere_gen_top__DOT__fk_pose_ready) 
                                << 7U)) | (((IData)(vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__link_cnt) 
                                            << 3U) 
                                           | (((IData)(vlSelfRef.angles_valid_i) 
                                               << 2U) 
                                              | (IData)(vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__state))));
    vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__next_state 
        = Vtop__ConstPool__TABLE_h06d9f867_0[__Vtableidx1];
}

VL_INLINE_OPT void Vtop___024root___nba_sequent__TOP__1(Vtop___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtop___024root___nba_sequent__TOP__1\n"); );
    Vtop__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Init
    VlWide<8>/*255:0*/ __VdlyVal__sphere_gen_top__DOT__u_local_geom_sram__DOT__mem__v0;
    VL_ZERO_W(256, __VdlyVal__sphere_gen_top__DOT__u_local_geom_sram__DOT__mem__v0);
    CData/*3:0*/ __VdlyDim0__sphere_gen_top__DOT__u_local_geom_sram__DOT__mem__v0;
    __VdlyDim0__sphere_gen_top__DOT__u_local_geom_sram__DOT__mem__v0 = 0;
    CData/*0:0*/ __VdlySet__sphere_gen_top__DOT__u_local_geom_sram__DOT__mem__v0;
    __VdlySet__sphere_gen_top__DOT__u_local_geom_sram__DOT__mem__v0 = 0;
    // Body
    __VdlySet__sphere_gen_top__DOT__u_local_geom_sram__DOT__mem__v0 = 0U;
    if (vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__sram_we) {
        __VdlyVal__sphere_gen_top__DOT__u_local_geom_sram__DOT__mem__v0[0U] 
            = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__asm_buf[0U];
        __VdlyVal__sphere_gen_top__DOT__u_local_geom_sram__DOT__mem__v0[1U] 
            = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__asm_buf[1U];
        __VdlyVal__sphere_gen_top__DOT__u_local_geom_sram__DOT__mem__v0[2U] 
            = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__asm_buf[2U];
        __VdlyVal__sphere_gen_top__DOT__u_local_geom_sram__DOT__mem__v0[3U] 
            = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__asm_buf[3U];
        __VdlyVal__sphere_gen_top__DOT__u_local_geom_sram__DOT__mem__v0[4U] 
            = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__asm_buf[4U];
        __VdlyVal__sphere_gen_top__DOT__u_local_geom_sram__DOT__mem__v0[5U] 
            = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__asm_buf[5U];
        __VdlyVal__sphere_gen_top__DOT__u_local_geom_sram__DOT__mem__v0[6U] 
            = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__asm_buf[6U];
        __VdlyVal__sphere_gen_top__DOT__u_local_geom_sram__DOT__mem__v0[7U] 
            = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__asm_buf[7U];
        __VdlyDim0__sphere_gen_top__DOT__u_local_geom_sram__DOT__mem__v0 
            = vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__sram_wr_addr;
        __VdlySet__sphere_gen_top__DOT__u_local_geom_sram__DOT__mem__v0 = 1U;
    }
    if (__VdlySet__sphere_gen_top__DOT__u_local_geom_sram__DOT__mem__v0) {
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem[__VdlyDim0__sphere_gen_top__DOT__u_local_geom_sram__DOT__mem__v0][0U] 
            = __VdlyVal__sphere_gen_top__DOT__u_local_geom_sram__DOT__mem__v0[0U];
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem[__VdlyDim0__sphere_gen_top__DOT__u_local_geom_sram__DOT__mem__v0][1U] 
            = __VdlyVal__sphere_gen_top__DOT__u_local_geom_sram__DOT__mem__v0[1U];
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem[__VdlyDim0__sphere_gen_top__DOT__u_local_geom_sram__DOT__mem__v0][2U] 
            = __VdlyVal__sphere_gen_top__DOT__u_local_geom_sram__DOT__mem__v0[2U];
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem[__VdlyDim0__sphere_gen_top__DOT__u_local_geom_sram__DOT__mem__v0][3U] 
            = __VdlyVal__sphere_gen_top__DOT__u_local_geom_sram__DOT__mem__v0[3U];
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem[__VdlyDim0__sphere_gen_top__DOT__u_local_geom_sram__DOT__mem__v0][4U] 
            = __VdlyVal__sphere_gen_top__DOT__u_local_geom_sram__DOT__mem__v0[4U];
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem[__VdlyDim0__sphere_gen_top__DOT__u_local_geom_sram__DOT__mem__v0][5U] 
            = __VdlyVal__sphere_gen_top__DOT__u_local_geom_sram__DOT__mem__v0[5U];
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem[__VdlyDim0__sphere_gen_top__DOT__u_local_geom_sram__DOT__mem__v0][6U] 
            = __VdlyVal__sphere_gen_top__DOT__u_local_geom_sram__DOT__mem__v0[6U];
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem[__VdlyDim0__sphere_gen_top__DOT__u_local_geom_sram__DOT__mem__v0][7U] 
            = __VdlyVal__sphere_gen_top__DOT__u_local_geom_sram__DOT__mem__v0[7U];
    }
}

VL_INLINE_OPT void Vtop___024root___nba_sequent__TOP__2(Vtop___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtop___024root___nba_sequent__TOP__2\n"); );
    Vtop__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Body
    if (vlSelfRef.rst_n) {
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__sram_we = 0U;
        if (vlSelfRef.cfg_we_i) {
            if ((0x80U <= (IData)(vlSelfRef.cfg_addr_i))) {
                VL_ASSIGNSEL_WI(256,32,(0xffU & VL_SHIFTL_III(8,32,32, (IData)(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__asm_ptr), 5U)), vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__asm_buf, vlSelfRef.cfg_wdata_i);
                if ((7U == (IData)(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__asm_ptr))) {
                    vlSelfRef.__Vdly__sphere_gen_top__DOT__u_local_geom_sram__DOT__asm_ptr = 0U;
                    vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__sram_wr_addr 
                        = (0xfU & (((IData)(vlSelfRef.cfg_addr_i) 
                                    - (IData)(0x80U)) 
                                   >> 5U));
                    vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__sram_we = 1U;
                } else {
                    vlSelfRef.__Vdly__sphere_gen_top__DOT__u_local_geom_sram__DOT__asm_ptr 
                        = (7U & ((IData)(1U) + (IData)(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__asm_ptr)));
                }
            }
        }
    } else {
        vlSelfRef.__Vdly__sphere_gen_top__DOT__u_local_geom_sram__DOT__asm_ptr = 0U;
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__sram_we = 0U;
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__sram_wr_addr = 0U;
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__asm_buf[0U] 
            = Vtop__ConstPool__CONST_h9e67c271_0[0U];
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__asm_buf[1U] 
            = Vtop__ConstPool__CONST_h9e67c271_0[1U];
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__asm_buf[2U] 
            = Vtop__ConstPool__CONST_h9e67c271_0[2U];
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__asm_buf[3U] 
            = Vtop__ConstPool__CONST_h9e67c271_0[3U];
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__asm_buf[4U] 
            = Vtop__ConstPool__CONST_h9e67c271_0[4U];
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__asm_buf[5U] 
            = Vtop__ConstPool__CONST_h9e67c271_0[5U];
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__asm_buf[6U] 
            = Vtop__ConstPool__CONST_h9e67c271_0[6U];
        vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__asm_buf[7U] 
            = Vtop__ConstPool__CONST_h9e67c271_0[7U];
    }
    vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__asm_ptr 
        = vlSelfRef.__Vdly__sphere_gen_top__DOT__u_local_geom_sram__DOT__asm_ptr;
}

void Vtop___024root___eval_triggers__act(Vtop___024root* vlSelf);

bool Vtop___024root___eval_phase__act(Vtop___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtop___024root___eval_phase__act\n"); );
    Vtop__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Init
    VlTriggerVec<2> __VpreTriggered;
    CData/*0:0*/ __VactExecute;
    // Body
    Vtop___024root___eval_triggers__act(vlSelf);
    __VactExecute = vlSelfRef.__VactTriggered.any();
    if (__VactExecute) {
        __VpreTriggered.andNot(vlSelfRef.__VactTriggered, vlSelfRef.__VnbaTriggered);
        vlSelfRef.__VnbaTriggered.thisOr(vlSelfRef.__VactTriggered);
        Vtop___024root___eval_act(vlSelf);
    }
    return (__VactExecute);
}

bool Vtop___024root___eval_phase__nba(Vtop___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtop___024root___eval_phase__nba\n"); );
    Vtop__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Init
    CData/*0:0*/ __VnbaExecute;
    // Body
    __VnbaExecute = vlSelfRef.__VnbaTriggered.any();
    if (__VnbaExecute) {
        Vtop___024root___eval_nba(vlSelf);
        vlSelfRef.__VnbaTriggered.clear();
    }
    return (__VnbaExecute);
}

#ifdef VL_DEBUG
VL_ATTR_COLD void Vtop___024root___dump_triggers__ico(Vtop___024root* vlSelf);
#endif  // VL_DEBUG
#ifdef VL_DEBUG
VL_ATTR_COLD void Vtop___024root___dump_triggers__nba(Vtop___024root* vlSelf);
#endif  // VL_DEBUG
#ifdef VL_DEBUG
VL_ATTR_COLD void Vtop___024root___dump_triggers__act(Vtop___024root* vlSelf);
#endif  // VL_DEBUG

void Vtop___024root___eval(Vtop___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtop___024root___eval\n"); );
    Vtop__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Init
    IData/*31:0*/ __VicoIterCount;
    CData/*0:0*/ __VicoContinue;
    IData/*31:0*/ __VnbaIterCount;
    CData/*0:0*/ __VnbaContinue;
    // Body
    __VicoIterCount = 0U;
    vlSelfRef.__VicoFirstIteration = 1U;
    __VicoContinue = 1U;
    while (__VicoContinue) {
        if (VL_UNLIKELY(((0x64U < __VicoIterCount)))) {
#ifdef VL_DEBUG
            Vtop___024root___dump_triggers__ico(vlSelf);
#endif
            VL_FATAL_MT("../../rtl/sgu/sphere_gen_top.sv", 9, "", "Input combinational region did not converge.");
        }
        __VicoIterCount = ((IData)(1U) + __VicoIterCount);
        __VicoContinue = 0U;
        if (Vtop___024root___eval_phase__ico(vlSelf)) {
            __VicoContinue = 1U;
        }
        vlSelfRef.__VicoFirstIteration = 0U;
    }
    __VnbaIterCount = 0U;
    __VnbaContinue = 1U;
    while (__VnbaContinue) {
        if (VL_UNLIKELY(((0x64U < __VnbaIterCount)))) {
#ifdef VL_DEBUG
            Vtop___024root___dump_triggers__nba(vlSelf);
#endif
            VL_FATAL_MT("../../rtl/sgu/sphere_gen_top.sv", 9, "", "NBA region did not converge.");
        }
        __VnbaIterCount = ((IData)(1U) + __VnbaIterCount);
        __VnbaContinue = 0U;
        vlSelfRef.__VactIterCount = 0U;
        vlSelfRef.__VactContinue = 1U;
        while (vlSelfRef.__VactContinue) {
            if (VL_UNLIKELY(((0x64U < vlSelfRef.__VactIterCount)))) {
#ifdef VL_DEBUG
                Vtop___024root___dump_triggers__act(vlSelf);
#endif
                VL_FATAL_MT("../../rtl/sgu/sphere_gen_top.sv", 9, "", "Active region did not converge.");
            }
            vlSelfRef.__VactIterCount = ((IData)(1U) 
                                         + vlSelfRef.__VactIterCount);
            vlSelfRef.__VactContinue = 0U;
            if (Vtop___024root___eval_phase__act(vlSelf)) {
                vlSelfRef.__VactContinue = 1U;
            }
        }
        if (Vtop___024root___eval_phase__nba(vlSelf)) {
            __VnbaContinue = 1U;
        }
    }
}

#ifdef VL_DEBUG
void Vtop___024root___eval_debug_assertions(Vtop___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtop___024root___eval_debug_assertions\n"); );
    Vtop__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Body
    if (VL_UNLIKELY(((vlSelfRef.clk & 0xfeU)))) {
        Verilated::overWidthError("clk");}
    if (VL_UNLIKELY(((vlSelfRef.rst_n & 0xfeU)))) {
        Verilated::overWidthError("rst_n");}
    if (VL_UNLIKELY(((vlSelfRef.cfg_we_i & 0xfeU)))) {
        Verilated::overWidthError("cfg_we_i");}
    if (VL_UNLIKELY(((vlSelfRef.cfg_addr_i & 0xf000U)))) {
        Verilated::overWidthError("cfg_addr_i");}
    if (VL_UNLIKELY(((vlSelfRef.angles_valid_i & 0xfeU)))) {
        Verilated::overWidthError("angles_valid_i");}
    if (VL_UNLIKELY(((vlSelfRef.ready_i & 0xfeU)))) {
        Verilated::overWidthError("ready_i");}
}
#endif  // VL_DEBUG
