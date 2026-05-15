`timescale 1ns/1ps
//
// AXI4 Protocol Checker (procedural — iverilog compatible)
//
// Checks the AXI4 handshake rule: once VALID is asserted,
// it MUST NOT be deasserted until the corresponding READY
// is sampled HIGH on a rising clock edge (handshake complete).
//
// A violation is: VALID was HIGH, READY was LOW, and on the
// next cycle VALID drops to LOW — meaning the initiator gave up.
//
module axi_protocol_checker (
    input logic clk,
    input logic rst_n,

    // Write Address Channel
    input logic [7:0]  AWLEN,
    input logic AWVALID,
    input logic AWREADY,
    // Write Data Channel
    input logic WVALID,
    input logic WREADY,
    input logic WLAST,
    // Write Response Channel
    input logic BVALID,
    input logic BREADY,
    // Read Address Channel
    input logic [7:0]  ARLEN,
    input logic ARVALID,
    input logic ARREADY,
    // Read Data Channel
    input logic RVALID,
    input logic RREADY,
    input logic RLAST
);

    integer violation_count = 0;

    // Delayed versions for edge detection
    logic awv_d, arv_d, wv_d, bv_d, rv_d;
    logic awr_d, arr_d, wr_d, br_d, rr_d;

    always @(posedge clk) begin
        if (!rst_n) begin
            awv_d <= 0; arv_d <= 0; wv_d <= 0; bv_d <= 0; rv_d <= 0;
            awr_d <= 0; arr_d <= 0; wr_d <= 0; br_d <= 0; rr_d <= 0;
        end else begin
            // Sample previous cycle state
            awv_d <= AWVALID; awr_d <= AWREADY;
            arv_d <= ARVALID; arr_d <= ARREADY;
            wv_d  <= WVALID;  wr_d  <= WREADY;
            bv_d  <= BVALID;  br_d  <= BREADY;
            rv_d  <= RVALID;  rr_d  <= RREADY;

            // ---- RULE: VALID was HIGH, READY was LOW, now VALID dropped ----
            // This means the initiator retracted its request — an AXI violation.

            // AW channel (Master drives VALID)
            if (awv_d && !awr_d && !AWVALID) begin
                $display("[AXI VIOLATION @ %0t] AWVALID dropped before AWREADY handshake!", $time);
                violation_count = violation_count + 1;
            end

            // AR channel (Master drives VALID)
            if (arv_d && !arr_d && !ARVALID) begin
                $display("[AXI VIOLATION @ %0t] ARVALID dropped before ARREADY handshake!", $time);
                violation_count = violation_count + 1;
            end

            // W channel (Master drives VALID)
            if (wv_d && !wr_d && !WVALID) begin
                $display("[AXI VIOLATION @ %0t] WVALID dropped before WREADY handshake!", $time);
                violation_count = violation_count + 1;
            end

            // B channel (Slave drives VALID)
            if (bv_d && !br_d && !BVALID) begin
                $display("[AXI VIOLATION @ %0t] BVALID dropped before BREADY handshake!", $time);
                violation_count = violation_count + 1;
            end

            // R channel (Slave drives VALID)
            if (rv_d && !rr_d && !RVALID) begin
                $display("[AXI VIOLATION @ %0t] RVALID dropped before RREADY handshake!", $time);
                violation_count = violation_count + 1;
            end
        end
    end

    // ---------------------------------------------------------------
    //  Burst length tracking
    // ---------------------------------------------------------------
    logic        in_write_burst;
    logic [7:0]  w_beat_expected;
    logic [7:0]  w_beat_count;

    always @(posedge clk) begin
        if (!rst_n) begin
            in_write_burst  <= 0;
            w_beat_expected <= 0;
            w_beat_count    <= 0;
        end else begin
            if (AWVALID && AWREADY) begin
                in_write_burst  <= 1;
                w_beat_expected <= AWLEN + 1;
                w_beat_count    <= 0;
            end
            if (in_write_burst && WVALID && WREADY) begin
                w_beat_count <= w_beat_count + 1;
                if (WLAST) begin
                    if (w_beat_count + 1 != w_beat_expected) begin
                        $display("[AXI VIOLATION @ %0t] W burst length mismatch! Expected %0d beats, got %0d",
                                 $time, w_beat_expected, w_beat_count + 1);
                        violation_count = violation_count + 1;
                    end
                    in_write_burst <= 0;
                end
            end
        end
    end

    logic       in_read_burst;
    logic [7:0] r_beat_expected;
    logic [7:0] r_beat_count;

    always @(posedge clk) begin
        if (!rst_n) begin
            in_read_burst   <= 0;
            r_beat_expected <= 0;
            r_beat_count    <= 0;
        end else begin
            if (ARVALID && ARREADY) begin
                in_read_burst   <= 1;
                r_beat_expected <= ARLEN + 1;
                r_beat_count    <= 0;
            end
            if (in_read_burst && RVALID && RREADY) begin
                r_beat_count <= r_beat_count + 1;
                if (RLAST) begin
                    if (r_beat_count + 1 != r_beat_expected) begin
                        $display("[AXI VIOLATION @ %0t] R burst length mismatch! Expected %0d beats, got %0d",
                                 $time, r_beat_expected, r_beat_count + 1);
                        violation_count = violation_count + 1;
                    end
                    in_read_burst <= 0;
                end
            end
        end
    end

    // ---------------------------------------------------------------
    //  Summary — call from testbench at end of simulation
    // ---------------------------------------------------------------
    task report;
        $display("========================================");
        if (violation_count == 0)
            $display(" AXI PROTOCOL CHECK: ALL RULES PASSED");
        else
            $display(" AXI PROTOCOL CHECK: %0d VIOLATION(S)!", violation_count);
        $display("========================================");
    endtask

endmodule
