// =============================================================================
// HY-RV | hy_rv_cpu_synth.sv
// Description: Synthesis boundary for the lab CPU (Labs 11-13): flat memory ports and commit outputs.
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

// What gets synthesized when DESIGN=cpu, lab09 or lab10: teaching_cpu from the
// chosen RTL directory, with the default core preset (ant_j0). The memory (SRAM)
// and the testbench stay outside. The two mem_if interfaces become plain ports,
// and the debug trace is left unconnected so it is optimized away; commit and
// event outputs stay, so the logic that produces them is kept.
module hy_rv_cpu_synth (
    input logic clk, rst_n,
    input logic drain_req_i, irq_software_i, irq_timer_i, irq_external_i,
    output logic drain_done_o,
    output logic i_req_valid, i_req_id, i_req_write,
    output logic [31:0] i_req_addr, i_req_wdata,
    output logic [1:0] i_req_size, i_req_memtype, i_req_priv,
    output logic [3:0] i_req_wstrb,
    input logic i_req_ready, i_resp_valid, i_resp_id, i_resp_error,
    input logic [31:0] i_resp_rdata,
    output logic i_resp_ready,
    output logic d_req_valid, d_req_id, d_req_write,
    output logic [31:0] d_req_addr, d_req_wdata,
    output logic [1:0] d_req_size, d_req_memtype, d_req_priv,
    output logic [3:0] d_req_wstrb,
    input logic d_req_ready, d_resp_valid, d_resp_id, d_resp_error,
    input logic [31:0] d_resp_rdata,
    output logic d_resp_ready,
    output logic commit_valid, commit_rd_we,
    output logic [31:0] commit_pc, commit_rd_data,
    output logic [4:0] commit_rd,
    output logic [15:0] events_o
);
    mem_if imem_if();
    mem_if dmem_if();
    assign {i_req_valid,i_req_id,i_req_addr,i_req_write,i_req_size,
            i_req_wdata,i_req_wstrb,i_req_memtype,i_req_priv,i_resp_ready} =
           {imem_if.req_valid,imem_if.req_id,imem_if.req_addr,imem_if.req_write,
            imem_if.req_size,imem_if.req_wdata,imem_if.req_wstrb,
            imem_if.req_memtype,imem_if.req_priv,imem_if.resp_ready};
    assign {imem_if.req_ready,imem_if.resp_valid,imem_if.resp_id,
            imem_if.resp_rdata,imem_if.resp_error} =
           {i_req_ready,i_resp_valid,i_resp_id,i_resp_rdata,i_resp_error};
    assign {d_req_valid,d_req_id,d_req_addr,d_req_write,d_req_size,
            d_req_wdata,d_req_wstrb,d_req_memtype,d_req_priv,d_resp_ready} =
           {dmem_if.req_valid,dmem_if.req_id,dmem_if.req_addr,dmem_if.req_write,
            dmem_if.req_size,dmem_if.req_wdata,dmem_if.req_wstrb,
            dmem_if.req_memtype,dmem_if.req_priv,dmem_if.resp_ready};
    assign {dmem_if.req_ready,dmem_if.resp_valid,dmem_if.resp_id,
            dmem_if.resp_rdata,dmem_if.resp_error} =
           {d_req_ready,d_resp_valid,d_resp_id,d_resp_rdata,d_resp_error};
    teaching_cpu #(.RESET_PC(32'h8000_0000),.INSN_QUEUE_DEPTH(0),
        .BP_PROFILE(0),.COND_POLICY(0),
        .EARLY_JAL_EN(0),.STATIC_POLICY_EN(1),.SUCCESSOR_CHECK_EN(1)) u_cpu (
        .clk,.rst_n,.imem_if,.dmem_if,.drain_req_i,.drain_done_o,
        .irq_software_i,.irq_timer_i,.irq_external_i,
        .commit_valid,.commit_pc,.commit_rd,.commit_rd_data,.commit_rd_we,
        .events_o,.trace_o()
    );
endmodule
