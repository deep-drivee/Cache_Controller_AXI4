`timescale 1ns/1ps

module cache_fsm import cache_pkg::*; (
    input  logic clk,
    input  logic rst_n,

    // CPU Interface (flattened for iverilog compatibility)
    input  logic [31:0] cpu_addr,
    input  logic [31:0] cpu_wdata,
    input  logic        cpu_rw,
    input  logic        cpu_valid,
    output logic [31:0] cpu_rdata,
    output logic        cpu_ready,

    // SRAM Interface
    output logic                    sram_ren,
    output logic                    sram_wen,
    output logic [INDEX_W-1:0]      sram_index,
    output logic [TAG_W-1:0]        sram_wtag,
    output logic [CACHE_LINE_W-1:0] sram_wdata,
    output logic                    sram_wdirty,
    output logic                    sram_wvalid,
    input  logic [TAG_W-1:0]        sram_rtag,
    input  logic [CACHE_LINE_W-1:0] sram_rdata,
    input  logic                    sram_rdirty,
    input  logic                    sram_rvalid,

    // AXI Master Interface (axi_done is now a registered pulse)
    output logic        axi_req,
    output logic        axi_rw,
    output logic [31:0] axi_addr,
    output logic [127:0] axi_wdata,
    input  logic [127:0] axi_rdata,
    input  logic        axi_done
);

    typedef enum logic [2:0] {
        IDLE,
        COMPARE_TAG,
        WRITE_BACK,
        WB_WAIT,
        ALLOCATE,
        ALLOC_WAIT,
        RETRY
    } fsm_state_t;

    fsm_state_t state, next_state;

    // Address field extraction
    logic [TAG_W-1:0]    curr_tag;
    logic [INDEX_W-1:0]  curr_index;
    logic [1:0]          word_idx;

    assign curr_tag   = cpu_addr[31:12];
    assign curr_index = cpu_addr[11:4];
    assign word_idx   = cpu_addr[3:2];

    // Write-data demux
    logic [127:0] modified_cache_line;
    always @* begin
        modified_cache_line = sram_rdata;
        case (word_idx)
            2'd0: modified_cache_line[31:0]   = cpu_wdata;
            2'd1: modified_cache_line[63:32]  = cpu_wdata;
            2'd2: modified_cache_line[95:64]  = cpu_wdata;
            2'd3: modified_cache_line[127:96] = cpu_wdata;
        endcase
    end

    always_ff @(posedge clk) begin
        if (!rst_n)
            state <= IDLE;
        else
            state <= next_state;
    end

    always @* begin
        // Defaults
        next_state  = state;
        cpu_ready   = 1'b0;
        cpu_rdata   = 32'b0;

        sram_ren    = 1'b0;
        sram_wen    = 1'b0;
        sram_index  = curr_index;
        sram_wtag   = curr_tag;
        sram_wdata  = 128'b0;
        sram_wdirty = 1'b0;
        sram_wvalid = 1'b0;

        axi_req     = 1'b0;
        axi_rw      = 1'b0;
        axi_addr    = 32'b0;
        axi_wdata   = 128'b0;

        // Read-data mux
        case (word_idx)
            2'd0: cpu_rdata = sram_rdata[31:0];
            2'd1: cpu_rdata = sram_rdata[63:32];
            2'd2: cpu_rdata = sram_rdata[95:64];
            2'd3: cpu_rdata = sram_rdata[127:96];
        endcase

        case (state)
            IDLE: begin
                if (cpu_valid) begin
                    sram_ren   = 1'b1;
                    next_state = COMPARE_TAG;
                end
            end

            COMPARE_TAG: begin
                if (sram_rvalid && (sram_rtag == curr_tag)) begin
                    // ---- Cache HIT ----
                    cpu_ready = 1'b1;
                    if (cpu_rw) begin
                        sram_wen    = 1'b1;
                        sram_wdata  = modified_cache_line;
                        sram_wdirty = 1'b1;
                        sram_wvalid = 1'b1;
                    end
                    next_state = IDLE;
                end else begin
                    // ---- Cache MISS ----
                    if (sram_rvalid && sram_rdirty)
                        next_state = WRITE_BACK;
                    else
                        next_state = ALLOCATE;
                end
            end

            // Issue AXI write burst for dirty eviction (1-cycle request pulse)
            WRITE_BACK: begin
                axi_req   = 1'b1;
                axi_rw    = 1'b1;
                axi_addr  = {sram_rtag, curr_index, 4'b0000};
                axi_wdata = sram_rdata;
                next_state = WB_WAIT;
            end

            // Wait for AXI master to finish the write-back
            WB_WAIT: begin
                if (axi_done)
                    next_state = ALLOCATE;
            end

            // Issue AXI read burst to fetch the new cache line (1-cycle request pulse)
            ALLOCATE: begin
                axi_req  = 1'b1;
                axi_rw   = 1'b0;
                axi_addr = {curr_tag, curr_index, 4'b0000};
                next_state = ALLOC_WAIT;
            end

            // Wait for AXI master to finish the read allocation
            ALLOC_WAIT: begin
                if (axi_done) begin
                    sram_wen    = 1'b1;
                    sram_wdata  = axi_rdata;
                    sram_wdirty = 1'b0;
                    sram_wvalid = 1'b1;
                    sram_wtag   = curr_tag;
                    next_state  = RETRY;
                end
            end

            // Dead cycle — SRAM needs 1 clock to register the write before we can read it back
            RETRY: begin
                sram_ren   = 1'b1;
                next_state = COMPARE_TAG;
            end

            default: next_state = IDLE;
        endcase
    end

endmodule
