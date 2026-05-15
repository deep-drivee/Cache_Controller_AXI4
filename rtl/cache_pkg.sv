package cache_pkg;

    // Core dimensions
    parameter int CPU_DATA_W = 32;
    parameter int CPU_ADDR_W = 32;
    parameter int CACHE_LINE_B = 16;
    parameter int CACHE_LINE_W = CACHE_LINE_B * 8; // 128 bits
    
    parameter int INDEX_W = 8;
    parameter int OFFSET_W = 4;
    parameter int TAG_W = CPU_ADDR_W - INDEX_W - OFFSET_W; // 20 bits
    
    parameter int NUM_LINES = 1 << INDEX_W; // 256
    
    // CPU request interface structure
    typedef struct packed {
        logic [CPU_ADDR_W-1:0] addr;
        logic [CPU_DATA_W-1:0] wdata;
        logic                  rw;    // 0 = read, 1 = write
        logic                  valid;
    } cpu_req_t;
    
    // CPU response interface structure
    typedef struct packed {
        logic [CPU_DATA_W-1:0] rdata;
        logic                  ready; // 1 = transaction complete
    } cpu_res_t;
    
    // Extracted Address format helper
    typedef struct packed {
        logic [TAG_W-1:0]    tag;
        logic [INDEX_W-1:0]  index;
        logic [OFFSET_W-1:0] offset;
    } cache_addr_t;

endpackage
