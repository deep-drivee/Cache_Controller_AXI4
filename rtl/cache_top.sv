`timescale 1ns/1ps

module cache_top import cache_pkg::*; (
    input  logic clk,
    input  logic rst_n,

    // CPU Interface (flat signals)
    input  logic [31:0] cpu_addr,
    input  logic [31:0] cpu_wdata,
    input  logic        cpu_rw,
    input  logic        cpu_valid,
    output logic [31:0] cpu_rdata,
    output logic        cpu_ready,

    // AXI4 Master Interface
    output logic [31:0] AWADDR,
    output logic [7:0]  AWLEN,
    output logic [2:0]  AWSIZE,
    output logic [1:0]  AWBURST,
    output logic        AWVALID,
    input  logic        AWREADY,

    output logic [31:0] WDATA,
    output logic [3:0]  WSTRB,
    output logic        WLAST,
    output logic        WVALID,
    input  logic        WREADY,

    input  logic [1:0]  BRESP,
    input  logic        BVALID,
    output logic        BREADY,

    output logic [31:0] ARADDR,
    output logic [7:0]  ARLEN,
    output logic [2:0]  ARSIZE,
    output logic [1:0]  ARBURST,
    output logic        ARVALID,
    input  logic        ARREADY,

    input  logic [31:0] RDATA,
    input  logic [1:0]  RRESP,
    input  logic        RLAST,
    input  logic        RVALID,
    output logic        RREADY
);

    // ---- Internal Interconnects ----

    // FSM ↔ SRAM
    logic                    sram_ren;
    logic                    sram_wen;
    logic [INDEX_W-1:0]      sram_index;
    logic [TAG_W-1:0]        sram_wtag;
    logic [CACHE_LINE_W-1:0] sram_wdata;
    logic                    sram_wdirty;
    logic                    sram_wvalid;
    logic [TAG_W-1:0]        sram_rtag;
    logic [CACHE_LINE_W-1:0] sram_rdata;
    logic                    sram_rdirty;
    logic                    sram_rvalid;

    // FSM ↔ AXI Master
    logic        axi_req;
    logic        axi_rw;
    logic [31:0] axi_addr;
    logic [127:0] axi_wdata_int;
    logic [127:0] axi_rdata_int;
    logic        axi_done;

    // ---- Sub-module Instances ----

    sram_array u_sram_array (
        .clk     (clk),
        .rst_n   (rst_n),
        .ren     (sram_ren),
        .wen     (sram_wen),
        .index   (sram_index),
        .wtag    (sram_wtag),
        .wdata   (sram_wdata),
        .wdirty  (sram_wdirty),
        .wvalid  (sram_wvalid),
        .rtag    (sram_rtag),
        .rdata   (sram_rdata),
        .rdirty  (sram_rdirty),
        .rvalid  (sram_rvalid)
    );

    cache_fsm u_cache_fsm (
        .clk         (clk),
        .rst_n       (rst_n),
        // CPU (flat)
        .cpu_addr    (cpu_addr),
        .cpu_wdata   (cpu_wdata),
        .cpu_rw      (cpu_rw),
        .cpu_valid   (cpu_valid),
        .cpu_rdata   (cpu_rdata),
        .cpu_ready   (cpu_ready),
        // SRAM
        .sram_ren    (sram_ren),
        .sram_wen    (sram_wen),
        .sram_index  (sram_index),
        .sram_wtag   (sram_wtag),
        .sram_wdata  (sram_wdata),
        .sram_wdirty (sram_wdirty),
        .sram_wvalid (sram_wvalid),
        .sram_rtag   (sram_rtag),
        .sram_rdata  (sram_rdata),
        .sram_rdirty (sram_rdirty),
        .sram_rvalid (sram_rvalid),
        // AXI control
        .axi_req     (axi_req),
        .axi_rw      (axi_rw),
        .axi_addr    (axi_addr),
        .axi_wdata   (axi_wdata_int),
        .axi_rdata   (axi_rdata_int),
        .axi_done    (axi_done)
    );

    axi_master u_axi_master (
        .clk       (clk),
        .rst_n     (rst_n),
        .axi_req   (axi_req),
        .axi_rw    (axi_rw),
        .axi_addr  (axi_addr),
        .axi_wdata (axi_wdata_int),
        .axi_rdata (axi_rdata_int),
        .axi_done  (axi_done),
        // AXI bus
        .AWADDR    (AWADDR),  .AWLEN  (AWLEN),  .AWSIZE (AWSIZE),
        .AWBURST   (AWBURST), .AWVALID(AWVALID), .AWREADY(AWREADY),
        .WDATA     (WDATA),   .WSTRB  (WSTRB),  .WLAST  (WLAST),
        .WVALID    (WVALID),  .WREADY (WREADY),
        .BRESP     (BRESP),   .BVALID (BVALID), .BREADY (BREADY),
        .ARADDR    (ARADDR),  .ARLEN  (ARLEN),  .ARSIZE (ARSIZE),
        .ARBURST   (ARBURST), .ARVALID(ARVALID), .ARREADY(ARREADY),
        .RDATA     (RDATA),   .RRESP  (RRESP),  .RLAST  (RLAST),
        .RVALID    (RVALID),  .RREADY (RREADY)
    );

endmodule
