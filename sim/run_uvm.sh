# VCS Compile & Run Script for Cache Controller UVM Testbench
# Usage:
#   source run_uvm.sh                        # runs full test by default
#   source run_uvm.sh cache_directed_test    # runs directed test only
#   source run_uvm.sh cache_random_test      # runs random test
#   source run_uvm.sh cache_stress_test      # runs stress test
#   source run_uvm.sh cache_full_test        # runs all 3 sequences

# Default test
TEST_NAME=${1:-cache_full_test}

echo "══════════════════════════════════════════════"
echo "  Compiling with VCS..."
echo "══════════════════════════════════════════════"

vcs -full64 -sverilog -ntb_opts uvm-1.2 \
    -timescale=1ns/1ps \
    +incdir+../rtl \
    +incdir+../tb/uvm \
    -f ../sim/uvm_filelist.f \
    -cm line+cond+fsm+tgl+branch \
    -debug_access+all \
    -o simv \
    2>&1 | tee compile.log

if [ $? -ne 0 ]; then
    echo "COMPILATION FAILED — check compile.log"
    exit 1
fi

echo ""
echo "══════════════════════════════════════════════"
echo "  Running test: $TEST_NAME"
echo "══════════════════════════════════════════════"

./simv +UVM_TESTNAME=$TEST_NAME \
       +UVM_VERBOSITY=UVM_MEDIUM \
       -cm line+cond+fsm+tgl+branch \
       2>&1 | tee sim_${TEST_NAME}.log

echo ""
echo "══════════════════════════════════════════════"
echo "  Generating coverage report..."
echo "══════════════════════════════════════════════"

urg -dir simv.vdb -report cover_report -format both

echo ""
echo "  Done! Coverage report at: cover_report/"
echo "  Waveforms at: cache_uvm_waves.vcd"
echo "  Sim log at: sim_${TEST_NAME}.log"
