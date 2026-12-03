// =============================================================================
// HY-RV | tb_dot4_mac
// Description: Lab 13 testbench for dot4_mac: RTL or gate-level netlist, stimulus modes, activity window.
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

// The same testbench drives the RTL (default) or the synthesized netlist
// (+define+GATE_TOP=<netlist top>). synth/sim/sim_main.cpp generates the clock
// and writes the VCD only while window_o is 1, so the activity file covers the
// measured cycles and nothing else.
//
// Plusargs: +stimulus=random|sparse|zero  +cycles=N (window length)  +seed=N
//   random: a new operand pair every cycle (worst case for the datapath)
//   sparse: a new pair on about 1 cycle in 8; otherwise in_valid=0, a/b held
//   zero:   in_valid=1 every cycle, but a = b = 0
// At the end acc must equal a software model of the same inputs, and a
// checksum of acc over every window cycle lets flow.py compare RTL and gates.
module tb_dot4_mac #(
    parameter bit PIPELINE = 1'b0
) (
    input  logic       clk,
    input  logic       rst_n,
    output logic       window_o,
    output logic [7:0] exit_code_o
);
    logic        in_valid, clear;
    logic [31:0] a, b, acc;
`ifdef GATE_TOP
    `GATE_TOP dut (.clk, .rst_n, .in_valid, .clear, .a, .b, .acc);
`else
    dot4_mac #(.PIPELINE(PIPELINE)) dut (.clk, .rst_n, .in_valid, .clear, .a, .b, .acc);
`endif

    localparam int WARMUP = 8, DRAIN = 8;
    string           stimulus = "random";
    int unsigned     cycles = 2000, seed = 1;
    int unsigned     cycle = 0, ops = 0;
    logic [31:0]     rng, expected = '0, checksum = '0;

    function automatic logic [31:0] xorshift(input logic [31:0] x);
        x ^= x << 13; x ^= x >> 17; x ^= x << 5;
        return x;
    endfunction
    function automatic logic signed [31:0] dot4(input logic [31:0] x, y);
        dot4 = '0;
        for (int i = 0; i < 4; i++) dot4 += $signed(x[8*i +: 8]) * $signed(y[8*i +: 8]);
    endfunction

    initial begin
        void'($value$plusargs("stimulus=%s", stimulus));
        void'($value$plusargs("cycles=%d", cycles));
        void'($value$plusargs("seed=%d", seed));
        if (stimulus != "random" && stimulus != "sparse" && stimulus != "zero")
            $fatal(1, "tb_dot4_mac: +stimulus must be random, sparse or zero");
        rng = 32'h9E37_79B9 ^ seed;
    end

    assign window_o = cycle > WARMUP && cycle <= WARMUP + cycles;

    // Inputs change right after the rising edge, like the output of a register
    // outside the block. The software model sees them in the same order.
    always_ff @(posedge clk or negedge rst_n)
        if (!rst_n) begin
            in_valid <= 0; clear <= 0; a <= '0; b <= '0; cycle <= 0;
        end else begin
            automatic logic [31:0] r1 = xorshift(rng), r2 = xorshift(r1);
            automatic logic v = 0, c = 0;
            automatic logic [31:0] na = a, nb = b;
            rng   <= r2;
            cycle <= cycle + 1;
            if (cycle == WARMUP - 1) c = 1;                     // start from acc = 0
            else if (cycle >= WARMUP && cycle < WARMUP + cycles) begin
                case (stimulus)
                    "random": begin v = 1; na = r1; nb = r2; end
                    "sparse": if (r1[31:29] == 0) begin v = 1; na = r2; nb = r2 ^ r1; end
                    default:  begin v = 1; na = '0; nb = '0; end
                endcase
            end
            in_valid <= v; clear <= c; a <= na; b <= nb;
            if (c) expected <= '0;
            else if (v) begin expected <= expected + dot4(na, nb); ops <= ops + 1; end
            if (window_o) checksum <= {checksum[30:0], checksum[31]} ^ acc;
            if (cycle == WARMUP + cycles + DRAIN) begin
                $display("HYRV_SIM stimulus %s", stimulus);
                $display("HYRV_SIM window_cycles %0d", cycles);
                $display("HYRV_SIM operations %0d", ops);
                $display("HYRV_SIM acc 0x%08x", acc);
                $display("HYRV_SIM expected 0x%08x", expected);
                $display("HYRV_SIM checksum 0x%08x", checksum);
                $display("HYRV_SIM status %s", acc == expected ? "pass" : "fail");
                exit_code_o <= acc == expected ? 8'd0 : 8'd1;
                $finish;
            end
        end
endmodule
