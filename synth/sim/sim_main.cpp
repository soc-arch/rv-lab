// =============================================================================
// HY-RV | synth_sim_main
// Description: Verilator driver for Lab 13: clock at the synthesis period, VCD of the activity window.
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

// Simulation time is in picoseconds (verilated with --timescale 1ps/1ps), and
// one clock cycle lasts +period_ps. The VCD therefore has real time stamps:
// PrimePower turns toggle counts into toggle rates with them, so a wrong period
// here gives a wrong power. The file is opened when the testbench raises
// window_o and closed when it drops it.
#include "top.h"   // written by flow.py: #include "V<tb>.h" and using VTop = V<tb>;
#include "verilated.h"
#include "verilated_vcd_c.h"
#include <cstdlib>
#include <cstring>
#include <iostream>
#include <memory>
#include <string>

int main(int argc, char** argv) {
    auto context = std::make_unique<VerilatedContext>();
    context->commandArgs(argc, argv);
    uint64_t period_ps = 0;
    std::string vcd_path;
    for (int n = 1; n < argc; ++n) {
        if (std::strncmp(argv[n], "+period_ps=", 11) == 0) period_ps = std::strtoull(argv[n] + 11, nullptr, 10);
        if (std::strncmp(argv[n], "+vcd=", 5) == 0) vcd_path = argv[n] + 5;
    }
    if (period_ps < 2) { std::cerr << "sim_main: +period_ps=<clock period in ps> is required\n"; return 2; }
    if (!vcd_path.empty()) context->traceEverOn(true);
    auto top = std::make_unique<VTop>(context.get());
    auto vcd = std::make_unique<VerilatedVcdC>();
    if (!vcd_path.empty()) top->trace(vcd.get(), 99);
    bool open = false, done = false;
    top->clk = 0; top->rst_n = 0; top->eval();
    for (uint64_t cycle = 0; !context->gotFinish(); ++cycle) {
        top->rst_n = cycle >= 4;
        top->clk = 0; top->eval();
        if (open) vcd->dump(context->time());
        context->timeInc(period_ps / 2);
        top->clk = 1; top->eval();
        if (!vcd_path.empty() && !open && !done && top->window_o) { vcd->open(vcd_path.c_str()); open = true; }
        if (open && !top->window_o) {   // include this edge: the file spans exactly the window
            vcd->dump(context->time()); vcd->close(); open = false; done = true;
        }
        if (open) vcd->dump(context->time());
        context->timeInc(period_ps - period_ps / 2);
    }
    if (open) vcd->close();
    top->final();
    return top->exit_code_o;
}
