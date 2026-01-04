// Verilated -*- C++ -*-
// DESCRIPTION: Verilator output: Tracing implementation internals
#include "verilated_vcd_c.h"
#include "Vtop__Syms.h"


void Vtop___024root__trace_chg_0_sub_0(Vtop___024root* vlSelf, VerilatedVcd::Buffer* bufp);

void Vtop___024root__trace_chg_0(void* voidSelf, VerilatedVcd::Buffer* bufp) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtop___024root__trace_chg_0\n"); );
    // Init
    Vtop___024root* const __restrict vlSelf VL_ATTR_UNUSED = static_cast<Vtop___024root*>(voidSelf);
    Vtop__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    if (VL_UNLIKELY(!vlSymsp->__Vm_activity)) return;
    // Body
    Vtop___024root__trace_chg_0_sub_0((&vlSymsp->TOP), bufp);
}

void Vtop___024root__trace_chg_0_sub_0(Vtop___024root* vlSelf, VerilatedVcd::Buffer* bufp) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtop___024root__trace_chg_0_sub_0\n"); );
    Vtop__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Init
    uint32_t* const oldp VL_ATTR_UNUSED = bufp->oldp(vlSymsp->__Vm_baseCode + 1);
    VlWide<3>/*95:0*/ __Vtemp_3;
    VlWide<3>/*95:0*/ __Vtemp_6;
    VlWide<3>/*95:0*/ __Vtemp_9;
    VlWide<3>/*95:0*/ __Vtemp_12;
    VlWide<3>/*95:0*/ __Vtemp_15;
    VlWide<3>/*95:0*/ __Vtemp_18;
    VlWide<3>/*95:0*/ __Vtemp_21;
    VlWide<3>/*95:0*/ __Vtemp_24;
    VlWide<3>/*95:0*/ __Vtemp_27;
    VlWide<3>/*95:0*/ __Vtemp_30;
    VlWide<3>/*95:0*/ __Vtemp_33;
    VlWide<3>/*95:0*/ __Vtemp_36;
    // Body
    bufp->chgBit(oldp+0,(vlSelfRef.clk));
    bufp->chgBit(oldp+1,(vlSelfRef.rst_n));
    bufp->chgBit(oldp+2,(vlSelfRef.cfg_we_i));
    bufp->chgSData(oldp+3,(vlSelfRef.cfg_addr_i),12);
    bufp->chgIData(oldp+4,(vlSelfRef.cfg_wdata_i),32);
    bufp->chgBit(oldp+5,(vlSelfRef.angles_valid_i));
    bufp->chgBit(oldp+6,(vlSelfRef.angles_ready_o));
    bufp->chgSData(oldp+7,((0xffffU & vlSelfRef.angles_data_i[0U])),16);
    bufp->chgSData(oldp+8,((vlSelfRef.angles_data_i[0U] 
                            >> 0x10U)),16);
    bufp->chgSData(oldp+9,((0xffffU & vlSelfRef.angles_data_i[1U])),16);
    bufp->chgSData(oldp+10,((vlSelfRef.angles_data_i[1U] 
                             >> 0x10U)),16);
    bufp->chgSData(oldp+11,((0xffffU & vlSelfRef.angles_data_i[2U])),16);
    bufp->chgSData(oldp+12,((vlSelfRef.angles_data_i[2U] 
                             >> 0x10U)),16);
    bufp->chgSData(oldp+13,((0xffffU & vlSelfRef.angles_data_i[3U])),16);
    bufp->chgBit(oldp+14,(vlSelfRef.sphere_valid_o));
    bufp->chgBit(oldp+15,(vlSelfRef.ready_i));
    __Vtemp_3[0U] = vlSelfRef.sphere_data_o[0U];
    __Vtemp_3[1U] = vlSelfRef.sphere_data_o[1U];
    __Vtemp_3[2U] = (0x7ffU & vlSelfRef.sphere_data_o[2U]);
    bufp->chgWData(oldp+16,(__Vtemp_3),75);
    __Vtemp_6[0U] = ((vlSelfRef.sphere_data_o[3U] << 0x15U) 
                     | (vlSelfRef.sphere_data_o[2U] 
                        >> 0xbU));
    __Vtemp_6[1U] = ((vlSelfRef.sphere_data_o[4U] << 0x15U) 
                     | (vlSelfRef.sphere_data_o[3U] 
                        >> 0xbU));
    __Vtemp_6[2U] = (0x7ffU & (vlSelfRef.sphere_data_o[4U] 
                               >> 0xbU));
    bufp->chgWData(oldp+19,(__Vtemp_6),75);
    __Vtemp_9[0U] = ((vlSelfRef.sphere_data_o[5U] << 0xaU) 
                     | (vlSelfRef.sphere_data_o[4U] 
                        >> 0x16U));
    __Vtemp_9[1U] = ((vlSelfRef.sphere_data_o[6U] << 0xaU) 
                     | (vlSelfRef.sphere_data_o[5U] 
                        >> 0x16U));
    __Vtemp_9[2U] = (0x7ffU & ((vlSelfRef.sphere_data_o[7U] 
                                << 0xaU) | (vlSelfRef.sphere_data_o[6U] 
                                            >> 0x16U)));
    bufp->chgWData(oldp+22,(__Vtemp_9),75);
    __Vtemp_12[0U] = ((vlSelfRef.sphere_data_o[8U] 
                       << 0x1fU) | (vlSelfRef.sphere_data_o[7U] 
                                    >> 1U));
    __Vtemp_12[1U] = ((vlSelfRef.sphere_data_o[9U] 
                       << 0x1fU) | (vlSelfRef.sphere_data_o[8U] 
                                    >> 1U));
    __Vtemp_12[2U] = (0x7ffU & (vlSelfRef.sphere_data_o[9U] 
                                >> 1U));
    bufp->chgWData(oldp+25,(__Vtemp_12),75);
    bufp->chgBit(oldp+28,(vlSelfRef.sphere_gen_top__DOT__clk));
    bufp->chgBit(oldp+29,(vlSelfRef.sphere_gen_top__DOT__rst_n));
    bufp->chgBit(oldp+30,(vlSelfRef.sphere_gen_top__DOT__cfg_we_i));
    bufp->chgSData(oldp+31,(vlSelfRef.sphere_gen_top__DOT__cfg_addr_i),12);
    bufp->chgIData(oldp+32,(vlSelfRef.sphere_gen_top__DOT__cfg_wdata_i),32);
    bufp->chgBit(oldp+33,(vlSelfRef.sphere_gen_top__DOT__angles_valid_i));
    bufp->chgBit(oldp+34,(vlSelfRef.sphere_gen_top__DOT__angles_ready_o));
    bufp->chgSData(oldp+35,((0xffffU & vlSelfRef.sphere_gen_top__DOT__angles_data_i[0U])),16);
    bufp->chgSData(oldp+36,((vlSelfRef.sphere_gen_top__DOT__angles_data_i[0U] 
                             >> 0x10U)),16);
    bufp->chgSData(oldp+37,((0xffffU & vlSelfRef.sphere_gen_top__DOT__angles_data_i[1U])),16);
    bufp->chgSData(oldp+38,((vlSelfRef.sphere_gen_top__DOT__angles_data_i[1U] 
                             >> 0x10U)),16);
    bufp->chgSData(oldp+39,((0xffffU & vlSelfRef.sphere_gen_top__DOT__angles_data_i[2U])),16);
    bufp->chgSData(oldp+40,((vlSelfRef.sphere_gen_top__DOT__angles_data_i[2U] 
                             >> 0x10U)),16);
    bufp->chgSData(oldp+41,((0xffffU & vlSelfRef.sphere_gen_top__DOT__angles_data_i[3U])),16);
    bufp->chgBit(oldp+42,(vlSelfRef.sphere_gen_top__DOT__sphere_valid_o));
    bufp->chgBit(oldp+43,(vlSelfRef.sphere_gen_top__DOT__ready_i));
    __Vtemp_15[0U] = vlSelfRef.sphere_gen_top__DOT__sphere_data_o[0U];
    __Vtemp_15[1U] = vlSelfRef.sphere_gen_top__DOT__sphere_data_o[1U];
    __Vtemp_15[2U] = (0x7ffU & vlSelfRef.sphere_gen_top__DOT__sphere_data_o[2U]);
    bufp->chgWData(oldp+44,(__Vtemp_15),75);
    __Vtemp_18[0U] = ((vlSelfRef.sphere_gen_top__DOT__sphere_data_o[3U] 
                       << 0x15U) | (vlSelfRef.sphere_gen_top__DOT__sphere_data_o[2U] 
                                    >> 0xbU));
    __Vtemp_18[1U] = ((vlSelfRef.sphere_gen_top__DOT__sphere_data_o[4U] 
                       << 0x15U) | (vlSelfRef.sphere_gen_top__DOT__sphere_data_o[3U] 
                                    >> 0xbU));
    __Vtemp_18[2U] = (0x7ffU & (vlSelfRef.sphere_gen_top__DOT__sphere_data_o[4U] 
                                >> 0xbU));
    bufp->chgWData(oldp+47,(__Vtemp_18),75);
    __Vtemp_21[0U] = ((vlSelfRef.sphere_gen_top__DOT__sphere_data_o[5U] 
                       << 0xaU) | (vlSelfRef.sphere_gen_top__DOT__sphere_data_o[4U] 
                                   >> 0x16U));
    __Vtemp_21[1U] = ((vlSelfRef.sphere_gen_top__DOT__sphere_data_o[6U] 
                       << 0xaU) | (vlSelfRef.sphere_gen_top__DOT__sphere_data_o[5U] 
                                   >> 0x16U));
    __Vtemp_21[2U] = (0x7ffU & ((vlSelfRef.sphere_gen_top__DOT__sphere_data_o[7U] 
                                 << 0xaU) | (vlSelfRef.sphere_gen_top__DOT__sphere_data_o[6U] 
                                             >> 0x16U)));
    bufp->chgWData(oldp+50,(__Vtemp_21),75);
    __Vtemp_24[0U] = ((vlSelfRef.sphere_gen_top__DOT__sphere_data_o[8U] 
                       << 0x1fU) | (vlSelfRef.sphere_gen_top__DOT__sphere_data_o[7U] 
                                    >> 1U));
    __Vtemp_24[1U] = ((vlSelfRef.sphere_gen_top__DOT__sphere_data_o[9U] 
                       << 0x1fU) | (vlSelfRef.sphere_gen_top__DOT__sphere_data_o[8U] 
                                    >> 1U));
    __Vtemp_24[2U] = (0x7ffU & (vlSelfRef.sphere_gen_top__DOT__sphere_data_o[9U] 
                                >> 1U));
    bufp->chgWData(oldp+53,(__Vtemp_24),75);
    bufp->chgBit(oldp+56,(vlSelfRef.sphere_gen_top__DOT__fk_pose_valid));
    bufp->chgBit(oldp+57,(vlSelfRef.sphere_gen_top__DOT__fk_pose_ready));
    bufp->chgSData(oldp+58,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__fk_pose_data[6U] 
                                         << 8U) | (
                                                   vlSelfRef.sphere_gen_top__DOT__fk_pose_data[5U] 
                                                   >> 0x18U)))),16);
    bufp->chgSData(oldp+59,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__fk_pose_data[5U] 
                                        >> 8U))),16);
    bufp->chgSData(oldp+60,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__fk_pose_data[5U] 
                                         << 8U) | (
                                                   vlSelfRef.sphere_gen_top__DOT__fk_pose_data[4U] 
                                                   >> 0x18U)))),16);
    bufp->chgSData(oldp+61,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__fk_pose_data[4U] 
                                        >> 8U))),16);
    bufp->chgSData(oldp+62,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__fk_pose_data[4U] 
                                         << 8U) | (
                                                   vlSelfRef.sphere_gen_top__DOT__fk_pose_data[3U] 
                                                   >> 0x18U)))),16);
    bufp->chgSData(oldp+63,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__fk_pose_data[3U] 
                                        >> 8U))),16);
    bufp->chgSData(oldp+64,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__fk_pose_data[3U] 
                                         << 8U) | (
                                                   vlSelfRef.sphere_gen_top__DOT__fk_pose_data[2U] 
                                                   >> 0x18U)))),16);
    bufp->chgSData(oldp+65,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__fk_pose_data[2U] 
                                        >> 8U))),16);
    bufp->chgSData(oldp+66,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__fk_pose_data[2U] 
                                         << 8U) | (
                                                   vlSelfRef.sphere_gen_top__DOT__fk_pose_data[1U] 
                                                   >> 0x18U)))),16);
    bufp->chgSData(oldp+67,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__fk_pose_data[1U] 
                                        >> 8U))),16);
    bufp->chgSData(oldp+68,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__fk_pose_data[1U] 
                                         << 8U) | (
                                                   vlSelfRef.sphere_gen_top__DOT__fk_pose_data[0U] 
                                                   >> 0x18U)))),16);
    bufp->chgSData(oldp+69,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__fk_pose_data[0U] 
                                        >> 8U))),16);
    bufp->chgCData(oldp+70,((0xfU & (vlSelfRef.sphere_gen_top__DOT__fk_pose_data[0U] 
                                     >> 4U))),4);
    bufp->chgCData(oldp+71,((0xfU & vlSelfRef.sphere_gen_top__DOT__fk_pose_data[0U])),4);
    bufp->chgBit(oldp+72,(vlSelfRef.sphere_gen_top__DOT__sram_read_req));
    bufp->chgCData(oldp+73,(vlSelfRef.sphere_gen_top__DOT__sram_link_id),4);
    bufp->chgCData(oldp+74,(vlSelfRef.sphere_gen_top__DOT__sram_row_idx),6);
    bufp->chgWData(oldp+75,(vlSelfRef.sphere_gen_top__DOT__sram_rdata),256);
    bufp->chgCData(oldp+83,(vlSelfRef.sphere_gen_top__DOT__sram_count),6);
    bufp->chgBit(oldp+84,(vlSelfRef.sphere_gen_top__DOT__pt_valid_in));
    bufp->chgSData(oldp+85,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__pt_pose_in[6U] 
                                         << 8U) | (
                                                   vlSelfRef.sphere_gen_top__DOT__pt_pose_in[5U] 
                                                   >> 0x18U)))),16);
    bufp->chgSData(oldp+86,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__pt_pose_in[5U] 
                                        >> 8U))),16);
    bufp->chgSData(oldp+87,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__pt_pose_in[5U] 
                                         << 8U) | (
                                                   vlSelfRef.sphere_gen_top__DOT__pt_pose_in[4U] 
                                                   >> 0x18U)))),16);
    bufp->chgSData(oldp+88,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__pt_pose_in[4U] 
                                        >> 8U))),16);
    bufp->chgSData(oldp+89,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__pt_pose_in[4U] 
                                         << 8U) | (
                                                   vlSelfRef.sphere_gen_top__DOT__pt_pose_in[3U] 
                                                   >> 0x18U)))),16);
    bufp->chgSData(oldp+90,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__pt_pose_in[3U] 
                                        >> 8U))),16);
    bufp->chgSData(oldp+91,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__pt_pose_in[3U] 
                                         << 8U) | (
                                                   vlSelfRef.sphere_gen_top__DOT__pt_pose_in[2U] 
                                                   >> 0x18U)))),16);
    bufp->chgSData(oldp+92,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__pt_pose_in[2U] 
                                        >> 8U))),16);
    bufp->chgSData(oldp+93,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__pt_pose_in[2U] 
                                         << 8U) | (
                                                   vlSelfRef.sphere_gen_top__DOT__pt_pose_in[1U] 
                                                   >> 0x18U)))),16);
    bufp->chgSData(oldp+94,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__pt_pose_in[1U] 
                                        >> 8U))),16);
    bufp->chgSData(oldp+95,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__pt_pose_in[1U] 
                                         << 8U) | (
                                                   vlSelfRef.sphere_gen_top__DOT__pt_pose_in[0U] 
                                                   >> 0x18U)))),16);
    bufp->chgSData(oldp+96,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__pt_pose_in[0U] 
                                        >> 8U))),16);
    bufp->chgCData(oldp+97,((0xfU & (vlSelfRef.sphere_gen_top__DOT__pt_pose_in[0U] 
                                     >> 4U))),4);
    bufp->chgCData(oldp+98,((0xfU & vlSelfRef.sphere_gen_top__DOT__pt_pose_in[0U])),4);
    bufp->chgWData(oldp+99,(vlSelfRef.sphere_gen_top__DOT__pt_spheres_in),256);
    bufp->chgCData(oldp+107,(vlSelfRef.sphere_gen_top__DOT__pt_mask_in),4);
    bufp->chgCData(oldp+108,(vlSelfRef.sphere_gen_top__DOT__pt_base_idx_in),6);
    bufp->chgBit(oldp+109,(vlSelfRef.sphere_gen_top__DOT__sram_req_d1));
    bufp->chgSData(oldp+110,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__pose_d1[6U] 
                                          << 8U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__pose_d1[5U] 
                                          >> 0x18U)))),16);
    bufp->chgSData(oldp+111,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__pose_d1[5U] 
                                         >> 8U))),16);
    bufp->chgSData(oldp+112,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__pose_d1[5U] 
                                          << 8U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__pose_d1[4U] 
                                          >> 0x18U)))),16);
    bufp->chgSData(oldp+113,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__pose_d1[4U] 
                                         >> 8U))),16);
    bufp->chgSData(oldp+114,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__pose_d1[4U] 
                                          << 8U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__pose_d1[3U] 
                                          >> 0x18U)))),16);
    bufp->chgSData(oldp+115,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__pose_d1[3U] 
                                         >> 8U))),16);
    bufp->chgSData(oldp+116,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__pose_d1[3U] 
                                          << 8U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__pose_d1[2U] 
                                          >> 0x18U)))),16);
    bufp->chgSData(oldp+117,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__pose_d1[2U] 
                                         >> 8U))),16);
    bufp->chgSData(oldp+118,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__pose_d1[2U] 
                                          << 8U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__pose_d1[1U] 
                                          >> 0x18U)))),16);
    bufp->chgSData(oldp+119,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__pose_d1[1U] 
                                         >> 8U))),16);
    bufp->chgSData(oldp+120,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__pose_d1[1U] 
                                          << 8U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__pose_d1[0U] 
                                          >> 0x18U)))),16);
    bufp->chgSData(oldp+121,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__pose_d1[0U] 
                                         >> 8U))),16);
    bufp->chgCData(oldp+122,((0xfU & (vlSelfRef.sphere_gen_top__DOT__pose_d1[0U] 
                                      >> 4U))),4);
    bufp->chgCData(oldp+123,((0xfU & vlSelfRef.sphere_gen_top__DOT__pose_d1[0U])),4);
    bufp->chgCData(oldp+124,(vlSelfRef.sphere_gen_top__DOT__mask_d1),4);
    bufp->chgCData(oldp+125,(vlSelfRef.sphere_gen_top__DOT__base_idx_d1),6);
    bufp->chgCData(oldp+126,(vlSelfRef.sphere_gen_top__DOT__remaining_spheres),7);
    bufp->chgCData(oldp+127,(vlSelfRef.sphere_gen_top__DOT__state),2);
    bufp->chgCData(oldp+128,(vlSelfRef.sphere_gen_top__DOT__next_state),2);
    bufp->chgCData(oldp+129,(vlSelfRef.sphere_gen_top__DOT__current_row),6);
    bufp->chgCData(oldp+130,(vlSelfRef.sphere_gen_top__DOT__spheres_processed),6);
    bufp->chgCData(oldp+131,(vlSelfRef.sphere_gen_top__DOT__global_sphere_cnt),6);
    bufp->chgBit(oldp+132,(vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__clk));
    bufp->chgBit(oldp+133,(vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__rst_n));
    bufp->chgBit(oldp+134,(vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__valid_i));
    bufp->chgBit(oldp+135,(vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__ready_o));
    bufp->chgSData(oldp+136,((0xffffU & vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__angles_i[0U])),16);
    bufp->chgSData(oldp+137,((vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__angles_i[0U] 
                              >> 0x10U)),16);
    bufp->chgSData(oldp+138,((0xffffU & vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__angles_i[1U])),16);
    bufp->chgSData(oldp+139,((vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__angles_i[1U] 
                              >> 0x10U)),16);
    bufp->chgSData(oldp+140,((0xffffU & vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__angles_i[2U])),16);
    bufp->chgSData(oldp+141,((vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__angles_i[2U] 
                              >> 0x10U)),16);
    bufp->chgSData(oldp+142,((0xffffU & vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__angles_i[3U])),16);
    bufp->chgBit(oldp+143,(vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_valid_o));
    bufp->chgBit(oldp+144,(vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_ready_i));
    bufp->chgSData(oldp+145,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[6U] 
                                          << 8U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[5U] 
                                          >> 0x18U)))),16);
    bufp->chgSData(oldp+146,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[5U] 
                                         >> 8U))),16);
    bufp->chgSData(oldp+147,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[5U] 
                                          << 8U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[4U] 
                                          >> 0x18U)))),16);
    bufp->chgSData(oldp+148,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[4U] 
                                         >> 8U))),16);
    bufp->chgSData(oldp+149,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[4U] 
                                          << 8U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[3U] 
                                          >> 0x18U)))),16);
    bufp->chgSData(oldp+150,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[3U] 
                                         >> 8U))),16);
    bufp->chgSData(oldp+151,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[3U] 
                                          << 8U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[2U] 
                                          >> 0x18U)))),16);
    bufp->chgSData(oldp+152,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[2U] 
                                         >> 8U))),16);
    bufp->chgSData(oldp+153,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[2U] 
                                          << 8U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[1U] 
                                          >> 0x18U)))),16);
    bufp->chgSData(oldp+154,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[1U] 
                                         >> 8U))),16);
    bufp->chgSData(oldp+155,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[1U] 
                                          << 8U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[0U] 
                                          >> 0x18U)))),16);
    bufp->chgSData(oldp+156,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[0U] 
                                         >> 8U))),16);
    bufp->chgCData(oldp+157,((0xfU & (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[0U] 
                                      >> 4U))),4);
    bufp->chgCData(oldp+158,((0xfU & vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[0U])),4);
    bufp->chgCData(oldp+159,(vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__state),2);
    bufp->chgCData(oldp+160,(vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__next_state),2);
    bufp->chgCData(oldp+161,(vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__link_cnt),4);
    bufp->chgSData(oldp+162,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[6U] 
                                          << 8U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[5U] 
                                          >> 0x18U)))),16);
    bufp->chgSData(oldp+163,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[5U] 
                                         >> 8U))),16);
    bufp->chgSData(oldp+164,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[5U] 
                                          << 8U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[4U] 
                                          >> 0x18U)))),16);
    bufp->chgSData(oldp+165,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[4U] 
                                         >> 8U))),16);
    bufp->chgSData(oldp+166,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[4U] 
                                          << 8U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[3U] 
                                          >> 0x18U)))),16);
    bufp->chgSData(oldp+167,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[3U] 
                                         >> 8U))),16);
    bufp->chgSData(oldp+168,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[3U] 
                                          << 8U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[2U] 
                                          >> 0x18U)))),16);
    bufp->chgSData(oldp+169,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[2U] 
                                         >> 8U))),16);
    bufp->chgSData(oldp+170,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[2U] 
                                          << 8U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[1U] 
                                          >> 0x18U)))),16);
    bufp->chgSData(oldp+171,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[1U] 
                                         >> 8U))),16);
    bufp->chgSData(oldp+172,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[1U] 
                                          << 8U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[0U] 
                                          >> 0x18U)))),16);
    bufp->chgSData(oldp+173,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[0U] 
                                         >> 8U))),16);
    bufp->chgCData(oldp+174,((0xfU & (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[0U] 
                                      >> 4U))),4);
    bufp->chgCData(oldp+175,((0xfU & vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[0U])),4);
    bufp->chgBit(oldp+176,(vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_valid));
    bufp->chgBit(oldp+177,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__clk));
    bufp->chgBit(oldp+178,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rst_n));
    bufp->chgBit(oldp+179,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__cfg_we_i));
    bufp->chgSData(oldp+180,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__cfg_addr_i),12);
    bufp->chgIData(oldp+181,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__cfg_wdata_i),32);
    bufp->chgBit(oldp+182,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__read_req_i));
    bufp->chgCData(oldp+183,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__link_id_i),4);
    bufp->chgCData(oldp+184,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__row_idx_i),6);
    bufp->chgWData(oldp+185,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o),256);
    bufp->chgCData(oldp+193,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__count_o),6);
    bufp->chgSData(oldp+194,((0x3ffU & vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[0U])),10);
    bufp->chgSData(oldp+195,((0x3ffU & (vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[0U] 
                                        >> 0xaU))),10);
    bufp->chgSData(oldp+196,((0x3ffU & (vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[0U] 
                                        >> 0x14U))),10);
    bufp->chgSData(oldp+197,((0x3ffU & ((vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[1U] 
                                         << 2U) | (
                                                   vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[0U] 
                                                   >> 0x1eU)))),10);
    bufp->chgSData(oldp+198,((0x3ffU & (vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[1U] 
                                        >> 8U))),10);
    bufp->chgSData(oldp+199,((0x3ffU & (vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[1U] 
                                        >> 0x12U))),10);
    bufp->chgSData(oldp+200,((0x3ffU & ((vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[2U] 
                                         << 4U) | (
                                                   vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[1U] 
                                                   >> 0x1cU)))),10);
    bufp->chgSData(oldp+201,((0x3ffU & (vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[2U] 
                                        >> 6U))),10);
    bufp->chgSData(oldp+202,((0x3ffU & (vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[2U] 
                                        >> 0x10U))),10);
    bufp->chgSData(oldp+203,((0x3ffU & ((vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[3U] 
                                         << 6U) | (
                                                   vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[2U] 
                                                   >> 0x1aU)))),10);
    bufp->chgSData(oldp+204,((0x3ffU & (vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[3U] 
                                        >> 4U))),10);
    bufp->chgSData(oldp+205,((0x3ffU & (vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[3U] 
                                        >> 0xeU))),10);
    bufp->chgSData(oldp+206,((0x3ffU & ((vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[4U] 
                                         << 8U) | (
                                                   vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[3U] 
                                                   >> 0x18U)))),10);
    bufp->chgSData(oldp+207,((0x3ffU & (vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[4U] 
                                        >> 2U))),10);
    bufp->chgSData(oldp+208,((0x3ffU & (vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[4U] 
                                        >> 0xcU))),10);
    bufp->chgSData(oldp+209,((vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[4U] 
                              >> 0x16U)),10);
    bufp->chgWData(oldp+210,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__asm_buf),256);
    bufp->chgCData(oldp+218,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__asm_ptr),3);
    bufp->chgCData(oldp+219,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__sram_wr_addr),4);
    bufp->chgBit(oldp+220,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__sram_we));
    bufp->chgWData(oldp+221,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem[0]),256);
    bufp->chgWData(oldp+229,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem[1]),256);
    bufp->chgWData(oldp+237,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem[2]),256);
    bufp->chgWData(oldp+245,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem[3]),256);
    bufp->chgWData(oldp+253,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem[4]),256);
    bufp->chgWData(oldp+261,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem[5]),256);
    bufp->chgWData(oldp+269,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem[6]),256);
    bufp->chgWData(oldp+277,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem[7]),256);
    bufp->chgWData(oldp+285,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem[8]),256);
    bufp->chgWData(oldp+293,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem[9]),256);
    bufp->chgWData(oldp+301,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem[10]),256);
    bufp->chgWData(oldp+309,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem[11]),256);
    bufp->chgWData(oldp+317,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem[12]),256);
    bufp->chgWData(oldp+325,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem[13]),256);
    bufp->chgWData(oldp+333,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem[14]),256);
    bufp->chgWData(oldp+341,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem[15]),256);
    bufp->chgCData(oldp+349,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__abs_row_addr),4);
    bufp->chgCData(oldp+350,((0xfU & ((IData)(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__current_entry) 
                                      >> 6U))),4);
    bufp->chgCData(oldp+351,((0x3fU & (IData)(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__current_entry))),6);
    bufp->chgIData(oldp+352,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__unnamedblk1__DOT__i),32);
    bufp->chgBit(oldp+353,(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__clk));
    bufp->chgBit(oldp+354,(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__rst_n));
    bufp->chgBit(oldp+355,(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__valid_i));
    bufp->chgSData(oldp+356,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[6U] 
                                          << 8U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[5U] 
                                          >> 0x18U)))),16);
    bufp->chgSData(oldp+357,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[5U] 
                                         >> 8U))),16);
    bufp->chgSData(oldp+358,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[5U] 
                                          << 8U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[4U] 
                                          >> 0x18U)))),16);
    bufp->chgSData(oldp+359,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[4U] 
                                         >> 8U))),16);
    bufp->chgSData(oldp+360,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[4U] 
                                          << 8U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[3U] 
                                          >> 0x18U)))),16);
    bufp->chgSData(oldp+361,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[3U] 
                                         >> 8U))),16);
    bufp->chgSData(oldp+362,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[3U] 
                                          << 8U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[2U] 
                                          >> 0x18U)))),16);
    bufp->chgSData(oldp+363,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[2U] 
                                         >> 8U))),16);
    bufp->chgSData(oldp+364,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[2U] 
                                          << 8U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[1U] 
                                          >> 0x18U)))),16);
    bufp->chgSData(oldp+365,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[1U] 
                                         >> 8U))),16);
    bufp->chgSData(oldp+366,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[1U] 
                                          << 8U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[0U] 
                                          >> 0x18U)))),16);
    bufp->chgSData(oldp+367,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[0U] 
                                         >> 8U))),16);
    bufp->chgCData(oldp+368,((0xfU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[0U] 
                                      >> 4U))),4);
    bufp->chgCData(oldp+369,((0xfU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[0U])),4);
    bufp->chgWData(oldp+370,(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres_i),256);
    bufp->chgCData(oldp+378,(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__valid_mask_i),4);
    bufp->chgCData(oldp+379,(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__base_sphere_idx_i),6);
    bufp->chgBit(oldp+380,(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__valid_o));
    __Vtemp_27[0U] = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[0U];
    __Vtemp_27[1U] = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[1U];
    __Vtemp_27[2U] = (0x7ffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[2U]);
    bufp->chgWData(oldp+381,(__Vtemp_27),75);
    __Vtemp_30[0U] = ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[3U] 
                       << 0x15U) | (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[2U] 
                                    >> 0xbU));
    __Vtemp_30[1U] = ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[4U] 
                       << 0x15U) | (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[3U] 
                                    >> 0xbU));
    __Vtemp_30[2U] = (0x7ffU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[4U] 
                                >> 0xbU));
    bufp->chgWData(oldp+384,(__Vtemp_30),75);
    __Vtemp_33[0U] = ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[5U] 
                       << 0xaU) | (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[4U] 
                                   >> 0x16U));
    __Vtemp_33[1U] = ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[6U] 
                       << 0xaU) | (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[5U] 
                                   >> 0x16U));
    __Vtemp_33[2U] = (0x7ffU & ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[7U] 
                                 << 0xaU) | (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[6U] 
                                             >> 0x16U)));
    bufp->chgWData(oldp+387,(__Vtemp_33),75);
    __Vtemp_36[0U] = ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[8U] 
                       << 0x1fU) | (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[7U] 
                                    >> 1U));
    __Vtemp_36[1U] = ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[9U] 
                       << 0x1fU) | (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[8U] 
                                    >> 1U));
    __Vtemp_36[2U] = (0x7ffU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[9U] 
                                >> 1U));
    bufp->chgWData(oldp+390,(__Vtemp_36),75);
    bufp->chgSData(oldp+393,((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[1U] 
                              >> 0x10U)),16);
    bufp->chgSData(oldp+394,((0xffffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[1U])),16);
    bufp->chgSData(oldp+395,((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[0U] 
                              >> 0x10U)),16);
    bufp->chgSData(oldp+396,((0xffffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[0U])),16);
    bufp->chgSData(oldp+397,((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[3U] 
                              >> 0x10U)),16);
    bufp->chgSData(oldp+398,((0xffffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[3U])),16);
    bufp->chgSData(oldp+399,((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[2U] 
                              >> 0x10U)),16);
    bufp->chgSData(oldp+400,((0xffffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[2U])),16);
    bufp->chgSData(oldp+401,((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[5U] 
                              >> 0x10U)),16);
    bufp->chgSData(oldp+402,((0xffffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[5U])),16);
    bufp->chgSData(oldp+403,((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[4U] 
                              >> 0x10U)),16);
    bufp->chgSData(oldp+404,((0xffffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[4U])),16);
    bufp->chgSData(oldp+405,((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[7U] 
                              >> 0x10U)),16);
    bufp->chgSData(oldp+406,((0xffffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[7U])),16);
    bufp->chgSData(oldp+407,((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[6U] 
                              >> 0x10U)),16);
    bufp->chgSData(oldp+408,((0xffffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[6U])),16);
    bufp->chgSData(oldp+409,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[2U] 
                                          << 5U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[1U] 
                                          >> 0x1bU)))),16);
    bufp->chgSData(oldp+410,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[1U] 
                                         >> 0xbU))),16);
    bufp->chgSData(oldp+411,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[1U] 
                                          << 5U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[0U] 
                                          >> 0x1bU)))),16);
    bufp->chgSData(oldp+412,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[0U] 
                                         >> 0xbU))),16);
    bufp->chgCData(oldp+413,((0x3fU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[0U] 
                                       >> 5U))),6);
    bufp->chgCData(oldp+414,((0xfU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[0U] 
                                      >> 1U))),4);
    bufp->chgBit(oldp+415,((1U & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[0U])));
    bufp->chgSData(oldp+416,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[4U] 
                                         >> 6U))),16);
    bufp->chgSData(oldp+417,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[4U] 
                                          << 0xaU) 
                                         | (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[3U] 
                                            >> 0x16U)))),16);
    bufp->chgSData(oldp+418,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[3U] 
                                         >> 6U))),16);
    bufp->chgSData(oldp+419,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[3U] 
                                          << 0xaU) 
                                         | (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[2U] 
                                            >> 0x16U)))),16);
    bufp->chgCData(oldp+420,((0x3fU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[2U] 
                                       >> 0x10U))),6);
    bufp->chgCData(oldp+421,((0xfU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[2U] 
                                      >> 0xcU))),4);
    bufp->chgBit(oldp+422,((1U & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[2U] 
                                  >> 0xbU))));
    bufp->chgSData(oldp+423,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[7U] 
                                          << 0xfU) 
                                         | (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[6U] 
                                            >> 0x11U)))),16);
    bufp->chgSData(oldp+424,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[6U] 
                                         >> 1U))),16);
    bufp->chgSData(oldp+425,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[6U] 
                                          << 0xfU) 
                                         | (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[5U] 
                                            >> 0x11U)))),16);
    bufp->chgSData(oldp+426,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[5U] 
                                         >> 1U))),16);
    bufp->chgCData(oldp+427,((0x3fU & ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[5U] 
                                        << 5U) | (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[4U] 
                                                  >> 0x1bU)))),6);
    bufp->chgCData(oldp+428,((0xfU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[4U] 
                                      >> 0x17U))),4);
    bufp->chgBit(oldp+429,((1U & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[4U] 
                                  >> 0x16U))));
    bufp->chgSData(oldp+430,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[9U] 
                                          << 4U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[8U] 
                                          >> 0x1cU)))),16);
    bufp->chgSData(oldp+431,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[8U] 
                                         >> 0xcU))),16);
    bufp->chgSData(oldp+432,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[8U] 
                                          << 4U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[7U] 
                                          >> 0x1cU)))),16);
    bufp->chgSData(oldp+433,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[7U] 
                                         >> 0xcU))),16);
    bufp->chgCData(oldp+434,((0x3fU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[7U] 
                                       >> 6U))),6);
    bufp->chgCData(oldp+435,((0xfU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[7U] 
                                      >> 2U))),4);
    bufp->chgBit(oldp+436,((1U & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[7U] 
                                  >> 1U))));
    bufp->chgIData(oldp+437,(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__unnamedblk1__DOT__i),32);
    bufp->chgIData(oldp+438,(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__unnamedblk2__DOT__i),32);
}

void Vtop___024root__trace_cleanup(void* voidSelf, VerilatedVcd* /*unused*/) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtop___024root__trace_cleanup\n"); );
    // Init
    Vtop___024root* const __restrict vlSelf VL_ATTR_UNUSED = static_cast<Vtop___024root*>(voidSelf);
    Vtop__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    VlUnpacked<CData/*0:0*/, 1> __Vm_traceActivity;
    for (int __Vi0 = 0; __Vi0 < 1; ++__Vi0) {
        __Vm_traceActivity[__Vi0] = 0;
    }
    // Body
    vlSymsp->__Vm_activity = false;
    __Vm_traceActivity[0U] = 0U;
}
