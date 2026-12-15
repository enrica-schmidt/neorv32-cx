// ================================================================================ //
// NEORV32 - ALU Custom Functions Unit (CFU) - Verilog Version                      //
// -------------------------------------------------------------------------------- //
// The NEORV32 RISC-V Processor - https://github.com/stnolting/neorv32              //
// Copyright (c) NEORV32 contributors.                                              //
// Copyright (c) 2020 - 2026 Stephan Nolting. All rights reserved.                  //
// Licensed under the BSD-3-Clause license, see LICENSE for details.                //
// SPDX-License-Identifier: BSD-3-Clause                                            //
// ================================================================================ //
`include "neorv32_defs.vh"
module neorv32_cpu_alu_cfu (
  // global control
  input  logic        clk_i,    // global clock, rising edge
  input  logic        rstn_i,   // global reset, low-active, async
  // CSR interface
  input  logic        csr_we_i,
  input  logic [11:0] csr_addr_i,
  input  logic [31:0] csr_wdata_i,
  output logic [31:0] csr_rdata_o,

  // request
  input  logic        start_i,  // start trigger, single-shot
  input  logic [31:0] inst_i,   // full instruction word
  input  logic [31:0] rs1_i,    // register source operand 1
  input  logic [31:0] rs2_i,    // register source operand 2
  // response
  output logic [31:0] result_o, // operation result
  output logic        valid_o   // operation done; result valid
);

  parameter CXU_DATA_W   = 32;
  parameter CXU_STATUS_W = 3;

  /*
  localparam logic [11:0] csr_cx_index_c     = 12'h800;
  localparam logic [11:0] csr_cx_status_c    = 12'h801;
  localparam logic [11:0] csr_mcx_selector_c = 12'hbc0;
  localparam logic [11:0] csr_mcx_table_c    = 12'hbc1;
  localparam logic [11:0] csr_guid_0_c       = 12'h802;
  localparam logic [11:0] csr_guid_1_c       = 12'h803;
  localparam logic [11:0] csr_guid_2_c       = 12'h804;
  localparam logic [11:0] csr_guid_3_c       = 12'h805;
  */

  //CSRs
  reg [31:0] csr_mcx_selector;
  reg [6:0]  csr_cx_status;
  reg [19:0] csr_mcx_table;
  reg [9:0]  csr_cx_index;
  reg [31:0] csr_guid_0;
  reg [31:0] csr_guid_1;
  reg [31:0] csr_guid_2;
  reg [31:0] csr_guid_3;

  wire [31:0]              req_instr_0, req_instr_1;
  wire [CXU_DATA_W - 1:0]  req_data0_0, req_data0_1;
  wire [CXU_DATA_W - 1:0]  req_data1_0, req_data1_1;

  wire                     req_valid_0;
  wire [CXU_STATUS_W -1:0] resp_status_0;
  wire [CXU_DATA_W - 1:0]  resp_data_0;

  wire                     req_valid_1;
  wire [CXU_STATUS_W -1:0] resp_status_1;
  wire [CXU_DATA_W - 1:0]  resp_data_1;

  wire [159:0] efpga_uio_bot_uin, efpga_uio_bot_uout;
  wire [159:0] efpga_uio_top_uin, efpga_uio_top_uout;
  wire efpga_self_write_strobe, efpga_com_active, efpga_receive_led;
  wire [31:0] efpga_self_write_data;
  wire [127:0] cx_guid;

  assign cx_guid = {csr_guid_3, csr_guid_2, csr_guid_1, csr_guid_0};
  //assign result_o = '0;
  //assign valid_o  = 1'b0;
  
  //write access
  always_ff @(posedge clk_i or negedge rstn_i) begin
    if (!rstn_i) begin
      csr_mcx_selector <= '0;
      csr_cx_status    <= '0;
      csr_mcx_table    <= '0;
      csr_cx_index     <= '0;
      csr_guid_0       <= '0;
      csr_guid_1       <= '0;
      csr_guid_2       <= '0;
      csr_guid_3       <= '0;
    end else if (csr_we_i) begin
      case (csr_addr_i)
        `CSR_MCX_SELECTOR_C : csr_mcx_selector <= csr_wdata_i;
        `CSR_CX_STATUS_C    : csr_cx_status    <= csr_wdata_i[6:0];
        `CSR_MCX_TABLE_C    : csr_mcx_table    <= csr_wdata_i[31:12];
        `CSR_CX_INDEX_C     : csr_cx_index     <= csr_wdata_i[9:0];
        `CSR_GUID_0_C       : csr_guid_0       <= csr_wdata_i;
        `CSR_GUID_1_C       : csr_guid_1       <= csr_wdata_i;
        `CSR_GUID_2_C       : csr_guid_2       <= csr_wdata_i;
        `CSR_GUID_3_C       : csr_guid_3       <= csr_wdata_i;
      endcase
    end
  end

  //read access
  always_comb begin
    csr_rdata_o = '0;
    case (csr_addr_i)
      `CSR_MCX_SELECTOR_C : csr_rdata_o = csr_mcx_selector;
      `CSR_CX_STATUS_C    : csr_rdata_o = {{(CXU_DATA_W-7){1'b0}}, csr_cx_status};
      `CSR_MCX_TABLE_C    : csr_rdata_o = {csr_mcx_table, 12'b0};
      `CSR_CX_INDEX_C     : csr_rdata_o = {{(CXU_DATA_W-10){1'b0}}, csr_cx_index};
      `CSR_GUID_0_C       : csr_rdata_o = csr_guid_0;
      `CSR_GUID_1_C       : csr_rdata_o = csr_guid_1;
      `CSR_GUID_2_C       : csr_rdata_o = csr_guid_2;
      `CSR_GUID_3_C       : csr_rdata_o = csr_guid_3;
      default            : csr_rdata_o = '0;
    endcase
  end

  neorv32_cfu_switch #(
    .CXU_DATA_W(CXU_DATA_W),
    .CXU_STATUS_W(CXU_STATUS_W)
  ) cfu_switch_i (
    //.clk_i(clk_i),
    //.rstn_i(rstn_i),
    .start_i(start_i),
    .cxu_id_i(csr_mcx_selector[7:0]),
    .inst_i(inst_i),
    .rs1_i(rs1_i),
    .rs2_i(rs2_i),
    .result_o(result_o),
    .valid_o(valid_o),
    .req_valid_0(req_valid_0),
    .req_instr_0(req_instr_0),
    .req_data0_0(req_data0_0),
    .req_data1_0(req_data1_0),
    .resp_status_0(resp_status_0),
    .resp_data_0(resp_data_0),
    .req_valid_1(req_valid_1),
    .req_instr_1(req_instr_1),
    .req_data0_1(req_data0_1),
    .req_data1_1(req_data1_1),
    .resp_status_1(resp_status_1),
    .resp_data_1(resp_data_1)
  );

  // neorv32_cfu_cxu_arithmetic #(
  //   .CXU_DATA_W(CXU_DATA_W),
  //   .CXU_STATUS_W(CXU_STATUS_W)
  // ) cxu0 (
  //   //.req_valid(req_valid_0),
  //   .req_instr(req_instr_0),
  //   .req_data0(req_data0_0),
  //   .req_data1(req_data1_0),
  //   .resp_status(resp_status_0),
  //   .resp_data(resp_data_0)
  // );

  // neorv32_cfu_cxu_deadbeef #(
  //   .CXU_DATA_W(CXU_DATA_W),
  //   .CXU_STATUS_W(CXU_STATUS_W)
  // ) cxu1 (
  //   //.req_valid(req_valid_0),
  //   .req_instr(req_instr_1),
  //   .req_data0(req_data0_1),
  //   .req_data1(req_data1_1),
  //   .resp_status(resp_status_1),
  //   .resp_data(resp_data_1)
  // );

  localparam offset = 80;

  assign efpga_uio_bot_uin = {43'b0, req_data1_1[31:28], req_instr_1, req_valid_1, 43'b0, req_data1_0[31:28], req_instr_0, req_valid_0};
  assign efpga_uio_top_uin = {20'b0, req_data1_1[27:0], req_data0_1, 20'b0, req_data1_0[27:0], req_data0_0};
  assign resp_status_0     = {efpga_uio_bot_uout[CXU_DATA_W + (CXU_STATUS_W - 1): CXU_DATA_W]};
  assign resp_data_0       = {efpga_uio_bot_uout[CXU_DATA_W - 1:0]};
  assign resp_status_1     = {efpga_uio_bot_uout[offset + CXU_DATA_W + (CXU_STATUS_W - 1): offset + CXU_DATA_W]};
  assign resp_data_1       = {efpga_uio_bot_uout[offset + CXU_DATA_W - 1: offset]};

  eFPGA_top #(
    .include_eFPGA(1),
    .NumberOfRows(4),
    .NumberOfCols(8),
    .FrameBitsPerRow(32),
    .MaxFramesPerCol(20),
    .desync_flag(20),
    .FrameSelectWidth(5),
    .RowSelectWidth(5)
  ) efpga (
    .UIO_BOT_UIN(efpga_uio_bot_uin),
    .UIO_BOT_UOUT(efpga_uio_bot_uout),
    .UIO_TOP_UIN(efpga_uio_top_uin),
    .UIO_TOP_UOUT(efpga_uio_top_uout),
    //Config related ports
    .CLK(clk_i),
    .resetn(rstn_i),
    .SelfWriteStrobe(),
    .SelfWriteData(),
    .Rx(),
    .ComActive(),
    .ReceiveLED(),
    .s_clk(),
    .s_data()
  );

endmodule

/*
  // supported CFU opcodes
  localparam [6:0] opcode_custom0_c = 7'b0001011; // CUSTOM-0 opcode
  localparam [6:0] opcode_custom1_c = 7'b0101011; // CUSTOM-1 opcode
  localparam [6:0] opcode_op32_c    = 7'b0011011; // OP-32 opcode
  localparam [6:0] opcode_opimm32_c = 7'b0111011; // OP-IMM-32 opcode

  // **********************************************************
  // CFU Example: XTEA - Extended Tiny Encryption Algorithm
  // **********************************************************

  // instruction types (opcode field)
  localparam [6:0] xtea_r_type_c = opcode_custom0_c; // XTEA R-type instructions
  localparam [6:0] xtea_i_type_c = opcode_custom1_c; // XTEA I-type instructions

  // instruction identifiers (funct3 bit-field)
  localparam [2:0] xtea_enc_v0_c = 3'b000;
  localparam [2:0] xtea_enc_v1_c = 3'b001;
  localparam [2:0] xtea_dec_v0_c = 3'b010;
  localparam [2:0] xtea_dec_v1_c = 3'b011;
  localparam [2:0] xtea_init_c   = 3'b100;

  // instruction decoder
  wire start; // start valid CFU instruction
  wire itype; // XTEA instruction type (0 = r-type, 1 = i-type)
  wire  [2:0] funct3; // i-type/r-type function select
  wire [11:0] imm12; // i-type immediate

  // round-key update
  localparam [31:0] xtea_delta_c = 32'h9e3779b9;

  // key storage (accessed via special r4-type instructions)
  reg [31:0] key_mem [0:3];

  // processing state
  reg [1:0]  xtea_done; // multi-cycle done shift register; 2 stages = 2 cycles latency
  reg [31:0] xtea_opa; // input operand a
  reg [31:0] xtea_opb; // input operand b
  reg [31:0] xtea_sum; // round key buffer
  reg [31:0] xtea_res; // operation results

  // helpers
  wire [31:0] tmp_a, tmp_b, tmp_x, tmp_y, tmp_z, tmp_r;
  reg [31:0] result;
  reg valid;

  // XTEA Instruction Decode ----------------------------------------------------------------
  // -------------------------------------------------------------------------------------------
  assign start  = ((inst_i[6:0] == xtea_r_type_c) || (inst_i[6:0] == xtea_i_type_c)) ? start_i : 1'b0; // valid instruction?
  assign itype  = (inst_i[6:0] == xtea_r_type_c) ? 1'b0 : 1'b1; // XTEA r-type or i-type?
  assign funct3 = inst_i[14:12]; // type function select
  assign imm12  = inst_i[31:20]; // i-type 12-bit immediate

  // XTEA Processing Core ------------------------------------------------------------------
  // -------------------------------------------------------------------------------------------
  always @(posedge clk_i or negedge rstn_i) begin
    if (rstn_i == 1'b0) begin
      xtea_done  <= 2'b00;
      xtea_opa   <= 32'b0;
      xtea_opb   <= 32'b0;
      xtea_sum   <= 32'b0;
      key_mem[0] <= 32'b0;
      key_mem[1] <= 32'b0;
      key_mem[2] <= 32'b0;
      key_mem[3] <= 32'b0;
    end else begin
      // "operation-done" shift register: module has 2 cycles latency
      xtea_done[0] <= 1'b0;      // default: no operation trigger
      xtea_done[1] <= xtea_done[0];  // arbitration shift register

      // trigger new operation
      if (start == 1'b1) begin
        if (itype == 1'b0) begin // R-type for computational instructions
          xtea_opa     <= rs1_i; // buffer input operand rs1
          xtea_opb     <= rs2_i; // buffer input operand rs2
          xtea_done[0] <= 1'b1;  // start data processing
        end else begin // I-type is used for key access instructions
          if (funct3[0] == 1'b1) begin // key write-enable
            key_mem[imm12[1:0]] <= rs1_i; // write key data at imm12(1:0)
          end
        end
      end

      // data processing
      if (xtea_done[0] == 1'b1) begin // second-stage execution trigger
        // update "sum" round key --
        if (funct3[2] == 1'b1) begin // initialize
          xtea_sum <= xtea_opa; // set initial round key
        end else if (funct3[1:0] == xtea_enc_v0_c[1:0]) begin // encrypt v0
          xtea_sum <= xtea_sum + xtea_delta_c;
        end else if (funct3[1:0] == xtea_dec_v1_c[1:0]) begin // decrypt v1
          xtea_sum <= xtea_sum - xtea_delta_c;
        end
        // process "v" operands
        if (funct3[1] == 1'b0) begin// encrypt
          xtea_res <= tmp_b + tmp_r;
        end else begin // decrypt
          xtea_res <= tmp_b - tmp_r;
        end
      end
    end
  end

  // helpers
  assign tmp_a = (funct3[0] == 1'b0) ? xtea_opb : xtea_opa; // v1 / v0 select
  assign tmp_b = (funct3[0] == 1'b0) ? xtea_opa : xtea_opb; // v0 / v1 select
  assign tmp_x = (funct3[0] == 1'b0) ? {xtea_opb[27:0], 4'b0000} : {xtea_opa[27:0], 4'b0000};   // v << 4
  assign tmp_y = (funct3[0] == 1'b0) ? {5'b00000, xtea_opb[31:5]} : {5'b00000, xtea_opa[31:5]}; // v >> 5
  assign tmp_z = (funct3[0] == 1'b0) ? key_mem[xtea_sum[1:0]]    // key[sum & 3]
                                     : key_mem[xtea_sum[12:11]]; // key[(sum >> 11) & 3]
  assign tmp_r = ((tmp_x ^ tmp_y) + tmp_a) ^ (xtea_sum + tmp_z);

  // Function Result Select -----------------------------------------------------------------
  // -------------------------------------------------------------------------------------------
  always @(*) begin
    // no need for a register stage here; the CFU output is registered inside the ALU module anyway
    if (itype == 1'b0) begin // R-type instructions; function select via "funct3"
      case (funct3) // just check "funct3" here
        xtea_enc_v0_c, xtea_enc_v1_c, xtea_dec_v0_c, xtea_dec_v1_c: begin // encryption/decryption
          result = xtea_res; // processing result
          valid  = xtea_done[1]; // multi-cycle processing done when set
        end
        xtea_init_c: begin // xtea initialization
          result = 32'b0; // just output zero
          valid  = 1'b1;  // pure-combinatorial, so we are done "immediately"
        end
        default: begin // all unspecified operations
          result = 32'b0; // no logic implemented
          valid  = 1'b0;  // this will cause an illegal instruction exception
        end
      endcase
    end else begin // I-type instructions; used for key access
      result = key_mem[imm12[1:0]];
      valid  = 1'b1; // pure-combinatorial, so we are done "immediately"
    end
  end

  assign result_o = result;
  assign valid_o  = valid;

endmodule
*/
