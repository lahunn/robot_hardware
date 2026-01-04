// Verilated -*- C++ -*-
// DESCRIPTION: Verilator output: Tracing implementation internals
#include "verilated_vcd_c.h"
#include "Vtop__Syms.h"


VL_ATTR_COLD void Vtop___024root__trace_init_sub__TOP__scopu_pkg__0(Vtop___024root* vlSelf, VerilatedVcd* tracep);

VL_ATTR_COLD void Vtop___024root__trace_init_sub__TOP__0(Vtop___024root* vlSelf, VerilatedVcd* tracep) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtop___024root__trace_init_sub__TOP__0\n"); );
    Vtop__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Init
    const int c = vlSymsp->__Vm_baseCode;
    // Body
    tracep->pushPrefix("$rootio", VerilatedTracePrefixType::SCOPE_MODULE);
    tracep->declBit(c+1,0,"clk",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1);
    tracep->declBit(c+2,0,"rst_n",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1);
    tracep->declBit(c+3,0,"cfg_we_i",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1);
    tracep->declBus(c+4,0,"cfg_addr_i",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 11,0);
    tracep->declBus(c+5,0,"cfg_wdata_i",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 31,0);
    tracep->declBit(c+6,0,"angles_valid_i",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1);
    tracep->declBit(c+7,0,"angles_ready_o",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1);
    tracep->pushPrefix("angles_data_i", VerilatedTracePrefixType::STRUCT_PACKED);
    tracep->pushPrefix("angles", VerilatedTracePrefixType::ARRAY_PACKED);
    tracep->declBus(c+8,0,"[0]",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+9,0,"[1]",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+10,0,"[2]",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+11,0,"[3]",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+12,0,"[4]",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+13,0,"[5]",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+14,0,"[6]",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->popPrefix();
    tracep->popPrefix();
    tracep->declBit(c+15,0,"sphere_valid_o",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1);
    tracep->declBit(c+16,0,"ready_i",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1);
    tracep->pushPrefix("sphere_data_o", VerilatedTracePrefixType::ARRAY_PACKED);
    tracep->declArray(c+17,0,"[0]",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 74,0);
    tracep->declArray(c+20,0,"[1]",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 74,0);
    tracep->declArray(c+23,0,"[2]",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 74,0);
    tracep->declArray(c+26,0,"[3]",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 74,0);
    tracep->popPrefix();
    tracep->popPrefix();
    tracep->pushPrefix("scopu_pkg", VerilatedTracePrefixType::SCOPE_MODULE);
    Vtop___024root__trace_init_sub__TOP__scopu_pkg__0(vlSelf, tracep);
    tracep->popPrefix();
    tracep->pushPrefix("sphere_gen_top", VerilatedTracePrefixType::SCOPE_MODULE);
    tracep->declBit(c+29,0,"clk",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1);
    tracep->declBit(c+30,0,"rst_n",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1);
    tracep->declBit(c+31,0,"cfg_we_i",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1);
    tracep->declBus(c+32,0,"cfg_addr_i",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 11,0);
    tracep->declBus(c+33,0,"cfg_wdata_i",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 31,0);
    tracep->declBit(c+34,0,"angles_valid_i",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1);
    tracep->declBit(c+35,0,"angles_ready_o",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1);
    tracep->pushPrefix("angles_data_i", VerilatedTracePrefixType::STRUCT_PACKED);
    tracep->pushPrefix("angles", VerilatedTracePrefixType::ARRAY_PACKED);
    tracep->declBus(c+36,0,"[0]",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+37,0,"[1]",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+38,0,"[2]",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+39,0,"[3]",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+40,0,"[4]",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+41,0,"[5]",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+42,0,"[6]",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->popPrefix();
    tracep->popPrefix();
    tracep->declBit(c+43,0,"sphere_valid_o",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1);
    tracep->declBit(c+44,0,"ready_i",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1);
    tracep->pushPrefix("sphere_data_o", VerilatedTracePrefixType::ARRAY_PACKED);
    tracep->declArray(c+45,0,"[0]",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 74,0);
    tracep->declArray(c+48,0,"[1]",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 74,0);
    tracep->declArray(c+51,0,"[2]",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 74,0);
    tracep->declArray(c+54,0,"[3]",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 74,0);
    tracep->popPrefix();
    tracep->declBit(c+57,0,"fk_pose_valid",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1);
    tracep->declBit(c+58,0,"fk_pose_ready",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1);
    tracep->pushPrefix("fk_pose_data", VerilatedTracePrefixType::STRUCT_PACKED);
    tracep->declBus(c+59,0,"r00",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+60,0,"r01",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+61,0,"r02",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+62,0,"r10",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+63,0,"r11",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+64,0,"r12",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+65,0,"r20",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+66,0,"r21",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+67,0,"r22",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+68,0,"tx",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+69,0,"ty",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+70,0,"tz",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+71,0,"link_id",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 3,0);
    tracep->declBus(c+72,0,"_padding",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 3,0);
    tracep->popPrefix();
    tracep->declBit(c+73,0,"sram_read_req",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1);
    tracep->declBus(c+74,0,"sram_link_id",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 3,0);
    tracep->declBus(c+75,0,"sram_row_idx",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 5,0);
    tracep->declArray(c+76,0,"sram_rdata",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 255,0);
    tracep->declBus(c+84,0,"sram_count",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 5,0);
    tracep->declBit(c+85,0,"pt_valid_in",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1);
    tracep->pushPrefix("pt_pose_in", VerilatedTracePrefixType::STRUCT_PACKED);
    tracep->declBus(c+86,0,"r00",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+87,0,"r01",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+88,0,"r02",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+89,0,"r10",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+90,0,"r11",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+91,0,"r12",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+92,0,"r20",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+93,0,"r21",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+94,0,"r22",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+95,0,"tx",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+96,0,"ty",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+97,0,"tz",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+98,0,"link_id",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 3,0);
    tracep->declBus(c+99,0,"_padding",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 3,0);
    tracep->popPrefix();
    tracep->declArray(c+100,0,"pt_spheres_in",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 255,0);
    tracep->declBus(c+108,0,"pt_mask_in",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 3,0);
    tracep->declBus(c+109,0,"pt_base_idx_in",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 5,0);
    tracep->declBit(c+110,0,"sram_req_d1",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1);
    tracep->pushPrefix("pose_d1", VerilatedTracePrefixType::STRUCT_PACKED);
    tracep->declBus(c+111,0,"r00",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+112,0,"r01",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+113,0,"r02",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+114,0,"r10",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+115,0,"r11",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+116,0,"r12",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+117,0,"r20",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+118,0,"r21",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+119,0,"r22",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+120,0,"tx",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+121,0,"ty",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+122,0,"tz",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+123,0,"link_id",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 3,0);
    tracep->declBus(c+124,0,"_padding",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 3,0);
    tracep->popPrefix();
    tracep->declBus(c+125,0,"mask_d1",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 3,0);
    tracep->declBus(c+126,0,"base_idx_d1",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 5,0);
    tracep->declBus(c+127,0,"remaining_spheres",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 6,0);
    tracep->declBus(c+128,0,"state",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 1,0);
    tracep->declBus(c+129,0,"next_state",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 1,0);
    tracep->declBus(c+130,0,"current_row",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 5,0);
    tracep->declBus(c+131,0,"spheres_processed",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 5,0);
    tracep->declBus(c+132,0,"global_sphere_cnt",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 5,0);
    tracep->pushPrefix("u_fk_engine", VerilatedTracePrefixType::SCOPE_MODULE);
    tracep->declBit(c+133,0,"clk",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1);
    tracep->declBit(c+134,0,"rst_n",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1);
    tracep->declBit(c+135,0,"valid_i",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1);
    tracep->declBit(c+136,0,"ready_o",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1);
    tracep->pushPrefix("angles_i", VerilatedTracePrefixType::STRUCT_PACKED);
    tracep->pushPrefix("angles", VerilatedTracePrefixType::ARRAY_PACKED);
    tracep->declBus(c+137,0,"[0]",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+138,0,"[1]",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+139,0,"[2]",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+140,0,"[3]",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+141,0,"[4]",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+142,0,"[5]",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+143,0,"[6]",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->popPrefix();
    tracep->popPrefix();
    tracep->declBit(c+144,0,"pose_valid_o",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1);
    tracep->declBit(c+145,0,"pose_ready_i",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1);
    tracep->pushPrefix("pose_data_o", VerilatedTracePrefixType::STRUCT_PACKED);
    tracep->declBus(c+146,0,"r00",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+147,0,"r01",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+148,0,"r02",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+149,0,"r10",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+150,0,"r11",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+151,0,"r12",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+152,0,"r20",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+153,0,"r21",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+154,0,"r22",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+155,0,"tx",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+156,0,"ty",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+157,0,"tz",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+158,0,"link_id",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 3,0);
    tracep->declBus(c+159,0,"_padding",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 3,0);
    tracep->popPrefix();
    tracep->declBus(c+160,0,"state",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 1,0);
    tracep->declBus(c+161,0,"next_state",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 1,0);
    tracep->declBus(c+162,0,"link_cnt",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 3,0);
    tracep->pushPrefix("pose_out", VerilatedTracePrefixType::STRUCT_PACKED);
    tracep->declBus(c+163,0,"r00",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+164,0,"r01",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+165,0,"r02",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+166,0,"r10",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+167,0,"r11",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+168,0,"r12",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+169,0,"r20",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+170,0,"r21",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+171,0,"r22",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+172,0,"tx",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+173,0,"ty",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+174,0,"tz",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+175,0,"link_id",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 3,0);
    tracep->declBus(c+176,0,"_padding",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 3,0);
    tracep->popPrefix();
    tracep->declBit(c+177,0,"pose_valid",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1);
    tracep->popPrefix();
    tracep->pushPrefix("u_local_geom_sram", VerilatedTracePrefixType::SCOPE_MODULE);
    tracep->declBit(c+178,0,"clk",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1);
    tracep->declBit(c+179,0,"rst_n",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1);
    tracep->declBit(c+180,0,"cfg_we_i",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1);
    tracep->declBus(c+181,0,"cfg_addr_i",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 11,0);
    tracep->declBus(c+182,0,"cfg_wdata_i",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 31,0);
    tracep->declBit(c+183,0,"read_req_i",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1);
    tracep->declBus(c+184,0,"link_id_i",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 3,0);
    tracep->declBus(c+185,0,"row_idx_i",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 5,0);
    tracep->declArray(c+186,0,"rdata_o",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 255,0);
    tracep->declBus(c+194,0,"count_o",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 5,0);
    tracep->pushPrefix("llut", VerilatedTracePrefixType::ARRAY_PACKED);
    tracep->declBus(c+195,0,"[0]",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 9,0);
    tracep->declBus(c+196,0,"[1]",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 9,0);
    tracep->declBus(c+197,0,"[2]",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 9,0);
    tracep->declBus(c+198,0,"[3]",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 9,0);
    tracep->declBus(c+199,0,"[4]",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 9,0);
    tracep->declBus(c+200,0,"[5]",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 9,0);
    tracep->declBus(c+201,0,"[6]",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 9,0);
    tracep->declBus(c+202,0,"[7]",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 9,0);
    tracep->declBus(c+203,0,"[8]",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 9,0);
    tracep->declBus(c+204,0,"[9]",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 9,0);
    tracep->declBus(c+205,0,"[10]",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 9,0);
    tracep->declBus(c+206,0,"[11]",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 9,0);
    tracep->declBus(c+207,0,"[12]",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 9,0);
    tracep->declBus(c+208,0,"[13]",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 9,0);
    tracep->declBus(c+209,0,"[14]",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 9,0);
    tracep->declBus(c+210,0,"[15]",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 9,0);
    tracep->popPrefix();
    tracep->declArray(c+211,0,"asm_buf",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 255,0);
    tracep->declBus(c+219,0,"asm_ptr",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 2,0);
    tracep->declBus(c+220,0,"sram_wr_addr",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 3,0);
    tracep->declBit(c+221,0,"sram_we",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1);
    tracep->pushPrefix("mem", VerilatedTracePrefixType::ARRAY_UNPACKED);
    for (int i = 0; i < 16; ++i) {
        tracep->declArray(c+222+i*8,0,"",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, true,(i+0), 255,0);
    }
    tracep->popPrefix();
    tracep->declBus(c+350,0,"abs_row_addr",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 3,0);
    tracep->pushPrefix("current_entry", VerilatedTracePrefixType::STRUCT_PACKED);
    tracep->declBus(c+351,0,"start_row",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 3,0);
    tracep->declBus(c+352,0,"count",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 5,0);
    tracep->popPrefix();
    tracep->pushPrefix("unnamedblk1", VerilatedTracePrefixType::SCOPE_MODULE);
    tracep->declBus(c+353,0,"i",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::INT, false,-1, 31,0);
    tracep->popPrefix();
    tracep->popPrefix();
    tracep->pushPrefix("u_parallel_transform_engine", VerilatedTracePrefixType::SCOPE_MODULE);
    tracep->declBit(c+354,0,"clk",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1);
    tracep->declBit(c+355,0,"rst_n",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1);
    tracep->declBit(c+356,0,"valid_i",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1);
    tracep->pushPrefix("pose_i", VerilatedTracePrefixType::STRUCT_PACKED);
    tracep->declBus(c+357,0,"r00",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+358,0,"r01",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+359,0,"r02",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+360,0,"r10",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+361,0,"r11",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+362,0,"r12",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+363,0,"r20",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+364,0,"r21",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+365,0,"r22",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+366,0,"tx",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+367,0,"ty",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+368,0,"tz",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+369,0,"link_id",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 3,0);
    tracep->declBus(c+370,0,"_padding",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 3,0);
    tracep->popPrefix();
    tracep->declArray(c+371,0,"local_spheres_i",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 255,0);
    tracep->declBus(c+379,0,"valid_mask_i",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 3,0);
    tracep->declBus(c+380,0,"base_sphere_idx_i",-1, VerilatedTraceSigDirection::INPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 5,0);
    tracep->declBit(c+381,0,"valid_o",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1);
    tracep->pushPrefix("spheres_o", VerilatedTracePrefixType::ARRAY_PACKED);
    tracep->declArray(c+382,0,"[0]",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 74,0);
    tracep->declArray(c+385,0,"[1]",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 74,0);
    tracep->declArray(c+388,0,"[2]",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 74,0);
    tracep->declArray(c+391,0,"[3]",-1, VerilatedTraceSigDirection::OUTPUT, VerilatedTraceSigKind::WIRE, VerilatedTraceSigType::LOGIC, false,-1, 74,0);
    tracep->popPrefix();
    tracep->pushPrefix("local_spheres", VerilatedTracePrefixType::ARRAY_PACKED);
    tracep->pushPrefix("[0]", VerilatedTracePrefixType::STRUCT_PACKED);
    tracep->declBus(c+394,0,"cx",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+395,0,"cy",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+396,0,"cz",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+397,0,"radius_sq",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->popPrefix();
    tracep->pushPrefix("[1]", VerilatedTracePrefixType::STRUCT_PACKED);
    tracep->declBus(c+398,0,"cx",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+399,0,"cy",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+400,0,"cz",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+401,0,"radius_sq",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->popPrefix();
    tracep->pushPrefix("[2]", VerilatedTracePrefixType::STRUCT_PACKED);
    tracep->declBus(c+402,0,"cx",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+403,0,"cy",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+404,0,"cz",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+405,0,"radius_sq",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->popPrefix();
    tracep->pushPrefix("[3]", VerilatedTracePrefixType::STRUCT_PACKED);
    tracep->declBus(c+406,0,"cx",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+407,0,"cy",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+408,0,"cz",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+409,0,"radius_sq",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->popPrefix();
    tracep->popPrefix();
    tracep->pushPrefix("spheres_internal", VerilatedTracePrefixType::ARRAY_PACKED);
    tracep->pushPrefix("[0]", VerilatedTracePrefixType::STRUCT_PACKED);
    tracep->declBus(c+410,0,"cx",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+411,0,"cy",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+412,0,"cz",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+413,0,"radius_sq",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+414,0,"sphere_idx",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 5,0);
    tracep->declBus(c+415,0,"link_id",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 3,0);
    tracep->declBit(c+416,0,"valid",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1);
    tracep->popPrefix();
    tracep->pushPrefix("[1]", VerilatedTracePrefixType::STRUCT_PACKED);
    tracep->declBus(c+417,0,"cx",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+418,0,"cy",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+419,0,"cz",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+420,0,"radius_sq",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+421,0,"sphere_idx",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 5,0);
    tracep->declBus(c+422,0,"link_id",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 3,0);
    tracep->declBit(c+423,0,"valid",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1);
    tracep->popPrefix();
    tracep->pushPrefix("[2]", VerilatedTracePrefixType::STRUCT_PACKED);
    tracep->declBus(c+424,0,"cx",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+425,0,"cy",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+426,0,"cz",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+427,0,"radius_sq",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+428,0,"sphere_idx",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 5,0);
    tracep->declBus(c+429,0,"link_id",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 3,0);
    tracep->declBit(c+430,0,"valid",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1);
    tracep->popPrefix();
    tracep->pushPrefix("[3]", VerilatedTracePrefixType::STRUCT_PACKED);
    tracep->declBus(c+431,0,"cx",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+432,0,"cy",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+433,0,"cz",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+434,0,"radius_sq",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 15,0);
    tracep->declBus(c+435,0,"sphere_idx",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 5,0);
    tracep->declBus(c+436,0,"link_id",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1, 3,0);
    tracep->declBit(c+437,0,"valid",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::LOGIC, false,-1);
    tracep->popPrefix();
    tracep->popPrefix();
    tracep->pushPrefix("unnamedblk1", VerilatedTracePrefixType::SCOPE_MODULE);
    tracep->declBus(c+438,0,"i",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::INT, false,-1, 31,0);
    tracep->popPrefix();
    tracep->pushPrefix("unnamedblk2", VerilatedTracePrefixType::SCOPE_MODULE);
    tracep->declBus(c+439,0,"i",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::VAR, VerilatedTraceSigType::INT, false,-1, 31,0);
    tracep->popPrefix();
    tracep->popPrefix();
    tracep->popPrefix();
}

VL_ATTR_COLD void Vtop___024root__trace_init_sub__TOP__scopu_pkg__0(Vtop___024root* vlSelf, VerilatedVcd* tracep) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtop___024root__trace_init_sub__TOP__scopu_pkg__0\n"); );
    Vtop__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Init
    const int c = vlSymsp->__Vm_baseCode;
    // Body
    tracep->declBus(c+440,0,"PARALLELISM",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::PARAMETER, VerilatedTraceSigType::INT, false,-1, 31,0);
    tracep->declBus(c+440,0,"NUM_CDUS",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::PARAMETER, VerilatedTraceSigType::INT, false,-1, 31,0);
    tracep->declBus(c+441,0,"MAX_SPHERES",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::PARAMETER, VerilatedTraceSigType::INT, false,-1, 31,0);
    tracep->declBus(c+442,0,"MAX_LINKS",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::PARAMETER, VerilatedTraceSigType::INT, false,-1, 31,0);
    tracep->declBus(c+443,0,"JOINT_DOF",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::PARAMETER, VerilatedTraceSigType::INT, false,-1, 31,0);
    tracep->declBus(c+444,0,"SPHERE_IDX_W",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::PARAMETER, VerilatedTraceSigType::INT, false,-1, 31,0);
    tracep->declBus(c+440,0,"LINK_IDX_W",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::PARAMETER, VerilatedTraceSigType::INT, false,-1, 31,0);
    tracep->declBus(c+445,0,"CHT_DEPTH",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::PARAMETER, VerilatedTraceSigType::INT, false,-1, 31,0);
    tracep->declBus(c+446,0,"CHT_ADDR_W",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::PARAMETER, VerilatedTraceSigType::INT, false,-1, 31,0);
    tracep->declBus(c+447,0,"SRAM_WIDTH",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::PARAMETER, VerilatedTraceSigType::INT, false,-1, 31,0);
    tracep->declBus(c+448,0,"OCTREE_ADDR_WIDTH",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::PARAMETER, VerilatedTraceSigType::INT, false,-1, 31,0);
    tracep->declBus(c+449,0,"VERSION_ID",-1, VerilatedTraceSigDirection::NONE, VerilatedTraceSigKind::PARAMETER, VerilatedTraceSigType::INT, false,-1, 31,0);
}

VL_ATTR_COLD void Vtop___024root__trace_init_top(Vtop___024root* vlSelf, VerilatedVcd* tracep) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtop___024root__trace_init_top\n"); );
    Vtop__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Body
    Vtop___024root__trace_init_sub__TOP__0(vlSelf, tracep);
}

VL_ATTR_COLD void Vtop___024root__trace_const_0(void* voidSelf, VerilatedVcd::Buffer* bufp);
VL_ATTR_COLD void Vtop___024root__trace_full_0(void* voidSelf, VerilatedVcd::Buffer* bufp);
void Vtop___024root__trace_chg_0(void* voidSelf, VerilatedVcd::Buffer* bufp);
void Vtop___024root__trace_cleanup(void* voidSelf, VerilatedVcd* /*unused*/);

VL_ATTR_COLD void Vtop___024root__trace_register(Vtop___024root* vlSelf, VerilatedVcd* tracep) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtop___024root__trace_register\n"); );
    Vtop__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Body
    tracep->addConstCb(&Vtop___024root__trace_const_0, 0U, vlSelf);
    tracep->addFullCb(&Vtop___024root__trace_full_0, 0U, vlSelf);
    tracep->addChgCb(&Vtop___024root__trace_chg_0, 0U, vlSelf);
    tracep->addCleanupCb(&Vtop___024root__trace_cleanup, vlSelf);
}

VL_ATTR_COLD void Vtop___024root__trace_const_0_sub_0(Vtop___024root* vlSelf, VerilatedVcd::Buffer* bufp);

VL_ATTR_COLD void Vtop___024root__trace_const_0(void* voidSelf, VerilatedVcd::Buffer* bufp) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtop___024root__trace_const_0\n"); );
    // Init
    Vtop___024root* const __restrict vlSelf VL_ATTR_UNUSED = static_cast<Vtop___024root*>(voidSelf);
    Vtop__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    // Body
    Vtop___024root__trace_const_0_sub_0((&vlSymsp->TOP), bufp);
}

VL_ATTR_COLD void Vtop___024root__trace_const_0_sub_0(Vtop___024root* vlSelf, VerilatedVcd::Buffer* bufp) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtop___024root__trace_const_0_sub_0\n"); );
    Vtop__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Init
    uint32_t* const oldp VL_ATTR_UNUSED = bufp->oldp(vlSymsp->__Vm_baseCode);
    // Body
    bufp->fullIData(oldp+440,(4U),32);
    bufp->fullIData(oldp+441,(0x40U),32);
    bufp->fullIData(oldp+442,(0x10U),32);
    bufp->fullIData(oldp+443,(7U),32);
    bufp->fullIData(oldp+444,(6U),32);
    bufp->fullIData(oldp+445,(0x1000U),32);
    bufp->fullIData(oldp+446,(0xcU),32);
    bufp->fullIData(oldp+447,(0x100U),32);
    bufp->fullIData(oldp+448,(0xaU),32);
    bufp->fullIData(oldp+449,(0x1000000U),32);
}

VL_ATTR_COLD void Vtop___024root__trace_full_0_sub_0(Vtop___024root* vlSelf, VerilatedVcd::Buffer* bufp);

VL_ATTR_COLD void Vtop___024root__trace_full_0(void* voidSelf, VerilatedVcd::Buffer* bufp) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtop___024root__trace_full_0\n"); );
    // Init
    Vtop___024root* const __restrict vlSelf VL_ATTR_UNUSED = static_cast<Vtop___024root*>(voidSelf);
    Vtop__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    // Body
    Vtop___024root__trace_full_0_sub_0((&vlSymsp->TOP), bufp);
}

VL_ATTR_COLD void Vtop___024root__trace_full_0_sub_0(Vtop___024root* vlSelf, VerilatedVcd::Buffer* bufp) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtop___024root__trace_full_0_sub_0\n"); );
    Vtop__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Init
    uint32_t* const oldp VL_ATTR_UNUSED = bufp->oldp(vlSymsp->__Vm_baseCode);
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
    bufp->fullBit(oldp+1,(vlSelfRef.clk));
    bufp->fullBit(oldp+2,(vlSelfRef.rst_n));
    bufp->fullBit(oldp+3,(vlSelfRef.cfg_we_i));
    bufp->fullSData(oldp+4,(vlSelfRef.cfg_addr_i),12);
    bufp->fullIData(oldp+5,(vlSelfRef.cfg_wdata_i),32);
    bufp->fullBit(oldp+6,(vlSelfRef.angles_valid_i));
    bufp->fullBit(oldp+7,(vlSelfRef.angles_ready_o));
    bufp->fullSData(oldp+8,((0xffffU & vlSelfRef.angles_data_i[0U])),16);
    bufp->fullSData(oldp+9,((vlSelfRef.angles_data_i[0U] 
                             >> 0x10U)),16);
    bufp->fullSData(oldp+10,((0xffffU & vlSelfRef.angles_data_i[1U])),16);
    bufp->fullSData(oldp+11,((vlSelfRef.angles_data_i[1U] 
                              >> 0x10U)),16);
    bufp->fullSData(oldp+12,((0xffffU & vlSelfRef.angles_data_i[2U])),16);
    bufp->fullSData(oldp+13,((vlSelfRef.angles_data_i[2U] 
                              >> 0x10U)),16);
    bufp->fullSData(oldp+14,((0xffffU & vlSelfRef.angles_data_i[3U])),16);
    bufp->fullBit(oldp+15,(vlSelfRef.sphere_valid_o));
    bufp->fullBit(oldp+16,(vlSelfRef.ready_i));
    __Vtemp_3[0U] = vlSelfRef.sphere_data_o[0U];
    __Vtemp_3[1U] = vlSelfRef.sphere_data_o[1U];
    __Vtemp_3[2U] = (0x7ffU & vlSelfRef.sphere_data_o[2U]);
    bufp->fullWData(oldp+17,(__Vtemp_3),75);
    __Vtemp_6[0U] = ((vlSelfRef.sphere_data_o[3U] << 0x15U) 
                     | (vlSelfRef.sphere_data_o[2U] 
                        >> 0xbU));
    __Vtemp_6[1U] = ((vlSelfRef.sphere_data_o[4U] << 0x15U) 
                     | (vlSelfRef.sphere_data_o[3U] 
                        >> 0xbU));
    __Vtemp_6[2U] = (0x7ffU & (vlSelfRef.sphere_data_o[4U] 
                               >> 0xbU));
    bufp->fullWData(oldp+20,(__Vtemp_6),75);
    __Vtemp_9[0U] = ((vlSelfRef.sphere_data_o[5U] << 0xaU) 
                     | (vlSelfRef.sphere_data_o[4U] 
                        >> 0x16U));
    __Vtemp_9[1U] = ((vlSelfRef.sphere_data_o[6U] << 0xaU) 
                     | (vlSelfRef.sphere_data_o[5U] 
                        >> 0x16U));
    __Vtemp_9[2U] = (0x7ffU & ((vlSelfRef.sphere_data_o[7U] 
                                << 0xaU) | (vlSelfRef.sphere_data_o[6U] 
                                            >> 0x16U)));
    bufp->fullWData(oldp+23,(__Vtemp_9),75);
    __Vtemp_12[0U] = ((vlSelfRef.sphere_data_o[8U] 
                       << 0x1fU) | (vlSelfRef.sphere_data_o[7U] 
                                    >> 1U));
    __Vtemp_12[1U] = ((vlSelfRef.sphere_data_o[9U] 
                       << 0x1fU) | (vlSelfRef.sphere_data_o[8U] 
                                    >> 1U));
    __Vtemp_12[2U] = (0x7ffU & (vlSelfRef.sphere_data_o[9U] 
                                >> 1U));
    bufp->fullWData(oldp+26,(__Vtemp_12),75);
    bufp->fullBit(oldp+29,(vlSelfRef.sphere_gen_top__DOT__clk));
    bufp->fullBit(oldp+30,(vlSelfRef.sphere_gen_top__DOT__rst_n));
    bufp->fullBit(oldp+31,(vlSelfRef.sphere_gen_top__DOT__cfg_we_i));
    bufp->fullSData(oldp+32,(vlSelfRef.sphere_gen_top__DOT__cfg_addr_i),12);
    bufp->fullIData(oldp+33,(vlSelfRef.sphere_gen_top__DOT__cfg_wdata_i),32);
    bufp->fullBit(oldp+34,(vlSelfRef.sphere_gen_top__DOT__angles_valid_i));
    bufp->fullBit(oldp+35,(vlSelfRef.sphere_gen_top__DOT__angles_ready_o));
    bufp->fullSData(oldp+36,((0xffffU & vlSelfRef.sphere_gen_top__DOT__angles_data_i[0U])),16);
    bufp->fullSData(oldp+37,((vlSelfRef.sphere_gen_top__DOT__angles_data_i[0U] 
                              >> 0x10U)),16);
    bufp->fullSData(oldp+38,((0xffffU & vlSelfRef.sphere_gen_top__DOT__angles_data_i[1U])),16);
    bufp->fullSData(oldp+39,((vlSelfRef.sphere_gen_top__DOT__angles_data_i[1U] 
                              >> 0x10U)),16);
    bufp->fullSData(oldp+40,((0xffffU & vlSelfRef.sphere_gen_top__DOT__angles_data_i[2U])),16);
    bufp->fullSData(oldp+41,((vlSelfRef.sphere_gen_top__DOT__angles_data_i[2U] 
                              >> 0x10U)),16);
    bufp->fullSData(oldp+42,((0xffffU & vlSelfRef.sphere_gen_top__DOT__angles_data_i[3U])),16);
    bufp->fullBit(oldp+43,(vlSelfRef.sphere_gen_top__DOT__sphere_valid_o));
    bufp->fullBit(oldp+44,(vlSelfRef.sphere_gen_top__DOT__ready_i));
    __Vtemp_15[0U] = vlSelfRef.sphere_gen_top__DOT__sphere_data_o[0U];
    __Vtemp_15[1U] = vlSelfRef.sphere_gen_top__DOT__sphere_data_o[1U];
    __Vtemp_15[2U] = (0x7ffU & vlSelfRef.sphere_gen_top__DOT__sphere_data_o[2U]);
    bufp->fullWData(oldp+45,(__Vtemp_15),75);
    __Vtemp_18[0U] = ((vlSelfRef.sphere_gen_top__DOT__sphere_data_o[3U] 
                       << 0x15U) | (vlSelfRef.sphere_gen_top__DOT__sphere_data_o[2U] 
                                    >> 0xbU));
    __Vtemp_18[1U] = ((vlSelfRef.sphere_gen_top__DOT__sphere_data_o[4U] 
                       << 0x15U) | (vlSelfRef.sphere_gen_top__DOT__sphere_data_o[3U] 
                                    >> 0xbU));
    __Vtemp_18[2U] = (0x7ffU & (vlSelfRef.sphere_gen_top__DOT__sphere_data_o[4U] 
                                >> 0xbU));
    bufp->fullWData(oldp+48,(__Vtemp_18),75);
    __Vtemp_21[0U] = ((vlSelfRef.sphere_gen_top__DOT__sphere_data_o[5U] 
                       << 0xaU) | (vlSelfRef.sphere_gen_top__DOT__sphere_data_o[4U] 
                                   >> 0x16U));
    __Vtemp_21[1U] = ((vlSelfRef.sphere_gen_top__DOT__sphere_data_o[6U] 
                       << 0xaU) | (vlSelfRef.sphere_gen_top__DOT__sphere_data_o[5U] 
                                   >> 0x16U));
    __Vtemp_21[2U] = (0x7ffU & ((vlSelfRef.sphere_gen_top__DOT__sphere_data_o[7U] 
                                 << 0xaU) | (vlSelfRef.sphere_gen_top__DOT__sphere_data_o[6U] 
                                             >> 0x16U)));
    bufp->fullWData(oldp+51,(__Vtemp_21),75);
    __Vtemp_24[0U] = ((vlSelfRef.sphere_gen_top__DOT__sphere_data_o[8U] 
                       << 0x1fU) | (vlSelfRef.sphere_gen_top__DOT__sphere_data_o[7U] 
                                    >> 1U));
    __Vtemp_24[1U] = ((vlSelfRef.sphere_gen_top__DOT__sphere_data_o[9U] 
                       << 0x1fU) | (vlSelfRef.sphere_gen_top__DOT__sphere_data_o[8U] 
                                    >> 1U));
    __Vtemp_24[2U] = (0x7ffU & (vlSelfRef.sphere_gen_top__DOT__sphere_data_o[9U] 
                                >> 1U));
    bufp->fullWData(oldp+54,(__Vtemp_24),75);
    bufp->fullBit(oldp+57,(vlSelfRef.sphere_gen_top__DOT__fk_pose_valid));
    bufp->fullBit(oldp+58,(vlSelfRef.sphere_gen_top__DOT__fk_pose_ready));
    bufp->fullSData(oldp+59,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__fk_pose_data[6U] 
                                          << 8U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__fk_pose_data[5U] 
                                          >> 0x18U)))),16);
    bufp->fullSData(oldp+60,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__fk_pose_data[5U] 
                                         >> 8U))),16);
    bufp->fullSData(oldp+61,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__fk_pose_data[5U] 
                                          << 8U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__fk_pose_data[4U] 
                                          >> 0x18U)))),16);
    bufp->fullSData(oldp+62,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__fk_pose_data[4U] 
                                         >> 8U))),16);
    bufp->fullSData(oldp+63,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__fk_pose_data[4U] 
                                          << 8U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__fk_pose_data[3U] 
                                          >> 0x18U)))),16);
    bufp->fullSData(oldp+64,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__fk_pose_data[3U] 
                                         >> 8U))),16);
    bufp->fullSData(oldp+65,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__fk_pose_data[3U] 
                                          << 8U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__fk_pose_data[2U] 
                                          >> 0x18U)))),16);
    bufp->fullSData(oldp+66,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__fk_pose_data[2U] 
                                         >> 8U))),16);
    bufp->fullSData(oldp+67,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__fk_pose_data[2U] 
                                          << 8U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__fk_pose_data[1U] 
                                          >> 0x18U)))),16);
    bufp->fullSData(oldp+68,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__fk_pose_data[1U] 
                                         >> 8U))),16);
    bufp->fullSData(oldp+69,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__fk_pose_data[1U] 
                                          << 8U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__fk_pose_data[0U] 
                                          >> 0x18U)))),16);
    bufp->fullSData(oldp+70,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__fk_pose_data[0U] 
                                         >> 8U))),16);
    bufp->fullCData(oldp+71,((0xfU & (vlSelfRef.sphere_gen_top__DOT__fk_pose_data[0U] 
                                      >> 4U))),4);
    bufp->fullCData(oldp+72,((0xfU & vlSelfRef.sphere_gen_top__DOT__fk_pose_data[0U])),4);
    bufp->fullBit(oldp+73,(vlSelfRef.sphere_gen_top__DOT__sram_read_req));
    bufp->fullCData(oldp+74,(vlSelfRef.sphere_gen_top__DOT__sram_link_id),4);
    bufp->fullCData(oldp+75,(vlSelfRef.sphere_gen_top__DOT__sram_row_idx),6);
    bufp->fullWData(oldp+76,(vlSelfRef.sphere_gen_top__DOT__sram_rdata),256);
    bufp->fullCData(oldp+84,(vlSelfRef.sphere_gen_top__DOT__sram_count),6);
    bufp->fullBit(oldp+85,(vlSelfRef.sphere_gen_top__DOT__pt_valid_in));
    bufp->fullSData(oldp+86,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__pt_pose_in[6U] 
                                          << 8U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__pt_pose_in[5U] 
                                          >> 0x18U)))),16);
    bufp->fullSData(oldp+87,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__pt_pose_in[5U] 
                                         >> 8U))),16);
    bufp->fullSData(oldp+88,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__pt_pose_in[5U] 
                                          << 8U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__pt_pose_in[4U] 
                                          >> 0x18U)))),16);
    bufp->fullSData(oldp+89,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__pt_pose_in[4U] 
                                         >> 8U))),16);
    bufp->fullSData(oldp+90,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__pt_pose_in[4U] 
                                          << 8U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__pt_pose_in[3U] 
                                          >> 0x18U)))),16);
    bufp->fullSData(oldp+91,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__pt_pose_in[3U] 
                                         >> 8U))),16);
    bufp->fullSData(oldp+92,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__pt_pose_in[3U] 
                                          << 8U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__pt_pose_in[2U] 
                                          >> 0x18U)))),16);
    bufp->fullSData(oldp+93,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__pt_pose_in[2U] 
                                         >> 8U))),16);
    bufp->fullSData(oldp+94,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__pt_pose_in[2U] 
                                          << 8U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__pt_pose_in[1U] 
                                          >> 0x18U)))),16);
    bufp->fullSData(oldp+95,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__pt_pose_in[1U] 
                                         >> 8U))),16);
    bufp->fullSData(oldp+96,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__pt_pose_in[1U] 
                                          << 8U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__pt_pose_in[0U] 
                                          >> 0x18U)))),16);
    bufp->fullSData(oldp+97,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__pt_pose_in[0U] 
                                         >> 8U))),16);
    bufp->fullCData(oldp+98,((0xfU & (vlSelfRef.sphere_gen_top__DOT__pt_pose_in[0U] 
                                      >> 4U))),4);
    bufp->fullCData(oldp+99,((0xfU & vlSelfRef.sphere_gen_top__DOT__pt_pose_in[0U])),4);
    bufp->fullWData(oldp+100,(vlSelfRef.sphere_gen_top__DOT__pt_spheres_in),256);
    bufp->fullCData(oldp+108,(vlSelfRef.sphere_gen_top__DOT__pt_mask_in),4);
    bufp->fullCData(oldp+109,(vlSelfRef.sphere_gen_top__DOT__pt_base_idx_in),6);
    bufp->fullBit(oldp+110,(vlSelfRef.sphere_gen_top__DOT__sram_req_d1));
    bufp->fullSData(oldp+111,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__pose_d1[6U] 
                                           << 8U) | 
                                          (vlSelfRef.sphere_gen_top__DOT__pose_d1[5U] 
                                           >> 0x18U)))),16);
    bufp->fullSData(oldp+112,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__pose_d1[5U] 
                                          >> 8U))),16);
    bufp->fullSData(oldp+113,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__pose_d1[5U] 
                                           << 8U) | 
                                          (vlSelfRef.sphere_gen_top__DOT__pose_d1[4U] 
                                           >> 0x18U)))),16);
    bufp->fullSData(oldp+114,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__pose_d1[4U] 
                                          >> 8U))),16);
    bufp->fullSData(oldp+115,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__pose_d1[4U] 
                                           << 8U) | 
                                          (vlSelfRef.sphere_gen_top__DOT__pose_d1[3U] 
                                           >> 0x18U)))),16);
    bufp->fullSData(oldp+116,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__pose_d1[3U] 
                                          >> 8U))),16);
    bufp->fullSData(oldp+117,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__pose_d1[3U] 
                                           << 8U) | 
                                          (vlSelfRef.sphere_gen_top__DOT__pose_d1[2U] 
                                           >> 0x18U)))),16);
    bufp->fullSData(oldp+118,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__pose_d1[2U] 
                                          >> 8U))),16);
    bufp->fullSData(oldp+119,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__pose_d1[2U] 
                                           << 8U) | 
                                          (vlSelfRef.sphere_gen_top__DOT__pose_d1[1U] 
                                           >> 0x18U)))),16);
    bufp->fullSData(oldp+120,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__pose_d1[1U] 
                                          >> 8U))),16);
    bufp->fullSData(oldp+121,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__pose_d1[1U] 
                                           << 8U) | 
                                          (vlSelfRef.sphere_gen_top__DOT__pose_d1[0U] 
                                           >> 0x18U)))),16);
    bufp->fullSData(oldp+122,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__pose_d1[0U] 
                                          >> 8U))),16);
    bufp->fullCData(oldp+123,((0xfU & (vlSelfRef.sphere_gen_top__DOT__pose_d1[0U] 
                                       >> 4U))),4);
    bufp->fullCData(oldp+124,((0xfU & vlSelfRef.sphere_gen_top__DOT__pose_d1[0U])),4);
    bufp->fullCData(oldp+125,(vlSelfRef.sphere_gen_top__DOT__mask_d1),4);
    bufp->fullCData(oldp+126,(vlSelfRef.sphere_gen_top__DOT__base_idx_d1),6);
    bufp->fullCData(oldp+127,(vlSelfRef.sphere_gen_top__DOT__remaining_spheres),7);
    bufp->fullCData(oldp+128,(vlSelfRef.sphere_gen_top__DOT__state),2);
    bufp->fullCData(oldp+129,(vlSelfRef.sphere_gen_top__DOT__next_state),2);
    bufp->fullCData(oldp+130,(vlSelfRef.sphere_gen_top__DOT__current_row),6);
    bufp->fullCData(oldp+131,(vlSelfRef.sphere_gen_top__DOT__spheres_processed),6);
    bufp->fullCData(oldp+132,(vlSelfRef.sphere_gen_top__DOT__global_sphere_cnt),6);
    bufp->fullBit(oldp+133,(vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__clk));
    bufp->fullBit(oldp+134,(vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__rst_n));
    bufp->fullBit(oldp+135,(vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__valid_i));
    bufp->fullBit(oldp+136,(vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__ready_o));
    bufp->fullSData(oldp+137,((0xffffU & vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__angles_i[0U])),16);
    bufp->fullSData(oldp+138,((vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__angles_i[0U] 
                               >> 0x10U)),16);
    bufp->fullSData(oldp+139,((0xffffU & vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__angles_i[1U])),16);
    bufp->fullSData(oldp+140,((vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__angles_i[1U] 
                               >> 0x10U)),16);
    bufp->fullSData(oldp+141,((0xffffU & vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__angles_i[2U])),16);
    bufp->fullSData(oldp+142,((vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__angles_i[2U] 
                               >> 0x10U)),16);
    bufp->fullSData(oldp+143,((0xffffU & vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__angles_i[3U])),16);
    bufp->fullBit(oldp+144,(vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_valid_o));
    bufp->fullBit(oldp+145,(vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_ready_i));
    bufp->fullSData(oldp+146,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[6U] 
                                           << 8U) | 
                                          (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[5U] 
                                           >> 0x18U)))),16);
    bufp->fullSData(oldp+147,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[5U] 
                                          >> 8U))),16);
    bufp->fullSData(oldp+148,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[5U] 
                                           << 8U) | 
                                          (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[4U] 
                                           >> 0x18U)))),16);
    bufp->fullSData(oldp+149,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[4U] 
                                          >> 8U))),16);
    bufp->fullSData(oldp+150,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[4U] 
                                           << 8U) | 
                                          (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[3U] 
                                           >> 0x18U)))),16);
    bufp->fullSData(oldp+151,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[3U] 
                                          >> 8U))),16);
    bufp->fullSData(oldp+152,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[3U] 
                                           << 8U) | 
                                          (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[2U] 
                                           >> 0x18U)))),16);
    bufp->fullSData(oldp+153,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[2U] 
                                          >> 8U))),16);
    bufp->fullSData(oldp+154,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[2U] 
                                           << 8U) | 
                                          (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[1U] 
                                           >> 0x18U)))),16);
    bufp->fullSData(oldp+155,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[1U] 
                                          >> 8U))),16);
    bufp->fullSData(oldp+156,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[1U] 
                                           << 8U) | 
                                          (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[0U] 
                                           >> 0x18U)))),16);
    bufp->fullSData(oldp+157,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[0U] 
                                          >> 8U))),16);
    bufp->fullCData(oldp+158,((0xfU & (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[0U] 
                                       >> 4U))),4);
    bufp->fullCData(oldp+159,((0xfU & vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o[0U])),4);
    bufp->fullCData(oldp+160,(vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__state),2);
    bufp->fullCData(oldp+161,(vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__next_state),2);
    bufp->fullCData(oldp+162,(vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__link_cnt),4);
    bufp->fullSData(oldp+163,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[6U] 
                                           << 8U) | 
                                          (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[5U] 
                                           >> 0x18U)))),16);
    bufp->fullSData(oldp+164,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[5U] 
                                          >> 8U))),16);
    bufp->fullSData(oldp+165,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[5U] 
                                           << 8U) | 
                                          (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[4U] 
                                           >> 0x18U)))),16);
    bufp->fullSData(oldp+166,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[4U] 
                                          >> 8U))),16);
    bufp->fullSData(oldp+167,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[4U] 
                                           << 8U) | 
                                          (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[3U] 
                                           >> 0x18U)))),16);
    bufp->fullSData(oldp+168,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[3U] 
                                          >> 8U))),16);
    bufp->fullSData(oldp+169,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[3U] 
                                           << 8U) | 
                                          (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[2U] 
                                           >> 0x18U)))),16);
    bufp->fullSData(oldp+170,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[2U] 
                                          >> 8U))),16);
    bufp->fullSData(oldp+171,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[2U] 
                                           << 8U) | 
                                          (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[1U] 
                                           >> 0x18U)))),16);
    bufp->fullSData(oldp+172,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[1U] 
                                          >> 8U))),16);
    bufp->fullSData(oldp+173,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[1U] 
                                           << 8U) | 
                                          (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[0U] 
                                           >> 0x18U)))),16);
    bufp->fullSData(oldp+174,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[0U] 
                                          >> 8U))),16);
    bufp->fullCData(oldp+175,((0xfU & (vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[0U] 
                                       >> 4U))),4);
    bufp->fullCData(oldp+176,((0xfU & vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_out[0U])),4);
    bufp->fullBit(oldp+177,(vlSelfRef.sphere_gen_top__DOT__u_fk_engine__DOT__pose_valid));
    bufp->fullBit(oldp+178,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__clk));
    bufp->fullBit(oldp+179,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rst_n));
    bufp->fullBit(oldp+180,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__cfg_we_i));
    bufp->fullSData(oldp+181,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__cfg_addr_i),12);
    bufp->fullIData(oldp+182,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__cfg_wdata_i),32);
    bufp->fullBit(oldp+183,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__read_req_i));
    bufp->fullCData(oldp+184,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__link_id_i),4);
    bufp->fullCData(oldp+185,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__row_idx_i),6);
    bufp->fullWData(oldp+186,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o),256);
    bufp->fullCData(oldp+194,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__count_o),6);
    bufp->fullSData(oldp+195,((0x3ffU & vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[0U])),10);
    bufp->fullSData(oldp+196,((0x3ffU & (vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[0U] 
                                         >> 0xaU))),10);
    bufp->fullSData(oldp+197,((0x3ffU & (vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[0U] 
                                         >> 0x14U))),10);
    bufp->fullSData(oldp+198,((0x3ffU & ((vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[1U] 
                                          << 2U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[0U] 
                                          >> 0x1eU)))),10);
    bufp->fullSData(oldp+199,((0x3ffU & (vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[1U] 
                                         >> 8U))),10);
    bufp->fullSData(oldp+200,((0x3ffU & (vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[1U] 
                                         >> 0x12U))),10);
    bufp->fullSData(oldp+201,((0x3ffU & ((vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[2U] 
                                          << 4U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[1U] 
                                          >> 0x1cU)))),10);
    bufp->fullSData(oldp+202,((0x3ffU & (vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[2U] 
                                         >> 6U))),10);
    bufp->fullSData(oldp+203,((0x3ffU & (vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[2U] 
                                         >> 0x10U))),10);
    bufp->fullSData(oldp+204,((0x3ffU & ((vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[3U] 
                                          << 6U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[2U] 
                                          >> 0x1aU)))),10);
    bufp->fullSData(oldp+205,((0x3ffU & (vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[3U] 
                                         >> 4U))),10);
    bufp->fullSData(oldp+206,((0x3ffU & (vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[3U] 
                                         >> 0xeU))),10);
    bufp->fullSData(oldp+207,((0x3ffU & ((vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[4U] 
                                          << 8U) | 
                                         (vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[3U] 
                                          >> 0x18U)))),10);
    bufp->fullSData(oldp+208,((0x3ffU & (vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[4U] 
                                         >> 2U))),10);
    bufp->fullSData(oldp+209,((0x3ffU & (vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[4U] 
                                         >> 0xcU))),10);
    bufp->fullSData(oldp+210,((vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__llut[4U] 
                               >> 0x16U)),10);
    bufp->fullWData(oldp+211,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__asm_buf),256);
    bufp->fullCData(oldp+219,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__asm_ptr),3);
    bufp->fullCData(oldp+220,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__sram_wr_addr),4);
    bufp->fullBit(oldp+221,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__sram_we));
    bufp->fullWData(oldp+222,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem[0]),256);
    bufp->fullWData(oldp+230,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem[1]),256);
    bufp->fullWData(oldp+238,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem[2]),256);
    bufp->fullWData(oldp+246,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem[3]),256);
    bufp->fullWData(oldp+254,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem[4]),256);
    bufp->fullWData(oldp+262,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem[5]),256);
    bufp->fullWData(oldp+270,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem[6]),256);
    bufp->fullWData(oldp+278,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem[7]),256);
    bufp->fullWData(oldp+286,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem[8]),256);
    bufp->fullWData(oldp+294,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem[9]),256);
    bufp->fullWData(oldp+302,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem[10]),256);
    bufp->fullWData(oldp+310,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem[11]),256);
    bufp->fullWData(oldp+318,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem[12]),256);
    bufp->fullWData(oldp+326,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem[13]),256);
    bufp->fullWData(oldp+334,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem[14]),256);
    bufp->fullWData(oldp+342,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__mem[15]),256);
    bufp->fullCData(oldp+350,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__abs_row_addr),4);
    bufp->fullCData(oldp+351,((0xfU & ((IData)(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__current_entry) 
                                       >> 6U))),4);
    bufp->fullCData(oldp+352,((0x3fU & (IData)(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__current_entry))),6);
    bufp->fullIData(oldp+353,(vlSelfRef.sphere_gen_top__DOT__u_local_geom_sram__DOT__unnamedblk1__DOT__i),32);
    bufp->fullBit(oldp+354,(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__clk));
    bufp->fullBit(oldp+355,(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__rst_n));
    bufp->fullBit(oldp+356,(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__valid_i));
    bufp->fullSData(oldp+357,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[6U] 
                                           << 8U) | 
                                          (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[5U] 
                                           >> 0x18U)))),16);
    bufp->fullSData(oldp+358,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[5U] 
                                          >> 8U))),16);
    bufp->fullSData(oldp+359,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[5U] 
                                           << 8U) | 
                                          (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[4U] 
                                           >> 0x18U)))),16);
    bufp->fullSData(oldp+360,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[4U] 
                                          >> 8U))),16);
    bufp->fullSData(oldp+361,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[4U] 
                                           << 8U) | 
                                          (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[3U] 
                                           >> 0x18U)))),16);
    bufp->fullSData(oldp+362,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[3U] 
                                          >> 8U))),16);
    bufp->fullSData(oldp+363,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[3U] 
                                           << 8U) | 
                                          (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[2U] 
                                           >> 0x18U)))),16);
    bufp->fullSData(oldp+364,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[2U] 
                                          >> 8U))),16);
    bufp->fullSData(oldp+365,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[2U] 
                                           << 8U) | 
                                          (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[1U] 
                                           >> 0x18U)))),16);
    bufp->fullSData(oldp+366,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[1U] 
                                          >> 8U))),16);
    bufp->fullSData(oldp+367,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[1U] 
                                           << 8U) | 
                                          (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[0U] 
                                           >> 0x18U)))),16);
    bufp->fullSData(oldp+368,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[0U] 
                                          >> 8U))),16);
    bufp->fullCData(oldp+369,((0xfU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[0U] 
                                       >> 4U))),4);
    bufp->fullCData(oldp+370,((0xfU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i[0U])),4);
    bufp->fullWData(oldp+371,(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres_i),256);
    bufp->fullCData(oldp+379,(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__valid_mask_i),4);
    bufp->fullCData(oldp+380,(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__base_sphere_idx_i),6);
    bufp->fullBit(oldp+381,(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__valid_o));
    __Vtemp_27[0U] = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[0U];
    __Vtemp_27[1U] = vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[1U];
    __Vtemp_27[2U] = (0x7ffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[2U]);
    bufp->fullWData(oldp+382,(__Vtemp_27),75);
    __Vtemp_30[0U] = ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[3U] 
                       << 0x15U) | (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[2U] 
                                    >> 0xbU));
    __Vtemp_30[1U] = ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[4U] 
                       << 0x15U) | (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[3U] 
                                    >> 0xbU));
    __Vtemp_30[2U] = (0x7ffU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[4U] 
                                >> 0xbU));
    bufp->fullWData(oldp+385,(__Vtemp_30),75);
    __Vtemp_33[0U] = ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[5U] 
                       << 0xaU) | (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[4U] 
                                   >> 0x16U));
    __Vtemp_33[1U] = ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[6U] 
                       << 0xaU) | (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[5U] 
                                   >> 0x16U));
    __Vtemp_33[2U] = (0x7ffU & ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[7U] 
                                 << 0xaU) | (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[6U] 
                                             >> 0x16U)));
    bufp->fullWData(oldp+388,(__Vtemp_33),75);
    __Vtemp_36[0U] = ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[8U] 
                       << 0x1fU) | (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[7U] 
                                    >> 1U));
    __Vtemp_36[1U] = ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[9U] 
                       << 0x1fU) | (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[8U] 
                                    >> 1U));
    __Vtemp_36[2U] = (0x7ffU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o[9U] 
                                >> 1U));
    bufp->fullWData(oldp+391,(__Vtemp_36),75);
    bufp->fullSData(oldp+394,((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[1U] 
                               >> 0x10U)),16);
    bufp->fullSData(oldp+395,((0xffffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[1U])),16);
    bufp->fullSData(oldp+396,((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[0U] 
                               >> 0x10U)),16);
    bufp->fullSData(oldp+397,((0xffffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[0U])),16);
    bufp->fullSData(oldp+398,((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[3U] 
                               >> 0x10U)),16);
    bufp->fullSData(oldp+399,((0xffffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[3U])),16);
    bufp->fullSData(oldp+400,((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[2U] 
                               >> 0x10U)),16);
    bufp->fullSData(oldp+401,((0xffffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[2U])),16);
    bufp->fullSData(oldp+402,((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[5U] 
                               >> 0x10U)),16);
    bufp->fullSData(oldp+403,((0xffffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[5U])),16);
    bufp->fullSData(oldp+404,((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[4U] 
                               >> 0x10U)),16);
    bufp->fullSData(oldp+405,((0xffffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[4U])),16);
    bufp->fullSData(oldp+406,((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[7U] 
                               >> 0x10U)),16);
    bufp->fullSData(oldp+407,((0xffffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[7U])),16);
    bufp->fullSData(oldp+408,((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[6U] 
                               >> 0x10U)),16);
    bufp->fullSData(oldp+409,((0xffffU & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres[6U])),16);
    bufp->fullSData(oldp+410,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[2U] 
                                           << 5U) | 
                                          (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[1U] 
                                           >> 0x1bU)))),16);
    bufp->fullSData(oldp+411,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[1U] 
                                          >> 0xbU))),16);
    bufp->fullSData(oldp+412,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[1U] 
                                           << 5U) | 
                                          (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[0U] 
                                           >> 0x1bU)))),16);
    bufp->fullSData(oldp+413,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[0U] 
                                          >> 0xbU))),16);
    bufp->fullCData(oldp+414,((0x3fU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[0U] 
                                        >> 5U))),6);
    bufp->fullCData(oldp+415,((0xfU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[0U] 
                                       >> 1U))),4);
    bufp->fullBit(oldp+416,((1U & vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[0U])));
    bufp->fullSData(oldp+417,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[4U] 
                                          >> 6U))),16);
    bufp->fullSData(oldp+418,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[4U] 
                                           << 0xaU) 
                                          | (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[3U] 
                                             >> 0x16U)))),16);
    bufp->fullSData(oldp+419,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[3U] 
                                          >> 6U))),16);
    bufp->fullSData(oldp+420,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[3U] 
                                           << 0xaU) 
                                          | (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[2U] 
                                             >> 0x16U)))),16);
    bufp->fullCData(oldp+421,((0x3fU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[2U] 
                                        >> 0x10U))),6);
    bufp->fullCData(oldp+422,((0xfU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[2U] 
                                       >> 0xcU))),4);
    bufp->fullBit(oldp+423,((1U & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[2U] 
                                   >> 0xbU))));
    bufp->fullSData(oldp+424,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[7U] 
                                           << 0xfU) 
                                          | (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[6U] 
                                             >> 0x11U)))),16);
    bufp->fullSData(oldp+425,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[6U] 
                                          >> 1U))),16);
    bufp->fullSData(oldp+426,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[6U] 
                                           << 0xfU) 
                                          | (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[5U] 
                                             >> 0x11U)))),16);
    bufp->fullSData(oldp+427,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[5U] 
                                          >> 1U))),16);
    bufp->fullCData(oldp+428,((0x3fU & ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[5U] 
                                         << 5U) | (
                                                   vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[4U] 
                                                   >> 0x1bU)))),6);
    bufp->fullCData(oldp+429,((0xfU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[4U] 
                                       >> 0x17U))),4);
    bufp->fullBit(oldp+430,((1U & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[4U] 
                                   >> 0x16U))));
    bufp->fullSData(oldp+431,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[9U] 
                                           << 4U) | 
                                          (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[8U] 
                                           >> 0x1cU)))),16);
    bufp->fullSData(oldp+432,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[8U] 
                                          >> 0xcU))),16);
    bufp->fullSData(oldp+433,((0xffffU & ((vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[8U] 
                                           << 4U) | 
                                          (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[7U] 
                                           >> 0x1cU)))),16);
    bufp->fullSData(oldp+434,((0xffffU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[7U] 
                                          >> 0xcU))),16);
    bufp->fullCData(oldp+435,((0x3fU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[7U] 
                                        >> 6U))),6);
    bufp->fullCData(oldp+436,((0xfU & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[7U] 
                                       >> 2U))),4);
    bufp->fullBit(oldp+437,((1U & (vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal[7U] 
                                   >> 1U))));
    bufp->fullIData(oldp+438,(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__unnamedblk1__DOT__i),32);
    bufp->fullIData(oldp+439,(vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__unnamedblk2__DOT__i),32);
}
