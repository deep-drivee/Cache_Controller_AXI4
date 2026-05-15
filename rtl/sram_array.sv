`timescale 1ns/1ps

module sram_array import cache_pkg::*; (
    input  logic                    clk,
    input  logic                    rst_n,
    
    input  logic                    ren,
    input  logic                    wen,
    input  logic [INDEX_W-1:0]      index,
    
    // Write ports
    input  logic [TAG_W-1:0]        wtag,
    input  logic [CACHE_LINE_W-1:0] wdata,
    input  logic                    wdirty,
    input  logic                    wvalid,
    
    // Read ports
    output logic [TAG_W-1:0]        rtag,
    output logic [CACHE_LINE_W-1:0] rdata,
    output logic                    rdirty,
    output logic                    rvalid
);

    // We split into separate arrays to allow synthesis tools to map them
    // easily to FPGA Block RAMs or distributed RAMs.
    logic [CACHE_LINE_W-1:0] data_ram  [NUM_LINES];
    logic [TAG_W-1:0]        tag_ram   [NUM_LINES];
    logic                    valid_ram [NUM_LINES];
    logic                    dirty_ram [NUM_LINES];

    // Synchronous memory operations (1-cycle read latency)
    always_ff @(posedge clk) begin
        if (!rst_n) begin
            // In a real ASIC/FPGA, we only critically need to reset valid bits
            for (int i = 0; i < NUM_LINES; i++) begin
                valid_ram[i] <= 1'b0;
                dirty_ram[i] <= 1'b0;
            end
        end else begin
            if (wen) begin
                data_ram[index]  <= wdata;
                tag_ram[index]   <= wtag;
                valid_ram[index] <= wvalid;
                dirty_ram[index] <= wdirty;
            end
            
            if (ren) begin
                rdata  <= data_ram[index];
                rtag   <= tag_ram[index];
                rvalid <= valid_ram[index];
                rdirty <= dirty_ram[index];
            end
        end
    end

endmodule
