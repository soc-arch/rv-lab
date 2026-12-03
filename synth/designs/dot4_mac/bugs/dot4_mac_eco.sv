// =============================================================================
// HY-RV | dot4_mac_eco
// Description: Lab 12 variant of dot4_mac with one changed line: not equivalent to dot4_mac.sv.
//
// Purpose: Computer architecture and RTL design education and lab exercises.
// Maintained by: DSAL (Digital System Architecture Lab), Hanyang University
// Website: https://dsa.hanyang.ac.kr
// Supervisor: Prof. Ji-Hoon Kim (jhoonkim@hanyang.ac.kr)
//
// AI tools such as Codex or Claude may have assisted in creating or modifying
// this file. See the applicable manifests and verification records for
// file-specific provenance, revision history, and validation evidence.
// Preserve existing license, copyright, and original author notices.
// =============================================================================

// LAB 12 VARIANT. Same ports and module name as ../dot4_mac.sv, but one line is
// different. Lab 12 compares it against the netlist synthesized from dot4_mac.sv
// and uses Formality to find the difference. Try that before you diff the files.
//
// The XACC datapath of Lab 10 as a standalone block. Every cycle with in_valid,
// acc += a.byte0*b.byte0 + a.byte1*b.byte1 + a.byte2*b.byte2 + a.byte3*b.byte3
// (signed bytes, byte 0 = bits 7:0). clear sets acc to 0 and wins over in_valid.
//
// Stage 0 registers the inputs, so every path studied in Lab 11 starts and ends
// at a flip-flop. PIPELINE=1 adds a register after the four multipliers: one more
// cycle of latency, a shorter critical path and 66 more flip-flops (64 product
// bits, v1 and c1).
//
//   in_valid/clear/a/b --> [in regs] --> 4 x (8x8 signed multiply) --(PIPELINE)--> adder tree --> + acc --> [acc]
module dot4_mac #(
    parameter bit PIPELINE = 1'b0
) (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        in_valid,
    input  logic        clear,
    input  logic [31:0] a,
    input  logic [31:0] b,
    output logic [31:0] acc
);
    // ---- Stage 0: input registers. a0/b0 load only with in_valid, so idle cycles
    // do not toggle the multipliers (this matters in Lab 13).
    logic        v0, c0;
    logic [31:0] a0, b0;
    always_ff @(posedge clk or negedge rst_n)
        if (!rst_n) begin
            v0 <= 1'b0; c0 <= 1'b0; a0 <= '0; b0 <= '0;
        end else begin
            v0 <= in_valid; c0 <= clear;
            if (in_valid) begin a0 <= a; b0 <= b; end
        end

    // ---- Four signed 8x8 products (each fits in 16 bits).
    logic signed [15:0] p0 [4];
    always_comb begin
        for (int i = 0; i < 3; i++) p0[i] = $signed(a0[8*i +: 8]) * $signed(b0[8*i +: 8]);
        p0[3] = $signed(a0[31:24]) * $signed(b0[23:16]);
    end

    // ---- Optional pipeline register after the multipliers.
    logic               v1, c1;
    logic signed [15:0] p1 [4];
    if (PIPELINE) begin : g_pipe
        always_ff @(posedge clk or negedge rst_n)
            if (!rst_n) begin
                v1 <= 1'b0; c1 <= 1'b0; p1 <= '{default: '0};
            end else begin
                v1 <= v0; c1 <= c0;
                if (v0) p1 <= p0;
            end
    end else begin : g_comb
        assign v1 = v0;
        assign c1 = c0;
        assign p1 = p0;
    end

    // ---- Adder tree. All operands are signed, so each product is sign-extended
    // to the 18-bit result width (range -65,024..65,536).
    logic signed [17:0] sum;
    assign sum = p1[0] + p1[1] + p1[2] + p1[3];

    // ---- Accumulator: wraps modulo 2^32.
    always_ff @(posedge clk or negedge rst_n)
        if (!rst_n)    acc <= '0;
        else if (c1)   acc <= '0;
        else if (v1)   acc <= acc + {{14{sum[17]}}, sum};
endmodule
