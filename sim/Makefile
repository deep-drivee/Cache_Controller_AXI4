# ==============================================================
# Makefile for Cache Controller AXI4
# Supports: VCS, Questa (vsim), Icarus Verilog (iverilog)
# ==============================================================

# -- Source Files --
PKG_SRC   = ../rtl/cache_pkg.sv

RTL_SRC   = ../rtl/sram_array.sv \
            ../rtl/cache_fsm.sv \
            ../rtl/axi_master.sv \
            ../rtl/cache_top.sv

TB_SRC    = ../tb/axi_ram_model.sv \
            ../tb/axi_protocol_checker.sv \
            ../tb/coverage_monitor.sv \
            ../tb/cache_tb.sv

ALL_SRC   = $(PKG_SRC) $(RTL_SRC) $(TB_SRC)

# -- Default target --
.PHONY: all clean vcs questa iverilog uvm uvm_directed uvm_random uvm_stress uvm_cov cov_full cov_report

all: iverilog

# ==============================================================
# Icarus Verilog (quick local simulation)
# ==============================================================
iverilog: $(ALL_SRC)
	@echo "=== Compiling with Icarus Verilog ==="
	iverilog -g2012 -I ../rtl -o cache_sim.vvp $(ALL_SRC)
	@echo "=== Running simulation ==="
	vvp cache_sim.vvp

# ==============================================================
# VCS Simulation (primary — college server)
# ==============================================================
vcs: $(ALL_SRC)
	@echo "=== Compiling with VCS ==="
	vcs -full64 -sverilog -timescale=1ns/1ps -debug_access+all \
	    +incdir+../rtl \
	    $(ALL_SRC) -o simv
	@echo "=== Running simulation ==="
	./simv -no_save

vcs_gui: $(ALL_SRC)
	vcs -full64 -sverilog -timescale=1ns/1ps -debug_access+all \
	    +incdir+../rtl \
	    $(ALL_SRC) -o simv
	./simv -gui -no_save

# ==============================================================
# Questa Simulation
# ==============================================================
WORK_DIR = work

questa: $(ALL_SRC)
	@echo "=== Compiling with Questa ==="
	vlib $(WORK_DIR)
	vlog -work $(WORK_DIR) -sv +incdir+../rtl $(ALL_SRC)
	@echo "=== Running simulation ==="
	vsim -work $(WORK_DIR) -c -do "run -all; quit" cache_tb

questa_gui: $(ALL_SRC)
	vlib $(WORK_DIR)
	vlog -work $(WORK_DIR) -sv +incdir+../rtl $(ALL_SRC)
	vsim -work $(WORK_DIR) -do "add wave -recursive *; run -all" cache_tb

# ==============================================================
# UVM Testbench (VCS)
# ==============================================================
UVM_SRC   = ../tb/uvm/cache_if.sv \
            ../tb/uvm/cache_uvm_pkg.sv \
            ../tb/uvm/cache_uvm_tb_top.sv

UVM_ALL   = $(PKG_SRC) $(RTL_SRC) ../tb/axi_ram_model.sv $(UVM_SRC)

# Common VCS UVM compile flags
VCS_UVM   = vcs -full64 -sverilog -timescale=1ns/1ps -debug_access+all \
            -ntb_opts uvm-1.2 +incdir+../rtl +incdir+../tb/uvm

# UVM full regression (directed + random + stress)
uvm: $(UVM_ALL)
	@echo "=== Compiling UVM Testbench ==="
	$(VCS_UVM) $(UVM_ALL) -o simv_uvm
	@echo "=== Running UVM Full Regression ==="
	./simv_uvm -no_save +UVM_TESTNAME=cache_full_test +UVM_VERBOSITY=UVM_MEDIUM

# UVM directed test only
uvm_directed: $(UVM_ALL)
	@echo "=== Compiling UVM Testbench ==="
	$(VCS_UVM) $(UVM_ALL) -o simv_uvm
	@echo "=== Running Directed Test ==="
	./simv_uvm -no_save +UVM_TESTNAME=cache_directed_test +UVM_VERBOSITY=UVM_MEDIUM

# UVM random test (1000 constrained-random ops)
uvm_random: $(UVM_ALL)
	@echo "=== Compiling UVM Testbench ==="
	$(VCS_UVM) $(UVM_ALL) -o simv_uvm
	@echo "=== Running Random Test ==="
	./simv_uvm -no_save +UVM_TESTNAME=cache_random_test +UVM_VERBOSITY=UVM_MEDIUM

# UVM stress test (500 eviction-heavy ops)
uvm_stress: $(UVM_ALL)
	@echo "=== Compiling UVM Testbench ==="
	$(VCS_UVM) $(UVM_ALL) -o simv_uvm
	@echo "=== Running Stress Test ==="
	./simv_uvm -no_save +UVM_TESTNAME=cache_stress_test +UVM_VERBOSITY=UVM_MEDIUM

# ==============================================================
# Coverage Analysis (VCS + UVM)
# ==============================================================
# Coverage metrics: line, condition, FSM, toggle, branch
CM_FLAGS  = -cm line+cond+fsm+tgl+branch

# Single coverage run (full regression)
uvm_cov: $(UVM_ALL)
	@echo "=== Compiling with Coverage ==="
	$(VCS_UVM) $(CM_FLAGS) $(UVM_ALL) -o simv_cov
	@echo "=== Running Coverage — Full Regression ==="
	./simv_cov -no_save $(CM_FLAGS) -cm_name cov_full \
	    +UVM_TESTNAME=cache_full_test +UVM_VERBOSITY=UVM_LOW
	@echo "=== Generating Report ==="
	urg -dir simv_cov.vdb -report cov_report -format both
	@echo "=== Report at: cov_report/dashboard.html ==="

# Run all tests individually and merge coverage
cov_full: $(UVM_ALL)
	@echo "=== Compiling with Coverage ==="
	$(VCS_UVM) $(CM_FLAGS) $(UVM_ALL) -o simv_cov
	@echo "=== Run 1: Directed test ==="
	./simv_cov -no_save $(CM_FLAGS) -cm_name cov_directed \
	    +UVM_TESTNAME=cache_directed_test +UVM_VERBOSITY=UVM_LOW
	@echo "=== Run 2: Random test (1000 ops) ==="
	./simv_cov -no_save $(CM_FLAGS) -cm_name cov_random \
	    +UVM_TESTNAME=cache_random_test +UVM_VERBOSITY=UVM_LOW
	@echo "=== Run 3: Stress test (500 eviction-heavy ops) ==="
	./simv_cov -no_save $(CM_FLAGS) -cm_name cov_stress \
	    +UVM_TESTNAME=cache_stress_test +UVM_VERBOSITY=UVM_LOW
	@echo "=== Run 4: Full regression ==="
	./simv_cov -no_save $(CM_FLAGS) -cm_name cov_regression \
	    +UVM_TESTNAME=cache_full_test +UVM_VERBOSITY=UVM_LOW
	@echo "=== Generating Merged Report ==="
	urg -dir simv_cov.vdb -report cov_report -format both
	@echo "=== Merged report at: cov_report/dashboard.html ==="

# Generate report from existing coverage data
cov_report:
	urg -dir simv_cov.vdb -report cov_report -format both
	@echo "=== Report at: cov_report/dashboard.html ==="

# ==============================================================
# Clean
# ==============================================================
clean:
	rm -rf $(WORK_DIR) simv simv_uvm simv_cov csrc
	rm -rf simv.daidir simv_uvm.daidir simv_cov.daidir
	rm -rf cache_sim.vvp cache_waves.vcd cache_uvm_waves.vcd
	rm -rf transcript vsim.wlf ucli.key DVEfiles inter.vpd
	rm -rf simv_cov.vdb cov_report urgReport
	rm -rf sim_*.log compile.log
