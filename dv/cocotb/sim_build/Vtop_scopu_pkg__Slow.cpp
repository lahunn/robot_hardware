// Verilated -*- C++ -*-
// DESCRIPTION: Verilator output: Design implementation internals
// See Vtop.h for the primary calling header

#include "Vtop__pch.h"
#include "Vtop__Syms.h"
#include "Vtop_scopu_pkg.h"

// Parameter definitions for Vtop_scopu_pkg
constexpr IData/*31:0*/ Vtop_scopu_pkg::PARALLELISM;
constexpr IData/*31:0*/ Vtop_scopu_pkg::NUM_CDUS;
constexpr IData/*31:0*/ Vtop_scopu_pkg::MAX_SPHERES;
constexpr IData/*31:0*/ Vtop_scopu_pkg::MAX_LINKS;
constexpr IData/*31:0*/ Vtop_scopu_pkg::JOINT_DOF;
constexpr IData/*31:0*/ Vtop_scopu_pkg::SPHERE_IDX_W;
constexpr IData/*31:0*/ Vtop_scopu_pkg::LINK_IDX_W;
constexpr IData/*31:0*/ Vtop_scopu_pkg::CHT_DEPTH;
constexpr IData/*31:0*/ Vtop_scopu_pkg::CHT_ADDR_W;
constexpr IData/*31:0*/ Vtop_scopu_pkg::SRAM_WIDTH;
constexpr IData/*31:0*/ Vtop_scopu_pkg::OCTREE_ADDR_WIDTH;
constexpr IData/*31:0*/ Vtop_scopu_pkg::VERSION_ID;


void Vtop_scopu_pkg___ctor_var_reset(Vtop_scopu_pkg* vlSelf);

Vtop_scopu_pkg::Vtop_scopu_pkg(Vtop__Syms* symsp, const char* v__name)
    : VerilatedModule{v__name}
    , vlSymsp{symsp}
 {
    // Reset structure values
    Vtop_scopu_pkg___ctor_var_reset(this);
}

void Vtop_scopu_pkg::__Vconfigure(bool first) {
    (void)first;  // Prevent unused variable warning
}

Vtop_scopu_pkg::~Vtop_scopu_pkg() {
}
