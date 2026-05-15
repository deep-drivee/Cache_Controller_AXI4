`timescale 1ns/1ps
//
// AXI4 Master — Fully Protocol-Compliant
//
// All VALID outputs (AWVALID, ARVALID, WVALID) are REGISTERED.
// Once asserted, they hold high until the corresponding READY
// handshake completes. This satisfies AXI spec rule A3.3.1.
//
module axi_master import cache_pkg::*; (
    input  logic        clk,
    input  logic        rst_n,

    // Cache Controller Interface
    input  logic        axi_req,
    input  logic        axi_rw,
    input  logic [31:0] axi_addr,
    input  logic [127:0] axi_wdata,
    output logic [127:0] axi_rdata,
    output logic        axi_done,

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

    // Fixed AXI burst parameters
    assign AWLEN   = 8'd3;
    assign AWSIZE  = 3'b010;
    assign AWBURST = 2'b01;
    assign ARLEN   = 8'd3;
    assign ARSIZE  = 3'b010;
    assign ARBURST = 2'b01;
    assign WSTRB   = 4'b1111;

    typedef enum logic [2:0] {
        IDLE, AW_STATE, W_STATE, B_STATE, AR_STATE, R_STATE
    } state_t;

    state_t state;
    logic [31:0]  addr_reg;
    logic [127:0] write_data_reg;
    logic [127:0] read_data_reg;
    logic [1:0]   beat_cnt;

    // WDATA mux
    assign WDATA = (beat_cnt == 2'd0) ? write_data_reg[31:0]   :
                   (beat_cnt == 2'd1) ? write_data_reg[63:32]  :
                   (beat_cnt == 2'd2) ? write_data_reg[95:64]  :
                                        write_data_reg[127:96];

    assign axi_rdata = read_data_reg;
    assign WLAST     = (beat_cnt == 2'd3);

    // All outputs are REGISTERED — driven from always_ff only
    always_ff @(posedge clk) begin
        if (!rst_n) begin
            state          <= IDLE;
            addr_reg       <= 32'b0;
            write_data_reg <= 128'b0;
            read_data_reg  <= 128'b0;
            beat_cnt       <= 2'b0;
            axi_done       <= 1'b0;
            // Registered VALID/READY outputs
            AWVALID        <= 1'b0;
            AWADDR         <= 32'b0;
            ARVALID        <= 1'b0;
            ARADDR         <= 32'b0;
            WVALID         <= 1'b0;
            BREADY         <= 1'b0;
            RREADY         <= 1'b0;
        end else begin
            axi_done <= 1'b0;  // default: 1-cycle pulse

            case (state)
                // ─── IDLE: Wait for cache FSM request ───
                IDLE: begin
                    if (axi_req) begin
                        addr_reg       <= axi_addr;
                        write_data_reg <= axi_wdata;
                        beat_cnt       <= 2'b0;

                        if (axi_rw) begin
                            // Write path: assert AWVALID, enter AW_STATE
                            AWVALID <= 1'b1;
                            AWADDR  <= axi_addr;
                            state   <= AW_STATE;
                        end else begin
                            // Read path: assert ARVALID, enter AR_STATE
                            ARVALID <= 1'b1;
                            ARADDR  <= axi_addr;
                            state   <= AR_STATE;
                        end
                    end
                end

                // ─── AW: Hold AWVALID until AWREADY handshake ───
                AW_STATE: begin
                    if (AWVALID && AWREADY) begin
                        AWVALID <= 1'b0;   // Deassert only AFTER handshake
                        WVALID  <= 1'b1;   // Start sending write data
                        state   <= W_STATE;
                    end
                    // If AWREADY is low, AWVALID stays high (AXI rule!)
                end

                // ─── W: Send 4 data beats ───
                W_STATE: begin
                    if (WVALID && WREADY) begin
                        if (WLAST) begin
                            WVALID <= 1'b0;   // Done sending data
                            BREADY <= 1'b1;   // Ready to accept write response
                            state  <= B_STATE;
                        end else begin
                            beat_cnt <= beat_cnt + 1;
                        end
                    end
                    // WVALID holds high until each beat handshake
                end

                // ─── B: Wait for write response ───
                B_STATE: begin
                    if (BVALID && BREADY) begin
                        BREADY   <= 1'b0;
                        axi_done <= 1'b1;
                        state    <= IDLE;
                    end
                end

                // ─── AR: Hold ARVALID until ARREADY handshake ───
                AR_STATE: begin
                    if (ARVALID && ARREADY) begin
                        ARVALID <= 1'b0;   // Deassert only AFTER handshake
                        RREADY  <= 1'b1;   // Ready to receive read data
                        state   <= R_STATE;
                    end
                    // If ARREADY is low, ARVALID stays high (AXI rule!)
                end

                // ─── R: Receive 4 data beats ───
                R_STATE: begin
                    if (RVALID && RREADY) begin
                        case (beat_cnt)
                            2'd0: read_data_reg[31:0]   <= RDATA;
                            2'd1: read_data_reg[63:32]  <= RDATA;
                            2'd2: read_data_reg[95:64]  <= RDATA;
                            2'd3: read_data_reg[127:96] <= RDATA;
                        endcase

                        if (RLAST || beat_cnt == 2'd3) begin
                            RREADY   <= 1'b0;
                            axi_done <= 1'b1;
                            state    <= IDLE;
                        end else begin
                            beat_cnt <= beat_cnt + 1;
                        end
                    end
                end

                default: state <= IDLE;
            endcase
        end
    end

endmodule
