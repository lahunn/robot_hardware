// Implementation Stage: Functional
// =============================================================================
// File: fixed_point_pkg.sv
// Description: Fixed point math utilities (saturation, rounding, format convert)
// Notes:
// - Aligned to scopu_pkg numeric formats (Q2.14, Q3.13, Q16.16)
// - Helpers are small, side-effect free, synthesizable
// =============================================================================

`timescale 1ns/1ps

package fixed_point_pkg;

    import scopu_pkg::*;

    // ---------------------------------------------------------------------
    // Saturation helpers
    // ---------------------------------------------------------------------
    function automatic fp16_q214_t sat16(input logic signed [31:0] val);
        if (val > 32'sh0000_7FFF)      sat16 = 16'sh7FFF;
        else if (val < 32'shFFFF_8000) sat16 = 16'sh8000;
        else                           sat16 = val[15:0];
    endfunction

    function automatic fp32_q1616_t sat32(input logic signed [63:0] val);
        if (val > 64'sh0000_0000_7FFF_FFFF)      sat32 = 32'sh7FFF_FFFF;
        else if (val < 64'shFFFF_FFFF_8000_0000) sat32 = 32'sh8000_0000;
        else                                     sat32 = val[31:0];
    endfunction

    // ---------------------------------------------------------------------
    // Saturating add / sub (16-bit)
    // ---------------------------------------------------------------------
    function automatic fp16_q214_t sat_add16(
        input fp16_q214_t a,
        input fp16_q214_t b
    );
        logic signed [31:0] sum_ext;
        sum_ext = {{16{a[15]}}, a} + {{16{b[15]}}, b};
        sat_add16 = sat16(sum_ext);
    endfunction

    function automatic fp16_q214_t sat_sub16(
        input fp16_q214_t a,
        input fp16_q214_t b
    );
        logic signed [31:0] diff_ext;
        diff_ext = {{16{a[15]}}, a} - {{16{b[15]}}, b};
        sat_sub16 = sat16(diff_ext);
    endfunction

    // ---------------------------------------------------------------------
    // Signed right shift with rounding (symmetrical)
    // val >>> sh, rounded to nearest, ties away from zero
    // ---------------------------------------------------------------------
    function automatic logic signed [31:0] rshift_round(
        input logic signed [31:0] val,
        input int sh
    );
        if (sh <= 0) begin
            rshift_round = val <<< (-sh);
        end else begin
            logic signed [31:0] bias;
            bias = (val >= 0) ? (32'sd1 <<< (sh-1)) : - (32'sd1 <<< (sh-1));
            rshift_round = (val + bias) >>> sh;
        end
    endfunction

    // ---------------------------------------------------------------------
    // Multiply, then right-shift with rounding, saturate to 16-bit
    // shift: number of LSBs to discard after multiply
    // ---------------------------------------------------------------------
    function automatic fp16_q214_t mul_shift_round_sat16(
        input fp16_q214_t a,
        input fp16_q214_t b,
        input int shift
    );
        logic signed [31:0] prod;
        logic signed [31:0] adj;
        prod = $signed(a) * $signed(b);
        if (shift > 0) begin
            logic signed [31:0] bias;
            bias = (prod >= 0) ? (32'sd1 <<< (shift-1)) : - (32'sd1 <<< (shift-1));
            adj  = (prod + bias) >>> shift;
        end else if (shift < 0) begin
            adj = prod <<< (-shift);
        end else begin
            adj = prod;
        end
        mul_shift_round_sat16 = sat16(adj);
    endfunction

    // ---------------------------------------------------------------------
    // Format conversions
    // ---------------------------------------------------------------------

    // Q3.13 -> Q2.14 (gain 1 fractional bit, lose 1 integer bit)
    function automatic fp16_q214_t q313_to_q214(input fp16_q313_t in);
        logic signed [16:0] tmp;
        tmp = {in, 1'b0}; // shift left by 1
        q313_to_q214 = sat16({{15{tmp[16]}}, tmp});
    endfunction

    // Q2.14 -> Q3.13 (drop 1 fractional bit, add 1 integer bit)
    function automatic fp16_q313_t q214_to_q313(input fp16_q214_t in);
        logic signed [31:0] tmp;
        tmp = rshift_round({{16{in[15]}}, in}, 1);
        q214_to_q313 = tmp[15:0];
    endfunction

    // Q2.14 -> Q16.16 (extend, add 2 fractional bits)
    function automatic fp32_q1616_t q214_to_q1616(input fp16_q214_t in);
        q214_to_q1616 = {{16{in[15]}}, in} <<< 2;
    endfunction

    // Q3.13 -> Q16.16 (extend, add 3 fractional bits)
    function automatic fp32_q1616_t q313_to_q1616(input fp16_q313_t in);
        q313_to_q1616 = {{16{in[15]}}, in} <<< 3;
    endfunction

    // Q16.16 -> Q2.14 (drop 2 fractional bits with rounding + saturation)
    function automatic fp16_q214_t q1616_to_q214(input fp32_q1616_t in);
        logic signed [31:0] tmp;
        tmp = rshift_round(in, 2);
        q1616_to_q214 = sat16(tmp);
    endfunction

    // Q16.16 -> Q3.13 (drop 3 fractional bits with rounding + saturation)
    function automatic fp16_q313_t q1616_to_q313(input fp32_q1616_t in);
        logic signed [31:0] tmp;
        tmp = rshift_round(in, 3);
        q1616_to_q313 = sat16(tmp);
    endfunction

endpackage
