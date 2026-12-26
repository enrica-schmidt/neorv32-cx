`ifndef VERILATOR
`timescale 1ps / 1ps
`default_nettype none

module sequential_16bit_en_tb ();
    reg [159:0] UIO_BOT_UIN;
    wire [159:0] UIO_BOT_UOUT;
    reg  [159:0] UIO_TOP_UIN;
    wire [159:0] UIO_TOP_UOUT;

    reg         CLK                 = 1'b0 ;
    reg         resetn              = 1'b1 ;
    reg         self_write_strobe   = 1'b0 ;
    reg  [31:0] self_write_data     = 32'b0;
    reg         rx                  = 1'b1 ;
    wire        com_active                 ;
    wire        receive_led                ;
    reg         s_clk               = 1'b0 ;
    reg         s_data              = 1'b0 ;
    reg         config_done         = 1'b0 ;

    // Instantiate both the fabric and the reference DUT
    eFPGA_top top_i (
        .UIO_BOT_UIN    (UIO_BOT_UIN),
        .UIO_BOT_UOUT   (UIO_BOT_UOUT),
        .UIO_TOP_UIN    (UIO_TOP_UIN),
        .UIO_TOP_UOUT   (UIO_TOP_UOUT),
        .CLK            (CLK            ),
        .resetn         (resetn         ),
        .SelfWriteStrobe(self_write_strobe),
        .SelfWriteData  (self_write_data  ),
        .Rx             (rx             ),
        .ComActive      (com_active      ),
        .ReceiveLED     (receive_led     ),
        .s_clk          (s_clk          ),
        .s_data         (s_data         )
    );


    wire [159:0] uio_top_out_gold, uio_bot_out_gold;
    sequential_16bit_en dut_i (
        .clk   (CLK       ),
        .io_top_in(UIO_TOP_UIN),
        .io_bot_in(UIO_BOT_UIN),
        .io_top_out(uio_top_out_gold),
        .io_bot_out(uio_bot_out_gold)
        // .io_out(I_top_gold),
        // .io_oeb(T_top_gold),
        // .io_in (UIO_TOP_UIN[27:0])
    );

    //assign T_top_gold = ~oeb_gold;

    localparam integer       MAX_BITBYTES               = 16384;
    reg                [7:0] bitstream   [MAX_BITBYTES]        ;

    // a slower clock to make it easier to meet timing in gate-level sim
    always #500000 CLK = (CLK === 1'b0);

    integer i                 ;
    reg     have_errors = 1'b0;

    reg [2047:0] bitstream_hex_arg  ; // 256 bytes for characters
    reg [2047:0] output_waveform_arg; // 256 bytes for characters

    localparam offset = 80;
    localparam CXU_DATA_W = 32;
    localparam CXU_STATUS_W = 3;
    reg [31:0]              req_instr_0, req_instr_1;
    reg [CXU_DATA_W - 1:0]  req_data0_0, req_data0_1;
    reg [CXU_DATA_W - 1:0]  req_data1_0, req_data1_1;

    reg                     req_valid_0;
    wire [CXU_STATUS_W -1:0] resp_status_0;
    wire [CXU_DATA_W - 1:0]  resp_data_0;

    reg                     req_valid_1;
    wire [CXU_STATUS_W -1:0] resp_status_1;
    wire [CXU_DATA_W - 1:0]  resp_data_1;

    assign UIO_BOT_UIN = {43'b0, req_data1_1[31:28], req_instr_1, req_valid_1, 43'b0, req_data1_0[31:28], req_instr_0, req_valid_0};
    assign UIO_TOP_UIN = {20'b0, req_data1_1[27:0], req_data0_1, 20'b0, req_data1_0[27:0], req_data0_0};
    assign resp_status_0     = {UIO_BOT_UOUT[CXU_DATA_W + (CXU_STATUS_W - 1): CXU_DATA_W]};
    assign resp_data_0       = {UIO_BOT_UOUT[CXU_DATA_W - 1:0]};
    assign resp_status_1     = {UIO_BOT_UOUT[offset + CXU_DATA_W + (CXU_STATUS_W - 1): offset + CXU_DATA_W]};
    assign resp_data_1       = {UIO_BOT_UOUT[offset + CXU_DATA_W - 1: offset]};

    // Gate-level only: the hardened fabric powers up X-pessimistic. The
    // generated force_block.vh deposits 0 onto every fabric net and pulses the
    // flop async resets once config_done is high.
`ifdef GL_SIM
    `include "force_block.vh"
`endif

    initial begin

        if ($value$plusargs("output_waveform=%s", output_waveform_arg)) begin
            $dumpfile(output_waveform_arg);
            $dumpvars(0, sequential_16bit_en_tb);
            $display("Output waveform set to %s", output_waveform_arg);
        end

`ifndef EMULATION

        if ($value$plusargs("bitstream_hex=%s", bitstream_hex_arg)) begin
            $readmemh(bitstream_hex_arg, bitstream);
            $display("Read bitstream hex from %s", bitstream_hex_arg);
        end else begin
            $display("Error: No bitstream provided as $plusargs bitstream_hex.");
            $fatal;
        end


        #100;
        resetn = 1'b0;
        #10000;
        resetn = 1'b1;
        #10000;
        repeat (20) @(posedge CLK);
        #2500;
        // for (i = 0; i < MAX_BITBYTES; i = i + 4) begin
        //     self_write_data <= {bitstream[i], bitstream[i+1], bitstream[i+2], bitstream[i+3]};
        //     repeat (2) @(posedge CLK);
        //     self_write_strobe <= 1'b1;
        //     @(posedge CLK);
        //     self_write_strobe <= 1'b0;
        //     repeat (2) @(posedge CLK);
        // end
        for (i = 0; i < MAX_BITBYTES; i = i + 4) begin
            self_write_data <= {bitstream[i], bitstream[i+1], bitstream[i+2], bitstream[i+3]};
            repeat (1) @(posedge CLK);
            self_write_strobe <= 1'b1;
            @(posedge CLK);
            self_write_strobe <= 1'b0;
            //repeat (2) @(posedge CLK);
        end
`endif
        config_done = 1'b1;  // configuration upload complete -> trigger GL X-init
        repeat (100) @(posedge CLK);
        
        // Enable and reset the counter
        // UIO_TOP_UIN[27:0] = 28'b0000_0000_0000_0000_0000_0000_0011;
        // repeat (5) @(posedge CLK);
        // Deassert reset while keeping the counter enabled
        // UIO_TOP_UIN[27:0] = 28'b0000_0000_0000_0000_0000_0000_0010;
        req_valid_1 = 1'b1;
        req_instr_1 = 32'b00000000000000000000000000101011; //deadbeef instruction (opcode = 0b0101011, funct3=000, rd, rs1 = 0, imm12=0)
        repeat (5) @(posedge CLK);
        req_valid_1 = 1'b0;
        for (i = 0; i < 1; i = i + 1) begin
            @(negedge CLK);
            $display("fabric top_in = 0x%0X, bot_in = 0x%0X, top_out = 0x%0X, top_out_gold = 0x%0X, bot_out = 0x%0X, bot_out_gold = 0x%0X", UIO_TOP_UIN, UIO_BOT_UIN, UIO_TOP_UOUT, uio_top_out_gold, UIO_BOT_UOUT, uio_bot_out_gold);
            // if (UIO_BOT_UOUT !== uio_bot_out_gold) have_errors = 1'b1;
            // if (UIO_TOP_UOUT !== uio_top_out_gold) have_errors = 1'b1;
            if (resp_data_1 !== uio_bot_out_gold[111:80]) have_errors = 1'b1;
        end

        if (have_errors) begin
            $display("ERROR! an error occurred");
            $fatal;
        end
        else begin
            $display("SUCCESSFUL! no errors");
            $finish;
        end
    end

endmodule
`endif
`resetall
