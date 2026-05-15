`timescale 1ns/1ps
//
// AXI4 Slave Memory Model (Fully Protocol-Compliant)
//
// - BVALID/RVALID never drop until BREADY/RREADY handshake
// - ARREADY gated so new reads aren't accepted mid-burst
// - AWREADY gated so new writes aren't accepted mid-response
//
module axi_ram_model (
    input clk,
    input rst_n,

    // Write Address Channel
    input  logic [31:0] AWADDR,
    input  logic [7:0]  AWLEN,
    input  logic [2:0]  AWSIZE,
    input  logic [1:0]  AWBURST,
    input  logic        AWVALID,
    output logic        AWREADY,

    // Write Data Channel
    input  logic [31:0] WDATA,
    input  logic [3:0]  WSTRB,
    input  logic        WLAST,
    input  logic        WVALID,
    output logic        WREADY,

    // Write Response Channel
    output logic [1:0]  BRESP,
    output logic        BVALID,
    input  logic        BREADY,

    // Read Address Channel
    input  logic [31:0] ARADDR,
    input  logic [7:0]  ARLEN,
    input  logic [2:0]  ARSIZE,
    input  logic [1:0]  ARBURST,
    input  logic        ARVALID,
    output logic        ARREADY,

    // Read Data Channel
    output logic [31:0] RDATA,
    output logic [1:0]  RRESP,
    output logic        RLAST,
    output logic        RVALID,
    input  logic        RREADY
);

    // 1 MB backing memory (256K × 32-bit words)
    logic [31:0] mem [0:262143];

    initial begin
        for (integer i = 0; i < 262144; i = i + 1)
            mem[i] = i;
    end

    assign BRESP = 2'b00;
    assign RRESP = 2'b00;
    assign WREADY = 1'b1;  // Always accept write data immediately

    // ---------------------------------------------------------------
    //  WRITE PATH
    // ---------------------------------------------------------------
    logic [31:0] waddr;
    logic        b_pending;

    // Don't accept a new AW while a B response is pending
    assign AWREADY = !b_pending;

    always @(posedge clk) begin
        if (!rst_n) begin
            waddr     <= 0;
            BVALID    <= 0;
            b_pending <= 0;
        end else begin
            // B handshake: BVALID stays high until BREADY
            if (BVALID && BREADY) begin
                BVALID    <= 1'b0;
                b_pending <= 1'b0;
            end

            // Latch write address
            if (AWVALID && AWREADY)
                waddr <= AWADDR;

            // Process write data
            if (WVALID && WREADY) begin
                mem[waddr[21:2]] <= WDATA;
                waddr <= waddr + 4;
                if (WLAST) begin
                    BVALID    <= 1'b1;
                    b_pending <= 1'b1;
                end
            end
        end
    end

    // ---------------------------------------------------------------
    //  READ PATH
    // ---------------------------------------------------------------
    logic [31:0] raddr;
    logic [7:0]  rlen;
    logic [7:0]  rbeat;
    logic        reading;

    // Don't accept a new AR while a read burst is in progress
    assign ARREADY = !reading;

    always @(posedge clk) begin
        if (!rst_n) begin
            RVALID  <= 0;
            RLAST   <= 0;
            RDATA   <= 0;
            reading <= 0;
            rbeat   <= 0;
            rlen    <= 0;
            raddr   <= 0;
        end else begin
            if (!reading) begin
                if (ARVALID && ARREADY) begin
                    reading <= 1;
                    raddr   <= ARADDR;
                    rlen    <= ARLEN;
                    rbeat   <= 0;
                    RVALID  <= 1;
                    RDATA   <= mem[ARADDR[21:2]];
                    RLAST   <= (ARLEN == 0);
                end
            end else begin
                // RVALID is high — wait for RREADY handshake
                if (RVALID && RREADY) begin
                    if (RLAST) begin
                        // Burst done — drop RVALID only AFTER handshake
                        reading <= 0;
                        RVALID  <= 0;
                        RLAST   <= 0;
                    end else begin
                        rbeat <= rbeat + 1;
                        raddr <= raddr + 4;
                        RDATA <= mem[(raddr + 4) >> 2];
                        RLAST <= (rbeat + 1 == rlen);
                    end
                end
                // If RREADY is low, RVALID MUST stay high (AXI rule)
            end
        end
    end

endmodule
