// ============================================================================
//  Cache UVM Package — imports all verification components
// ============================================================================
package cache_uvm_pkg;

    import uvm_pkg::*;
    `include "uvm_macros.svh"

    `include "cache_seq_item.sv"
    `include "cpu_driver.sv"
    `include "cpu_monitor.sv"
    `include "cpu_agent.sv"
    `include "cache_scoreboard.sv"
    `include "cache_coverage.sv"
    `include "cache_env.sv"
    `include "cache_sequences.sv"
    `include "cache_tests.sv"

endpackage
