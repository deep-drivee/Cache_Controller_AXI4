// ============================================================================
//  Cache Interface — connects UVM agents to DUT
// ============================================================================
interface cache_if (input logic clk, input logic rst_n);

    logic [31:0] cpu_addr;
    logic [31:0] cpu_wdata;
    logic        cpu_rw;
    logic        cpu_valid;
    logic [31:0] cpu_rdata;
    logic        cpu_ready;

endinterface
