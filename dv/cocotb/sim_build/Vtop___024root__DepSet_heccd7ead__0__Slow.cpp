// Verilated -*- C++ -*-
// DESCRIPTION: Verilator output: Design implementation internals
// See Vtop.h for the primary calling header

#include "Vtop__pch.h"
#include "Vtop___024root.h"

VL_ATTR_COLD void Vtop___024root___eval_static(Vtop___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtop___024root___eval_static\n"); );
    Vtop__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Body
    vlSelfRef.__Vtrigprevexpr___TOP__clk__0 = vlSelfRef.clk;
    vlSelfRef.__Vtrigprevexpr___TOP__rst_n__0 = vlSelfRef.rst_n;
}

VL_ATTR_COLD void Vtop___024root___eval_initial__TOP(Vtop___024root* vlSelf);

VL_ATTR_COLD void Vtop___024root___eval_initial(Vtop___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtop___024root___eval_initial\n"); );
    Vtop__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Body
    Vtop___024root___eval_initial__TOP(vlSelf);
}

VL_ATTR_COLD void Vtop___024root___eval_initial__TOP(Vtop___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtop___024root___eval_initial__TOP\n"); );
    Vtop__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Body
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__unnamedblk1__DOT__i = 1U;
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__unnamedblk1__DOT__i = 2U;
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__unnamedblk1__DOT__i = 3U;
    vlSelfRef.sphere_gen_top__DOT__u_parallel_transform_engine__DOT__unnamedblk1__DOT__i = 4U;
}

VL_ATTR_COLD void Vtop___024root___eval_final(Vtop___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtop___024root___eval_final\n"); );
    Vtop__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
}

#ifdef VL_DEBUG
VL_ATTR_COLD void Vtop___024root___dump_triggers__stl(Vtop___024root* vlSelf);
#endif  // VL_DEBUG
VL_ATTR_COLD bool Vtop___024root___eval_phase__stl(Vtop___024root* vlSelf);

VL_ATTR_COLD void Vtop___024root___eval_settle(Vtop___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtop___024root___eval_settle\n"); );
    Vtop__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Init
    IData/*31:0*/ __VstlIterCount;
    CData/*0:0*/ __VstlContinue;
    // Body
    __VstlIterCount = 0U;
    vlSelfRef.__VstlFirstIteration = 1U;
    __VstlContinue = 1U;
    while (__VstlContinue) {
        if (VL_UNLIKELY(((0x64U < __VstlIterCount)))) {
#ifdef VL_DEBUG
            Vtop___024root___dump_triggers__stl(vlSelf);
#endif
            VL_FATAL_MT("../../rtl/sgu/sphere_gen_top.sv", 9, "", "Settle region did not converge.");
        }
        __VstlIterCount = ((IData)(1U) + __VstlIterCount);
        __VstlContinue = 0U;
        if (Vtop___024root___eval_phase__stl(vlSelf)) {
            __VstlContinue = 1U;
        }
        vlSelfRef.__VstlFirstIteration = 0U;
    }
}

#ifdef VL_DEBUG
VL_ATTR_COLD void Vtop___024root___dump_triggers__stl(Vtop___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtop___024root___dump_triggers__stl\n"); );
    Vtop__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Body
    if ((1U & (~ vlSelfRef.__VstlTriggered.any()))) {
        VL_DBG_MSGF("         No triggers active\n");
    }
    if ((1ULL & vlSelfRef.__VstlTriggered.word(0U))) {
        VL_DBG_MSGF("         'stl' region trigger index 0 is active: Internal 'stl' trigger - first iteration\n");
    }
}
#endif  // VL_DEBUG

void Vtop___024root___ico_sequent__TOP__0(Vtop___024root* vlSelf);

VL_ATTR_COLD void Vtop___024root___eval_stl(Vtop___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtop___024root___eval_stl\n"); );
    Vtop__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Body
    if ((1ULL & vlSelfRef.__VstlTriggered.word(0U))) {
        Vtop___024root___ico_sequent__TOP__0(vlSelf);
    }
}

VL_ATTR_COLD void Vtop___024root___eval_triggers__stl(Vtop___024root* vlSelf);

VL_ATTR_COLD bool Vtop___024root___eval_phase__stl(Vtop___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtop___024root___eval_phase__stl\n"); );
    Vtop__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Init
    CData/*0:0*/ __VstlExecute;
    // Body
    Vtop___024root___eval_triggers__stl(vlSelf);
    __VstlExecute = vlSelfRef.__VstlTriggered.any();
    if (__VstlExecute) {
        Vtop___024root___eval_stl(vlSelf);
    }
    return (__VstlExecute);
}

#ifdef VL_DEBUG
VL_ATTR_COLD void Vtop___024root___dump_triggers__ico(Vtop___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtop___024root___dump_triggers__ico\n"); );
    Vtop__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Body
    if ((1U & (~ vlSelfRef.__VicoTriggered.any()))) {
        VL_DBG_MSGF("         No triggers active\n");
    }
    if ((1ULL & vlSelfRef.__VicoTriggered.word(0U))) {
        VL_DBG_MSGF("         'ico' region trigger index 0 is active: Internal 'ico' trigger - first iteration\n");
    }
}
#endif  // VL_DEBUG

#ifdef VL_DEBUG
VL_ATTR_COLD void Vtop___024root___dump_triggers__act(Vtop___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtop___024root___dump_triggers__act\n"); );
    Vtop__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Body
    if ((1U & (~ vlSelfRef.__VactTriggered.any()))) {
        VL_DBG_MSGF("         No triggers active\n");
    }
    if ((1ULL & vlSelfRef.__VactTriggered.word(0U))) {
        VL_DBG_MSGF("         'act' region trigger index 0 is active: @(posedge clk)\n");
    }
    if ((2ULL & vlSelfRef.__VactTriggered.word(0U))) {
        VL_DBG_MSGF("         'act' region trigger index 1 is active: @(negedge rst_n)\n");
    }
}
#endif  // VL_DEBUG

#ifdef VL_DEBUG
VL_ATTR_COLD void Vtop___024root___dump_triggers__nba(Vtop___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtop___024root___dump_triggers__nba\n"); );
    Vtop__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Body
    if ((1U & (~ vlSelfRef.__VnbaTriggered.any()))) {
        VL_DBG_MSGF("         No triggers active\n");
    }
    if ((1ULL & vlSelfRef.__VnbaTriggered.word(0U))) {
        VL_DBG_MSGF("         'nba' region trigger index 0 is active: @(posedge clk)\n");
    }
    if ((2ULL & vlSelfRef.__VnbaTriggered.word(0U))) {
        VL_DBG_MSGF("         'nba' region trigger index 1 is active: @(negedge rst_n)\n");
    }
}
#endif  // VL_DEBUG

VL_ATTR_COLD void Vtop___024root___ctor_var_reset(Vtop___024root* vlSelf) {
    VL_DEBUG_IF(VL_DBG_MSGF("+    Vtop___024root___ctor_var_reset\n"); );
    Vtop__Syms* const __restrict vlSymsp VL_ATTR_UNUSED = vlSelf->vlSymsp;
    auto& vlSelfRef = std::ref(*vlSelf).get();
    // Body
    const uint64_t __VscopeHash = VL_MURMUR64_HASH(vlSelf->name());
    vlSelf->clk = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 16707436170211756652ull);
    vlSelf->rst_n = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 1638864771569018232ull);
    vlSelf->cfg_we_i = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 6409504957320771170ull);
    vlSelf->cfg_addr_i = VL_SCOPED_RAND_RESET_I(12, __VscopeHash, 10108581663128876698ull);
    vlSelf->cfg_wdata_i = VL_SCOPED_RAND_RESET_I(32, __VscopeHash, 17667327468064638099ull);
    vlSelf->angles_valid_i = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 12177108418280657418ull);
    vlSelf->angles_ready_o = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 4425642416132059286ull);
    VL_SCOPED_RAND_RESET_W(112, vlSelf->angles_data_i, __VscopeHash, 13711711319326975143ull);
    vlSelf->sphere_valid_o = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 208106903072528549ull);
    vlSelf->ready_i = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 2487444212943817592ull);
    VL_SCOPED_RAND_RESET_W(300, vlSelf->sphere_data_o, __VscopeHash, 2716660841861891817ull);
    vlSelf->sphere_gen_top__DOT__clk = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 12383819051125812948ull);
    vlSelf->sphere_gen_top__DOT__rst_n = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 10777392694386580888ull);
    vlSelf->sphere_gen_top__DOT__cfg_we_i = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 10122597897331801979ull);
    vlSelf->sphere_gen_top__DOT__cfg_addr_i = VL_SCOPED_RAND_RESET_I(12, __VscopeHash, 13317822287795212756ull);
    vlSelf->sphere_gen_top__DOT__cfg_wdata_i = VL_SCOPED_RAND_RESET_I(32, __VscopeHash, 10066274911074953453ull);
    vlSelf->sphere_gen_top__DOT__angles_valid_i = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 16051422641854327453ull);
    vlSelf->sphere_gen_top__DOT__angles_ready_o = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 14290688931497260991ull);
    VL_SCOPED_RAND_RESET_W(112, vlSelf->sphere_gen_top__DOT__angles_data_i, __VscopeHash, 9942049219776073085ull);
    vlSelf->sphere_gen_top__DOT__sphere_valid_o = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 7338212914347415908ull);
    vlSelf->sphere_gen_top__DOT__ready_i = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 15356846835481724637ull);
    VL_SCOPED_RAND_RESET_W(300, vlSelf->sphere_gen_top__DOT__sphere_data_o, __VscopeHash, 12676887617929538835ull);
    vlSelf->sphere_gen_top__DOT__fk_pose_valid = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 80253518452634222ull);
    vlSelf->sphere_gen_top__DOT__fk_pose_ready = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 10343031951375423337ull);
    VL_SCOPED_RAND_RESET_W(200, vlSelf->sphere_gen_top__DOT__fk_pose_data, __VscopeHash, 6528175413416525120ull);
    vlSelf->sphere_gen_top__DOT__sram_read_req = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 2426460636712311558ull);
    vlSelf->sphere_gen_top__DOT__sram_link_id = VL_SCOPED_RAND_RESET_I(4, __VscopeHash, 12550120726898527477ull);
    vlSelf->sphere_gen_top__DOT__sram_row_idx = VL_SCOPED_RAND_RESET_I(6, __VscopeHash, 12262658120609673545ull);
    VL_SCOPED_RAND_RESET_W(256, vlSelf->sphere_gen_top__DOT__sram_rdata, __VscopeHash, 12511848745957412788ull);
    vlSelf->sphere_gen_top__DOT__sram_count = VL_SCOPED_RAND_RESET_I(6, __VscopeHash, 2570605987580058101ull);
    vlSelf->sphere_gen_top__DOT__pt_valid_in = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 4285165297677473603ull);
    VL_SCOPED_RAND_RESET_W(200, vlSelf->sphere_gen_top__DOT__pt_pose_in, __VscopeHash, 15792487686128448641ull);
    VL_SCOPED_RAND_RESET_W(256, vlSelf->sphere_gen_top__DOT__pt_spheres_in, __VscopeHash, 11462344751730480962ull);
    vlSelf->sphere_gen_top__DOT__pt_mask_in = VL_SCOPED_RAND_RESET_I(4, __VscopeHash, 4931883614015534546ull);
    vlSelf->sphere_gen_top__DOT__pt_base_idx_in = VL_SCOPED_RAND_RESET_I(6, __VscopeHash, 16747334923759886437ull);
    vlSelf->sphere_gen_top__DOT__sram_req_d1 = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 7473199090004199994ull);
    VL_SCOPED_RAND_RESET_W(200, vlSelf->sphere_gen_top__DOT__pose_d1, __VscopeHash, 9743504898780007895ull);
    vlSelf->sphere_gen_top__DOT__mask_d1 = VL_SCOPED_RAND_RESET_I(4, __VscopeHash, 13496576780919566480ull);
    vlSelf->sphere_gen_top__DOT__base_idx_d1 = VL_SCOPED_RAND_RESET_I(6, __VscopeHash, 11000140497879088848ull);
    vlSelf->sphere_gen_top__DOT__remaining_spheres = VL_SCOPED_RAND_RESET_I(7, __VscopeHash, 15165434631239551260ull);
    vlSelf->sphere_gen_top__DOT__state = VL_SCOPED_RAND_RESET_I(2, __VscopeHash, 3867992486382001842ull);
    vlSelf->sphere_gen_top__DOT__next_state = VL_SCOPED_RAND_RESET_I(2, __VscopeHash, 1624552288389035667ull);
    vlSelf->sphere_gen_top__DOT__current_row = VL_SCOPED_RAND_RESET_I(6, __VscopeHash, 15749114676871480182ull);
    vlSelf->sphere_gen_top__DOT__spheres_processed = VL_SCOPED_RAND_RESET_I(6, __VscopeHash, 13716297272123380673ull);
    vlSelf->sphere_gen_top__DOT__global_sphere_cnt = VL_SCOPED_RAND_RESET_I(6, __VscopeHash, 15587189525083588485ull);
    vlSelf->sphere_gen_top__DOT__u_fk_engine__DOT__clk = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 5516700588862050045ull);
    vlSelf->sphere_gen_top__DOT__u_fk_engine__DOT__rst_n = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 4954178791940080284ull);
    vlSelf->sphere_gen_top__DOT__u_fk_engine__DOT__valid_i = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 1111587529655130950ull);
    vlSelf->sphere_gen_top__DOT__u_fk_engine__DOT__ready_o = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 1533475202708152353ull);
    VL_SCOPED_RAND_RESET_W(112, vlSelf->sphere_gen_top__DOT__u_fk_engine__DOT__angles_i, __VscopeHash, 12738484524132488952ull);
    vlSelf->sphere_gen_top__DOT__u_fk_engine__DOT__pose_valid_o = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 8855644667714073999ull);
    vlSelf->sphere_gen_top__DOT__u_fk_engine__DOT__pose_ready_i = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 4126259792771412332ull);
    VL_SCOPED_RAND_RESET_W(200, vlSelf->sphere_gen_top__DOT__u_fk_engine__DOT__pose_data_o, __VscopeHash, 1975564518165332053ull);
    vlSelf->sphere_gen_top__DOT__u_fk_engine__DOT__state = VL_SCOPED_RAND_RESET_I(2, __VscopeHash, 15061426152415673781ull);
    vlSelf->sphere_gen_top__DOT__u_fk_engine__DOT__next_state = VL_SCOPED_RAND_RESET_I(2, __VscopeHash, 15415478836609774016ull);
    vlSelf->sphere_gen_top__DOT__u_fk_engine__DOT__link_cnt = VL_SCOPED_RAND_RESET_I(4, __VscopeHash, 18079313918314468412ull);
    VL_SCOPED_RAND_RESET_W(200, vlSelf->sphere_gen_top__DOT__u_fk_engine__DOT__pose_out, __VscopeHash, 5377541426053034802ull);
    vlSelf->sphere_gen_top__DOT__u_fk_engine__DOT__pose_valid = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 14151178112540260522ull);
    vlSelf->sphere_gen_top__DOT__u_local_geom_sram__DOT__clk = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 6833713279772421029ull);
    vlSelf->sphere_gen_top__DOT__u_local_geom_sram__DOT__rst_n = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 11232825020490447885ull);
    vlSelf->sphere_gen_top__DOT__u_local_geom_sram__DOT__cfg_we_i = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 5539790022687603632ull);
    vlSelf->sphere_gen_top__DOT__u_local_geom_sram__DOT__cfg_addr_i = VL_SCOPED_RAND_RESET_I(12, __VscopeHash, 15332689030615565451ull);
    vlSelf->sphere_gen_top__DOT__u_local_geom_sram__DOT__cfg_wdata_i = VL_SCOPED_RAND_RESET_I(32, __VscopeHash, 17287070521036507633ull);
    vlSelf->sphere_gen_top__DOT__u_local_geom_sram__DOT__read_req_i = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 6785649329592322647ull);
    vlSelf->sphere_gen_top__DOT__u_local_geom_sram__DOT__link_id_i = VL_SCOPED_RAND_RESET_I(4, __VscopeHash, 7470170581201676711ull);
    vlSelf->sphere_gen_top__DOT__u_local_geom_sram__DOT__row_idx_i = VL_SCOPED_RAND_RESET_I(6, __VscopeHash, 11626643375297386638ull);
    VL_SCOPED_RAND_RESET_W(256, vlSelf->sphere_gen_top__DOT__u_local_geom_sram__DOT__rdata_o, __VscopeHash, 1029715690732395768ull);
    vlSelf->sphere_gen_top__DOT__u_local_geom_sram__DOT__count_o = VL_SCOPED_RAND_RESET_I(6, __VscopeHash, 2269235327697004145ull);
    VL_SCOPED_RAND_RESET_W(160, vlSelf->sphere_gen_top__DOT__u_local_geom_sram__DOT__llut, __VscopeHash, 3129984142392787664ull);
    VL_SCOPED_RAND_RESET_W(256, vlSelf->sphere_gen_top__DOT__u_local_geom_sram__DOT__asm_buf, __VscopeHash, 3216451643294510849ull);
    vlSelf->sphere_gen_top__DOT__u_local_geom_sram__DOT__asm_ptr = VL_SCOPED_RAND_RESET_I(3, __VscopeHash, 11917026904556661923ull);
    vlSelf->sphere_gen_top__DOT__u_local_geom_sram__DOT__sram_wr_addr = VL_SCOPED_RAND_RESET_I(4, __VscopeHash, 11261789324581290902ull);
    vlSelf->sphere_gen_top__DOT__u_local_geom_sram__DOT__sram_we = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 12498258943469316854ull);
    for (int __Vi0 = 0; __Vi0 < 16; ++__Vi0) {
        VL_SCOPED_RAND_RESET_W(256, vlSelf->sphere_gen_top__DOT__u_local_geom_sram__DOT__mem[__Vi0], __VscopeHash, 7172934557244393647ull);
    }
    vlSelf->sphere_gen_top__DOT__u_local_geom_sram__DOT__abs_row_addr = VL_SCOPED_RAND_RESET_I(4, __VscopeHash, 9336114926741322229ull);
    vlSelf->sphere_gen_top__DOT__u_local_geom_sram__DOT__current_entry = VL_SCOPED_RAND_RESET_I(10, __VscopeHash, 12191337039029538440ull);
    vlSelf->sphere_gen_top__DOT__u_local_geom_sram__DOT__unnamedblk1__DOT__i = 0;
    vlSelf->sphere_gen_top__DOT__u_local_geom_sram__DOT____Vlvbound_hcac922c0__0 = VL_SCOPED_RAND_RESET_I(10, __VscopeHash, 13109756203653477843ull);
    vlSelf->sphere_gen_top__DOT__u_parallel_transform_engine__DOT__clk = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 7230020132734792299ull);
    vlSelf->sphere_gen_top__DOT__u_parallel_transform_engine__DOT__rst_n = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 11256831892584297359ull);
    vlSelf->sphere_gen_top__DOT__u_parallel_transform_engine__DOT__valid_i = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 5934150424802029993ull);
    VL_SCOPED_RAND_RESET_W(200, vlSelf->sphere_gen_top__DOT__u_parallel_transform_engine__DOT__pose_i, __VscopeHash, 1530577010974294448ull);
    VL_SCOPED_RAND_RESET_W(256, vlSelf->sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres_i, __VscopeHash, 12797369258111366342ull);
    vlSelf->sphere_gen_top__DOT__u_parallel_transform_engine__DOT__valid_mask_i = VL_SCOPED_RAND_RESET_I(4, __VscopeHash, 9121089164601906795ull);
    vlSelf->sphere_gen_top__DOT__u_parallel_transform_engine__DOT__base_sphere_idx_i = VL_SCOPED_RAND_RESET_I(6, __VscopeHash, 5145485819253276666ull);
    vlSelf->sphere_gen_top__DOT__u_parallel_transform_engine__DOT__valid_o = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 4327742444036693392ull);
    VL_SCOPED_RAND_RESET_W(300, vlSelf->sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_o, __VscopeHash, 2732645647381695025ull);
    VL_SCOPED_RAND_RESET_W(256, vlSelf->sphere_gen_top__DOT__u_parallel_transform_engine__DOT__local_spheres, __VscopeHash, 17461763498138183247ull);
    VL_SCOPED_RAND_RESET_W(300, vlSelf->sphere_gen_top__DOT__u_parallel_transform_engine__DOT__spheres_internal, __VscopeHash, 4513337313915585713ull);
    vlSelf->sphere_gen_top__DOT__u_parallel_transform_engine__DOT__unnamedblk1__DOT__i = 0;
    vlSelf->sphere_gen_top__DOT__u_parallel_transform_engine__DOT__unnamedblk2__DOT__i = 0;
    vlSelf->sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hc131585c__0 = VL_SCOPED_RAND_RESET_I(16, __VscopeHash, 18345073260953398592ull);
    vlSelf->sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hc0fce32b__0 = VL_SCOPED_RAND_RESET_I(16, __VscopeHash, 7947202823250451190ull);
    vlSelf->sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hbeace55a__0 = VL_SCOPED_RAND_RESET_I(16, __VscopeHash, 81697426412830400ull);
    vlSelf->sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hc0feed61__0 = VL_SCOPED_RAND_RESET_I(16, __VscopeHash, 2197477320607848713ull);
    vlSelf->sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hbeb5e278__0 = VL_SCOPED_RAND_RESET_I(4, __VscopeHash, 14432202072527918295ull);
    vlSelf->sphere_gen_top__DOT__u_parallel_transform_engine__DOT____Vlvbound_hbe785f12__0 = VL_SCOPED_RAND_RESET_I(6, __VscopeHash, 4149215517613294849ull);
    vlSelf->__Vdly__sphere_gen_top__DOT__u_local_geom_sram__DOT__asm_ptr = VL_SCOPED_RAND_RESET_I(3, __VscopeHash, 10241824324056069524ull);
    vlSelf->__Vtrigprevexpr___TOP__clk__0 = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 9526919608049418986ull);
    vlSelf->__Vtrigprevexpr___TOP__rst_n__0 = VL_SCOPED_RAND_RESET_I(1, __VscopeHash, 14803524876191471008ull);
}
