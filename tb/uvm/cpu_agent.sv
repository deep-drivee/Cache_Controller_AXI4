// ============================================================================
//  CPU Agent — bundles driver, monitor, sequencer
// ============================================================================
class cpu_agent extends uvm_agent;
    `uvm_component_utils(cpu_agent)

    cpu_driver    drv;
    cpu_monitor   mon;
    uvm_sequencer #(cache_seq_item) seqr;

    function new(string name, uvm_component parent);
        super.new(name, parent);
    endfunction

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        mon = cpu_monitor::type_id::create("mon", this);
        if (get_is_active() == UVM_ACTIVE) begin
            drv  = cpu_driver::type_id::create("drv", this);
            seqr = uvm_sequencer #(cache_seq_item)::type_id::create("seqr", this);
        end
    endfunction

    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        if (get_is_active() == UVM_ACTIVE)
            drv.seq_item_port.connect(seqr.seq_item_export);
    endfunction

endclass
