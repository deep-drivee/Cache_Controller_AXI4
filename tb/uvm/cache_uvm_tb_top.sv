`timescale 1ns/1ps
// ============================================================================
//  UVM Top-Level Testbench
//
//  Instantiates: DUT + AXI RAM Model + Interface + UVM test
//  Run with:  +UVM_TESTNAME=cache_directed_test
//             +UVM_TESTNAME=cache_random_test
//             +UVM_TESTNAME=cache_stress_test
//             +UVM_TESTNAME=cache_full_test
// ============================================================================
module cache_uvm_tb_top;

    import uvm_pkg::*;
    import cache_uvm_pkg::*;

    // ── Clock & Reset ──
    logic clk, rst_n;

    initial begin clk = 0; forever #5 clk = ~clk; end

    initial begin
        rst_n = 0;
        #25;
        rst_n = 1;
    end

    // ── Interface ──
    cache_if cpu_if (.clk(clk), .rst_n(rst_n));

    // ── AXI Bus Wires ──
    logic [31:0] AWADDR, WDATA, ARADDR, RDATA;
    logic [7:0]  AWLEN, ARLEN;
    logic [2:0]  AWSIZE, ARSIZE;
    logic [1:0]  AWBURST, ARBURST, BRESP, RRESP;
    logic [3:0]  WSTRB;
    logic        AWVALID, AWREADY, WLAST, WVALID, WREADY, BVALID, BREADY;
    logic        ARVALID, ARREADY, RLAST, RVALID, RREADY;

    // ── DUT ──
    cache_top u_dut (
        .clk       (clk),
        .rst_n     (rst_n),
        // CPU interface driven from cache_if
        .cpu_addr  (cpu_if.cpu_addr),
        .cpu_wdata (cpu_if.cpu_wdata),
        .cpu_rw    (cpu_if.cpu_rw),
        .cpu_valid (cpu_if.cpu_valid),
        .cpu_rdata (cpu_if.cpu_rdata),
        .cpu_ready (cpu_if.cpu_ready),
        // AXI interface
        .AWADDR(AWADDR), .AWLEN(AWLEN), .AWSIZE(AWSIZE), .AWBURST(AWBURST),
        .AWVALID(AWVALID), .AWREADY(AWREADY),
        .WDATA(WDATA), .WSTRB(WSTRB), .WLAST(WLAST), .WVALID(WVALID), .WREADY(WREADY),
        .BRESP(BRESP), .BVALID(BVALID), .BREADY(BREADY),
        .ARADDR(ARADDR), .ARLEN(ARLEN), .ARSIZE(ARSIZE), .ARBURST(ARBURST),
        .ARVALID(ARVALID), .ARREADY(ARREADY),
        .RDATA(RDATA), .RRESP(RRESP), .RLAST(RLAST), .RVALID(RVALID), .RREADY(RREADY)
    );

    // ── AXI Slave Memory Model ──
    axi_ram_model u_ram (
        .clk(clk), .rst_n(rst_n),
        .AWADDR(AWADDR), .AWLEN(AWLEN), .AWSIZE(AWSIZE), .AWBURST(AWBURST),
        .AWVALID(AWVALID), .AWREADY(AWREADY),
        .WDATA(WDATA), .WSTRB(WSTRB), .WLAST(WLAST), .WVALID(WVALID), .WREADY(WREADY),
        .BRESP(BRESP), .BVALID(BVALID), .BREADY(BREADY),
        .ARADDR(ARADDR), .ARLEN(ARLEN), .ARSIZE(ARSIZE), .ARBURST(ARBURST),
        .ARVALID(ARVALID), .ARREADY(ARREADY),
        .RDATA(RDATA), .RRESP(RRESP), .RLAST(RLAST), .RVALID(RVALID), .RREADY(RREADY)
    );

    // ── Pass interface to UVM via config_db ──
    initial begin
        uvm_config_db #(virtual cache_if)::set(null, "*", "vif", cpu_if);
    end

    // ── VCD Dump (optional — for waveform viewing) ──
    initial begin
        $dumpfile("cache_uvm_waves.vcd");
        $dumpvars(0, cache_uvm_tb_top);
    end

    // ── Launch UVM ──
    initial begin
        run_test();
    end

    // ── Safety timeout ──
    initial begin
        #10_000_000;
        `uvm_fatal("TIMEOUT", "Simulation timed out!")
    end

endmodule
