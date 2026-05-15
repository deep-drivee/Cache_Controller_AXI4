// ============================================================================
//  Cache Sequence Item — the UVM transaction object
// ============================================================================
class cache_seq_item extends uvm_sequence_item;

    // Stimulus fields (randomized)
    rand bit [31:0] addr;
    rand bit [31:0] wdata;
    rand bit        rw;       // 0 = read, 1 = write

    // Response fields (filled by driver after DUT responds)
    bit [31:0]      rdata;
    bit             completed;

    // ── Constraints ──
    constraint c_word_aligned { addr[1:0] == 2'b00; }
    constraint c_addr_range   { addr < 32'h0001_0000; }   // within 64 KB
    constraint c_rw_dist      { rw dist {0 := 50, 1 := 50}; }

    `uvm_object_utils_begin(cache_seq_item)
        `uvm_field_int(addr,      UVM_ALL_ON)
        `uvm_field_int(wdata,     UVM_ALL_ON)
        `uvm_field_int(rw,        UVM_ALL_ON)
        `uvm_field_int(rdata,     UVM_ALL_ON)
        `uvm_field_int(completed, UVM_ALL_ON)
    `uvm_object_utils_end

    function new(string name = "cache_seq_item");
        super.new(name);
    endfunction

    function string convert2string();
        return $sformatf("%s addr=0x%08h wdata=0x%08h rdata=0x%08h",
                         rw ? "WR" : "RD", addr, wdata, rdata);
    endfunction

endclass
