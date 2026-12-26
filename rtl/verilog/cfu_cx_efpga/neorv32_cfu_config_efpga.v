`default_nettype none

module neorv32_cfu_config_efpga #(
    parameter MAX_BITBYTES       = 6744, //16384
    parameter NR_BITSTREAMS_SRAM = 2
)(
    input wire clk,
    input wire resetn,
    //input wire start_config,
    input wire new_guid_requested,
    input wire [127:0] cx_guid,

    // Parallel configuration port
    output reg [31:0] SelfWriteData,
    output reg SelfWriteStrobe,
    output reg cxu_available
);
    //reg                [7:0] bitstream   [MAX_BITBYTES] = '{8'hAA, 8'hBB, 8'hCC, 8'hDD, 8'hEE, 8'hFF, 8'h01, 8'h02};
    // reg [7:0] bitstream [MAX_BITBYTES];// = '{8'ha, 8'hb, 8'hc, 8'hd, 8'he, 8'hf};
    wire [31:0] bitstream_word;
    reg [127:0] configured_guids [1:0] = '{128'h0, 128'h0};
    localparam ADDR_WIDTH    = $clog2((NR_BITSTREAMS_SRAM * MAX_BITBYTES) / 4);
    reg [ADDR_WIDTH-1:0] bitstream_start_addr;
    reg [ADDR_WIDTH-1:0] bitstream_addr;
    integer i;
    reg start_config, config_done = 1'b0;

    bitstream_mem #(
        .NR_BITSTREAMS(NR_BITSTREAMS_SRAM),
        .MAX_BITBYTES(MAX_BITBYTES) //should be divisible by four (pad with 0s at the end)
    ) mem (
        .clk(clk),
        .resetn(resetn),
        .addr(bitstream_addr),
        .wdata(),
        .write_en(1'b0),
        .rdata(bitstream_word)
    );

    // initial begin
    //     $readmemh("cfu_cx_efpga/bitstream.hex", bitstream);
    // end

    always @(posedge clk) begin
        if (new_guid_requested) begin
            //check in configured_guids if guid is present. if yes return cxu_available=1 and return cxu_slot=index in configured_guids where it was found (in which slot it is present)
            //if guid is not present, decide in which slot to put it (write scheduler) and configure efpga by setting start_config =1 (for now configures hardcoded bitstream, later want to lookup bitstream in an sram, find bitstream for requested guid)
            start_config         <= 1'b1;
            bitstream_start_addr <= 0;
        end else begin
            start_config <= 1'b0;
        end
    end


//Configuration FSM (controls SelfWriteData and SelfWriteStrobe)
`ifndef EMULATION
    localparam IDLE            = 2'b00,
             WRITE_DATA        = 2'b01,
            //  WAIT_AFTER_DATA   = 3'b010,
             WRITE_STROBE      = 2'b10,
             CONFIG_DONE       = 2'b11;
            //  WAIT_AFTER_STROBE = 3'b100;

    reg [1:0] cur_state, next_state;

    // 1. State register
    always @(posedge clk) begin
        if (!resetn) begin
            cur_state <= IDLE;
        end else begin
            cur_state <= next_state;
        end
    end

    always @(posedge clk) begin
        SelfWriteData   <= bitstream_word;
        SelfWriteStrobe <= 1'b0;
        config_done     <= 1'b0;
        case (cur_state)
            IDLE              : begin
                                    SelfWriteData   <= 32'b0;
                                    // bitstream_addr <= bitstream_start_addr;
                                    bitstream_addr  <= bitstream_start_addr;
                                    i               <= 0;
                                end
            WRITE_DATA        : begin
                                    // SelfWriteData   <= bitstream_word;
                                    // SelfWriteData   <= {bitstream[i], bitstream[i+1], bitstream[i+2], bitstream[i+3]};
                                    bitstream_addr  <= bitstream_addr + 1;
                                    i               <= i + 4;
                                end
            // WAIT_AFTER_DATA   : begin
            //                         SelfWriteStrobe <= 1'b0;
            //                         config_done     <= 1'b0;
            //                     end 
            WRITE_STROBE      : SelfWriteStrobe <= 1'b1;
                                    // bitstream_addr  <= bitstream_addr + 1;
                                    //if (i + 4 > MAX_BITBYTES) config_done <= 1'b1;  // configuration upload complete -> trigger GL X-init 
                                    //else config_done <= 1'b0;
                                // end
            CONFIG_DONE       : config_done <= 1'b1;
            // WAIT_AFTER_STROBE : begin
            //                         SelfWriteStrobe <= 1'b0;
            //                         bitstream_addr  <= bitstream_addr + 1;
            //                         i               <= i + 4;
            //                         if (i >= MAX_BITBYTES) config_done <= 1'b1;  // configuration upload complete -> trigger GL X-init 
            //                         else config_done <= 1'b0;
            //                     end
            default           : begin
                                    SelfWriteData   <= 32'b0;
                                end
        endcase
    end

    // 2. Next-state logic
    always @(*) begin
        next_state      = cur_state;
        case (cur_state)
            IDLE              : begin
                                    if (start_config)  next_state = WRITE_DATA;
                                    else next_state = IDLE;
                                end
            WRITE_DATA        : next_state = WRITE_STROBE;
            // WAIT_AFTER_DATA   : next_state = WRITE_STROBE;
            WRITE_STROBE      : begin
                                    if (i + 4 <= MAX_BITBYTES) next_state = WRITE_DATA;
                                    else next_state = CONFIG_DONE;
                                end
            CONFIG_DONE       : next_state = IDLE;
            // WAIT_AFTER_STROBE : begin
                                //     if (i < MAX_BITBYTES) next_state = WRITE_DATA;
                                //     else next_state = IDLE;
                                // end
            default           : next_state = IDLE;
        endcase
    end
`endif


endmodule
`resetall
