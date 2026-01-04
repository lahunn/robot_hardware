// Verilated -*- C++ -*-
// DESCRIPTION: Verilator output: Design internal header
// See Vtop.h for the primary calling header

#ifndef VERILATED_VTOP_SCOPU_PKG_H_
#define VERILATED_VTOP_SCOPU_PKG_H_  // guard

#include "verilated.h"


class Vtop__Syms;

class alignas(VL_CACHE_LINE_BYTES) Vtop_scopu_pkg final : public VerilatedModule {
  public:

    // INTERNAL VARIABLES
    Vtop__Syms* const vlSymsp;

    // PARAMETERS
    static constexpr IData/*31:0*/ PARALLELISM = 4U;
    static constexpr IData/*31:0*/ NUM_CDUS = 4U;
    static constexpr IData/*31:0*/ MAX_SPHERES = 0x00000040U;
    static constexpr IData/*31:0*/ MAX_LINKS = 0x00000010U;
    static constexpr IData/*31:0*/ JOINT_DOF = 7U;
    static constexpr IData/*31:0*/ SPHERE_IDX_W = 6U;
    static constexpr IData/*31:0*/ LINK_IDX_W = 4U;
    static constexpr IData/*31:0*/ CHT_DEPTH = 0x00001000U;
    static constexpr IData/*31:0*/ CHT_ADDR_W = 0x0000000cU;
    static constexpr IData/*31:0*/ SRAM_WIDTH = 0x00000100U;
    static constexpr IData/*31:0*/ OCTREE_ADDR_WIDTH = 0x0000000aU;
    static constexpr IData/*31:0*/ VERSION_ID = 0x01000000U;

    // CONSTRUCTORS
    Vtop_scopu_pkg(Vtop__Syms* symsp, const char* v__name);
    ~Vtop_scopu_pkg();
    VL_UNCOPYABLE(Vtop_scopu_pkg);

    // INTERNAL METHODS
    void __Vconfigure(bool first);
};


#endif  // guard
