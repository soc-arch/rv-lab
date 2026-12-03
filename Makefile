# =============================================================================
# HY-RV | Makefile
# Description: Student laboratory commands and actual CPU preset selection.
#
# Purpose: Computer architecture and RTL design education and lab exercises.
# Maintained by: DSAL (Digital System Architecture Lab), Hanyang University
# Website: https://dsa.hanyang.ac.kr
# Supervisor: Prof. Ji-Hoon Kim (jhoonkim@hanyang.ac.kr)
#
# AI tools such as Codex or Claude may have assisted in creating or modifying
# this file. See the applicable manifests and verification records for
# file-specific provenance, revision history, and validation evidence.
# Preserve existing license, copyright, and original author notices.
# =============================================================================

PYTHON ?= python3
PRESET ?= $(if $(LAB_CORE_PRESET),$(LAB_CORE_PRESET),ant_j0)
MEMORY_ADAPTER ?= $(if $(LAB_MEMORY_ADAPTER),$(LAB_MEMORY_ADAPTER),ii1)
export LAB_CORE_PRESET := $(PRESET)
export LAB_MEMORY_ADAPTER := $(MEMORY_ADAPTER)
APP ?= 01_arithmetic
OPT ?= O2
ITERATIONS ?= 1
CAMERA_MODE ?= pipeline
PORT ?= 8770
MEMORY ?= fast
TRACE_LIMIT ?= 20000
FRAME ?= 0
NOISE_SEED ?= 1
ifneq ($(RTL_DIR),)
export LAB_RTL_DIR := $(RTL_DIR)
endif
ARGS = --app $(APP) --opt $(OPT) --iterations $(ITERATIONS)
ARGS += --camera-mode $(CAMERA_MODE)
ARGS += --memory-profile $(MEMORY) --trace-limit $(TRACE_LIMIT)
ARGS += --frame $(FRAME) --noise-seed $(NOISE_SEED)
ifneq ($(NAME),)
ARGS += --name "$(NAME)"
endif
ifneq ($(TITLE),)
ARGS += --title "$(TITLE)"
endif
ifneq ($(DESCRIPTION),)
ARGS += --description "$(DESCRIPTION)"
endif
ifeq ($(CSR),1)
ARGS += --csr-counters
endif
ifeq ($(COMMITS),1)
ARGS += --commit-log
endif
ifneq ($(CLOCK_MHZ),)
ARGS += --clock-mhz $(CLOCK_MHZ)
endif
ifneq ($(I_LATENCY),)
ARGS += --i-latency $(I_LATENCY)
endif
ifneq ($(D_LATENCY),)
ARGS += --d-latency $(D_LATENCY)
endif
ifneq ($(I_INTERVAL),)
ARGS += --i-interval $(I_INTERVAL)
endif
ifneq ($(D_INTERVAL),)
ARGS += --d-interval $(D_INTERVAL)
endif
ifneq ($(STALL_SEED),)
ARGS += --stall-seed $(STALL_SEED)
endif
ifneq ($(STALL_MAX),)
ARGS += --stall-max $(STALL_MAX)
endif
ifneq ($(INPUT),)
ARGS += --input "$(INPUT)"
endif
ifneq ($(WIDTH),)
ARGS += --width $(WIDTH)
endif
ifneq ($(HEIGHT),)
ARGS += --height $(HEIGHT)
endif
ifneq ($(TRACE_SYMBOL),)
ARGS += --trace-symbol $(TRACE_SYMBOL)
endif
ifneq ($(SOURCE),)
ARGS += --source "$(SOURCE)"
endif
ifneq ($(RTL_DIR),)
ARGS += --rtl-dir "$(RTL_DIR)"
endif
ifeq ($(TRACE),1)
ARGS += --trace
endif
ifeq ($(WAVE),1)
ARGS += --wave
endif
ifeq ($(VALIDATION),1)
ARGS += --validation
endif
# Labs 09-10 (extensions). Unset by default: Labs 01-08 commands are unchanged.
ifneq ($(EXT),)
ARGS += --ext $(EXT)
endif
ifneq ($(XACC_LATENCY),)
ARGS += --xacc-latency $(XACC_LATENCY)
endif
LATENCIES ?= 1,2,4,8
# Labs 11-13 (RTL to gates; Synopsys tools on the lab server). Only the targets
# below read these variables.
DESIGN ?= dot4_mac
STIMULUS ?= random
ACTIVITY ?= saif
SYNTH_ARGS = --design $(DESIGN) $(if $(PERIOD),--period $(PERIOD)) $(foreach p,$(PARAM),--param $(p))
SYNTH_ARGS += $(if $(filter 1,$(GATE_CLOCK)),--gate-clock) $(if $(SYNTH_RTL),--rtl-dir "$(SYNTH_RTL)")
SYNTH_ARGS += $(foreach f,$(SRC),--src "$(f)")
LAB09_RTL ?= $(CURDIR)/student/lab09/rtl
LAB10_RTL ?= $(CURDIR)/student/lab10/rtl
.PHONY: help doctor build sw-sim hw-sim compare view register course site site-check course-test test test-smoke memory-test coremark export export-views camera visual images gallery serve camera-test visual-test validate viewer-test perf-test registration-test lab09-init lab10-init lab09-check lab10-check ext-test ext-compare ext-unit-test synth formal gatesim power synth-report eda-doctor synth-unit-test
help:
	@echo 'make doctor | sw-sim | hw-sim | compare | view | test | coremark | camera | visual | images | gallery | serve | export'
	@echo 'APP=01_arithmetic..05_functions, 06_camera, 07_denoise, 08_cartoon, 09_ball, 10_performance or coremark'
	@echo 'CAMERA_MODE=copy|grayscale|sobel|pipeline INPUT=frame.ppm WIDTH=80 HEIGHT=60'
	@echo 'TRACE=1 WAVE=1 RTL_DIR=/path/to/your/rtl ITERATIONS=1 VALIDATION=1'
	@echo 'PRESET=ant_j0(default)|ant_j1|btfnt_j0|btfnt_j1; MEMORY_ADAPTER=ii1(default)|frozen'
	@echo 'MEMORY=fast|latency2|latency3|stress; I_LATENCY/D_LATENCY, I_INTERVAL/D_INTERVAL, STALL_SEED/STALL_MAX'
	@echo 'test-smoke: original 17 cases; test: full application + memory protocol regression'
	@echo 'validate: reproducibility gates with source receipts; LAB_BUILD_DIR isolates candidate outputs'
	@echo 'CSR=1: optional software cycle/instret counters; COMMITS=1: full retired-instruction log; CLOCK_MHZ=100: assumed frequency'
	@echo 'course: step-by-step English exercises; register SOURCE=my_main.c NAME=my-sum TITLE="My sum": verify and add to My applications'
	@echo 'Labs 09-10: lab09-init | lab10-init [FORCE=1]; EXT=sw|xdot4|xacc; XACC_LATENCY=1..255; lab09-check | lab10-check; ext-compare [LATENCIES=1,2,4,8]'
	@echo 'Labs 11-13: eda-doctor | synth | formal | gatesim | power | synth-report; DESIGN=dot4_mac|dot4_mac_latch|dot4_mac_loop|cpu|lab09|lab10'
	@echo '  PERIOD=ns PARAM=PIPELINE=1 GATE_CLOCK=1 SRC=my.sv SYNTH_RTL=dir; formal: REF=file.sv NO_SVF=1; gatesim/power: STIMULUS=random|sparse|zero ACTIVITY=saif|vcd|vectorless TIME_BASED=1 TOGGLE_RATE=0.1'
doctor:
	$(PYTHON) lab.py doctor
build:
	$(PYTHON) lab.py build $(ARGS)
sw-sim:
	$(PYTHON) lab.py run --backend sw $(ARGS)
hw-sim:
	$(PYTHON) lab.py run --backend hw $(ARGS)
compare:
	$(PYTHON) lab.py run --backend both $(ARGS)
view:
	$(PYTHON) lab.py run --backend hw --trace $(ARGS)
register:
	$(PYTHON) lab.py register $(ARGS)
course:
	$(PYTHON) lab.py course
site:
	$(PYTHON) tools/build_site.py
site-check:
	$(PYTHON) tools/check_site.py
course-test:
	$(PYTHON) -m unittest discover -s tests -p 'test_course.py' -v
test:
	$(PYTHON) lab.py test $(ARGS)
test-smoke:
	$(PYTHON) lab.py test --suite smoke $(ARGS)
memory-test:
	$(PYTHON) tests/memory_protocol.py $(if $(RTL_DIR),--rtl-dir "$(RTL_DIR)")
coremark:
	$(PYTHON) lab.py run --backend both $(ARGS) --app coremark
export:
	$(PYTHON) lab.py export
export-views:
	$(PYTHON) lab.py export-views
camera:
	$(PYTHON) lab.py camera --trace $(ARGS)
visual:
	$(PYTHON) lab.py visual --trace $(ARGS)
images: camera visual
gallery:
	$(PYTHON) lab.py gallery $(ARGS)
serve:
	$(PYTHON) lab.py serve --port $(PORT)
camera-test:
	$(PYTHON) -m unittest discover -s tests -p test_camera_lab.py -v
visual-test:
	$(PYTHON) -m unittest discover -s tests -p test_visual_lab.py -v
viewer-test:
	$(PYTHON) -m unittest discover -s tests -p test_viewer_catalog.py -v
validate:
	$(PYTHON) verify.py $(if $(RTL_DIR),--rtl-dir "$(RTL_DIR)")
perf-test:
	$(PYTHON) -m unittest discover -s tests -p 'test_performance*.py' -v
	$(PYTHON) -m unittest discover -s tests -p 'test_student_workflow.py' -v
registration-test:
	$(PYTHON) -m unittest discover -s tests -p 'test_registration.py' -v
lab09-init:
	$(PYTHON) lab.py ext-init --lab 09 $(if $(filter 1,$(FORCE)),--force)
lab10-init:
	$(PYTHON) lab.py ext-init --lab 10 $(if $(filter 1,$(FORCE)),--force)
ext-test:
	$(PYTHON) lab.py ext-test $(ARGS)
lab09-check:
	$(PYTHON) lab.py ext-test --ext xdot4 --rtl-dir "$(LAB09_RTL)"
	$(PYTHON) lab.py test --suite smoke --rtl-dir "$(LAB09_RTL)"
lab10-check:
	$(PYTHON) lab.py ext-test --ext xacc --rtl-dir "$(LAB10_RTL)" $(if $(XACC_LATENCY),--xacc-latency $(XACC_LATENCY))
	$(PYTHON) lab.py test --suite smoke --rtl-dir "$(LAB10_RTL)"
ext-compare:
	$(PYTHON) lab.py ext-compare $(ARGS) --latencies $(LATENCIES) --lab09-rtl "$(LAB09_RTL)" --lab10-rtl "$(LAB10_RTL)"
ext-unit-test:
	$(PYTHON) -m unittest discover -s tests -p 'test_extensions.py' -v
eda-doctor:
	$(PYTHON) synth/flow.py doctor
synth:
	$(PYTHON) synth/flow.py synth $(SYNTH_ARGS)
formal:
	$(PYTHON) synth/flow.py formal $(SYNTH_ARGS) $(foreach f,$(REF),--ref "$(f)") $(if $(filter 1,$(NO_SVF)),--no-svf)
gatesim:
	$(PYTHON) synth/flow.py sim $(SYNTH_ARGS) --stimulus $(STIMULUS) $(if $(CYCLES),--cycles $(CYCLES))
power:
	$(PYTHON) synth/flow.py power $(SYNTH_ARGS) --activity $(ACTIVITY) --stimulus $(STIMULUS) $(if $(filter 1,$(TIME_BASED)),--time-based) $(if $(TOGGLE_RATE),--toggle-rate $(TOGGLE_RATE))
synth-report:
	$(PYTHON) synth/flow.py report
synth-unit-test:
	$(PYTHON) -m unittest discover -s tests -p 'test_synth_flow.py' -v
