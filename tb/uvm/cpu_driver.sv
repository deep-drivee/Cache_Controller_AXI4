// ============================================================================
//  CPU Driver — converts sequence items into pin-level DUT stimulus
// ============================================================================
class cpu_driver extends uvm_driver #(cache_seq_item);
    `uvm_component_utils(cpu_driver)

    virtual cache_if vif;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db #(virtual cache_if)::get(this, "", "vif", vif))
            `uvm_fatal("NOVIF", "Virtual interface not set for cpu_driver")
    endfunction

    task run_phase(uvm_phase phase);
        // Initialize outputs
        vif.cpu_valid <= 0;
        vif.cpu_rw    <= 0;
        vif.cpu_addr  <= 0;
        vif.cpu_wdata <= 0;

        // Wait for reset de-assertion
        @(posedge vif.rst_n);
        @(posedge vif.clk);

        forever begin
            cache_seq_item req;
            seq_item_port.get_next_item(req);
            drive_transaction(req);
            seq_item_port.item_done();
        end
    endtask

    task drive_transaction(cache_seq_item req);
        // Drive request
        @(posedge vif.clk);
        vif.cpu_valid <= 1'b1;
        vif.cpu_rw    <= req.rw;
        vif.cpu_addr  <= req.addr;
        vif.cpu_wdata <= req.wdata;

        // Wait one cycle for FSM to latch, then wait for ready
        @(posedge vif.clk);
        wait (vif.cpu_ready === 1'b1);

        // Capture response
        @(posedge vif.clk);
        req.rdata     = vif.cpu_rdata;
        req.completed = 1;

        // Deassert valid
        vif.cpu_valid <= 1'b0;
    endtask

endclass
