// ============================================================================
//  Cache Sequences — stimulus patterns
// ============================================================================

// ─────────────────────────────────────────────────────────────────────────────
//  Directed Sequence — exercises specific corner cases
// ─────────────────────────────────────────────────────────────────────────────
class cache_directed_seq extends uvm_sequence #(cache_seq_item);
    `uvm_object_utils(cache_directed_seq)

    function new(string name = "cache_directed_seq");
        super.new(name);
    endfunction

    // Helper: issue a single read
    task do_read(bit [31:0] addr);
        cache_seq_item req = cache_seq_item::type_id::create("req");
        start_item(req);
        req.rw    = 0;
        req.addr  = addr;
        req.wdata = 0;
        finish_item(req);
    endtask

    // Helper: issue a single write
    task do_write(bit [31:0] addr, bit [31:0] data);
        cache_seq_item req = cache_seq_item::type_id::create("req");
        start_item(req);
        req.rw    = 1;
        req.addr  = addr;
        req.wdata = data;
        finish_item(req);
    endtask

    task body();
        `uvm_info("SEQ", "── Directed Sequence Start ──", UVM_LOW)

        // 1. Read miss (cold cache)
        do_read(32'h0000_1000);

        // 2. Read hit (same line, all 4 offsets)
        do_read(32'h0000_1004);
        do_read(32'h0000_1008);
        do_read(32'h0000_100C);

        // 3. Write hit (marks dirty)
        do_write(32'h0000_1008, 32'hDEAD_BEEF);

        // 4. Read-back after write
        do_read(32'h0000_1008);

        // 5. Dirty eviction (0x2000 maps to same index as 0x1000)
        do_read(32'h0000_2000);

        // 6. Re-read evicted data
        do_read(32'h0000_1008);

        // 7. Write miss (clean)
        do_write(32'h0000_3000, 32'hCAFE_BABE);
        do_read(32'h0000_3000);

        // 8. Write miss (dirty eviction)
        do_write(32'h0000_4000, 32'h1234_5678);
        do_read(32'h0000_4000);

        // 9. Back-to-back writes then reads
        do_write(32'h0000_5000, 32'hAAAA_0000);
        do_write(32'h0000_5004, 32'hBBBB_1111);
        do_write(32'h0000_5008, 32'hCCCC_2222);
        do_write(32'h0000_500C, 32'hDDDD_3333);
        do_read(32'h0000_5000);
        do_read(32'h0000_5004);
        do_read(32'h0000_5008);
        do_read(32'h0000_500C);

        // 10. Multiple evictions on same index
        do_write(32'h0000_A000, 32'hEE00_0001);
        do_write(32'h0000_B000, 32'hEE00_0002);
        do_write(32'h0000_C000, 32'hEE00_0003);
        do_write(32'h0000_D000, 32'hEE00_0004);
        do_read(32'h0000_D000);
        do_read(32'h0000_A000);

        `uvm_info("SEQ", "── Directed Sequence Complete ──", UVM_LOW)
    endtask

endclass

// ─────────────────────────────────────────────────────────────────────────────
//  Random Sequence — constrained-random stimulus
// ─────────────────────────────────────────────────────────────────────────────
class cache_random_seq extends uvm_sequence #(cache_seq_item);
    `uvm_object_utils(cache_random_seq)

    rand int unsigned num_ops;
    constraint c_ops { num_ops inside {[800:1200]}; }

    function new(string name = "cache_random_seq");
        super.new(name);
    endfunction

    task body();
        `uvm_info("SEQ", $sformatf("── Random Sequence: %0d ops ──", num_ops), UVM_LOW)

        for (int i = 0; i < num_ops; i++) begin
            cache_seq_item req = cache_seq_item::type_id::create($sformatf("req_%0d", i));
            start_item(req);
            if (!req.randomize())
                `uvm_error("SEQ", "Randomization failed!")
            finish_item(req);
        end

        `uvm_info("SEQ", "── Random Sequence Complete ──", UVM_LOW)
    endtask

endclass

// ─────────────────────────────────────────────────────────────────────────────
//  Stress Sequence — high eviction pressure on narrow address range
// ─────────────────────────────────────────────────────────────────────────────
class cache_stress_seq extends uvm_sequence #(cache_seq_item);
    `uvm_object_utils(cache_stress_seq)

    function new(string name = "cache_stress_seq");
        super.new(name);
    endfunction

    task body();
        `uvm_info("SEQ", "── Stress Sequence: 500 ops on 4 conflicting tags ──", UVM_LOW)

        for (int i = 0; i < 500; i++) begin
            cache_seq_item req = cache_seq_item::type_id::create($sformatf("req_%0d", i));
            start_item(req);
            if (!req.randomize() with {
                // Force 4 different tags all mapping to index 0
                // Addresses: 0x0000, 0x1000, 0x2000, 0x3000 (all index = 0)
                addr[11:0] inside {12'h000, 12'h004, 12'h008, 12'h00C};
                addr[31:12] inside {20'h0, 20'h1, 20'h2, 20'h3};
            })
                `uvm_error("SEQ", "Randomization failed!")
            finish_item(req);
        end

        `uvm_info("SEQ", "── Stress Sequence Complete ──", UVM_LOW)
    endtask

endclass
