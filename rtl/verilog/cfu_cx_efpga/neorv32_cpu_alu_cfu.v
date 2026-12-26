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
  reg [3:0] new_guid_requested = 4'b0;
  wire cxu_available = 1'b0;
  wire [0:0] cxu_slot; //width of cxu id cx spec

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
        `CSR_GUID_0_C       : begin
                                csr_guid_0            <= csr_wdata_i;
                                new_guid_requested[0] <= 1'b1;
                              end
        `CSR_GUID_1_C       : begin
                                csr_guid_1            <= csr_wdata_i;
                                new_guid_requested[1] <= 1'b1;
                              end
        `CSR_GUID_2_C       : begin
                                csr_guid_2            <= csr_wdata_i;
                                new_guid_requested[2] <= 1'b1;
                              end
        `CSR_GUID_3_C       : begin
                                csr_guid_3            <= csr_wdata_i;
                                new_guid_requested[3] <= 1'b1;
                              end
        default             : ;
      endcase
    end
    if (&new_guid_requested) new_guid_requested <= 4'b0;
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
      default             : csr_rdata_o = '0;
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
    .SelfWriteStrobe(efpga_self_write_strobe),
    .SelfWriteData(efpga_self_write_data),
    .Rx(),
    .ComActive(),
    .ReceiveLED(),
    .s_clk(),
    .s_data()
  );


  //when new guid is requested (all four guid csrs have been written), this module checks if the cxu corresponding to that guid is present on the efpga, if not, configures it. asserts cxu_available as soon as the cxu is available (with or without reconfiguration)
  neorv32_cfu_config_efpga #(
    .MAX_BITBYTES(6744),
    .NR_BITSTREAMS_SRAM(2)
  ) config_efpga (
    .clk(clk_i),
    .resetn(rstn_i),
    .new_guid_requested(&new_guid_requested),
    .cx_guid(cx_guid),
    .SelfWriteData(efpga_self_write_data),
    .SelfWriteStrobe(efpga_self_write_strobe),
    .cxu_available(cxu_available)
  );

endmodule