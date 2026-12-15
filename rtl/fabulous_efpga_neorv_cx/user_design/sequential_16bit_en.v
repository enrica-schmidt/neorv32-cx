`default_nettype none

module sequential_16bit_en #(
  parameter CXU_DATA_W=32,
  parameter CXU_STATUS_W=3
)(
  input wire clk,
  input wire [159:0] io_top_in,
  input wire [159:0] io_bot_in,
  output wire [159:0] io_top_out,
  output wire [159:0] io_bot_out
);

`define CXU_OK           3'b000
`define CXU_ERROR_CXU    3'b001
`define CXU_ERROR_STATE  3'b010
`define CXU_ERROR_OFF    3'b011
`define CXU_ERROR_FUNC   3'b100
`define CXU_ERROR_OP     3'b101
`define CXU_ERROR_CUSTOM 3'b110

`define CSR_CX_INDEX_C     12'h800
`define CSR_CX_STATUS_C    12'h801
`define CSR_MCX_SELECTOR_C 12'hbc0
`define CSR_MCX_TABLE_C    12'hbc1
`define CSR_GUID_0_C       12'h802
`define CSR_GUID_1_C       12'h803
`define CSR_GUID_2_C       12'h804
`define CSR_GUID_3_C       12'h805

// make fabric bigger to loosen routing constraints (dont put ios on every but maybe every other tile)
  localparam offset = 80;

  wire                      req_valid_0, req_valid_1;
  wire [31:0]               req_instr_0, req_instr_1;
  wire [CXU_DATA_W - 1:0]   req_data0_0, req_data0_1;
  wire [CXU_DATA_W - 1:0]   req_data1_0, req_data1_1;
  reg  [CXU_DATA_W - 1:0]   resp_data_0, resp_data_1;
  reg  [CXU_STATUS_W - 1:0] resp_status_0, resp_status_1;

  assign req_valid_0 = io_bot_in[0];
  assign req_valid_1 = io_bot_in[offset];
  assign req_instr_0 = io_bot_in[32:1];
  assign req_instr_1 = io_bot_in[offset + 32:offset + 1];
  assign req_data0_0 = io_top_in[31:0];
  assign req_data0_1 = io_top_in[offset + 31:offset];
  assign req_data1_0 = {io_bot_in[36:33], io_top_in[59:32]};
  assign req_data1_1 = {io_bot_in[36 + offset:33 + offset], io_top_in[59 + offset:32 + offset]};
  assign io_bot_out[CXU_DATA_W + (CXU_STATUS_W - 1): CXU_DATA_W]                   = resp_status_0;
  assign io_bot_out[CXU_DATA_W - 1:0]                                              = resp_data_0;
  assign io_bot_out[offset + CXU_DATA_W + (CXU_STATUS_W - 1): offset + CXU_DATA_W] = resp_status_1;
  assign io_bot_out[offset + CXU_DATA_W - 1: offset]                               = resp_data_1;


  localparam [6:0] opcode_custom0_c = 7'b0001011;
  localparam [6:0] opcode_custom1_c = 7'b0101011;
  //CXU0
//   assign resp_status_0 = 1'b000;
//   assign resp_data_0 = 32'hdeadbeef;
  localparam [6:0] test_r_type_c_0 = opcode_custom0_c;
  localparam [6:0] test_i_type_c_0 = opcode_custom1_c;

  // instruction identifiers (funct3 bit-field)
  localparam [2:0] test_addi_0    = 3'b000;
  localparam [2:0] test_subi_0    = 3'b001;
  localparam [2:0] test_add_0     = 3'b010;
  localparam [2:0] test_sub_0     = 3'b011;
  localparam [2:0] test_bitswap_0 = 3'b100;

  //logic start;
  wire [1:0] itype_0;
  wire [2:0] funct3_0;
  wire [11:0] imm12_0;
  integer i_0;

  //assign start = ((req_instr[6:0] == test_r_type_c) || (req_instr[6:0] == test_i_type_c)) ? req_valid : 1'b0; // valid instruction?
  assign itype_0 = (req_instr_0[6:0] == test_r_type_c_0) ? 2'b00 : (req_instr_0[6:0] == test_i_type_c_0) ? 2'b01 : 2'b11; // r-type (00) or i-type (01)? 11: neither
  assign funct3_0 = req_instr_0[14:12]; // type function select
  assign imm12_0 = req_instr_0[31:20]; // i-type 12-bit immediate

  always @(*) begin
    // no need for a register stage here; the CFU output is registered inside the ALU module anyway
    if (itype_0 == 2'b00) begin // R-type instructions; function select via "funct3"
      case (funct3_0) // just check "funct3" here
        test_add_0: begin
                    resp_data_0 = req_data0_0 + req_data1_0;
                    resp_status_0 = `CXU_OK;
                  end
        test_sub_0: begin
                    resp_data_0 = req_data0_0 - req_data1_0;
                    resp_status_0 = `CXU_OK;
                  end
        test_bitswap_0: begin
                    for (i_0 = 0; i_0 < 32; i_0 = i_0 + 1) begin
                        resp_data_0[31-i_0] = req_data0_0[i_0];
                    end
                    resp_status_0 = `CXU_OK;
                  end
        default:  begin // all unspecified operations
                    resp_data_0 = 32'b0;
                    resp_status_0 = `CXU_ERROR_CUSTOM;
                  end
      endcase
    end else if (itype_0 == 2'b01) begin // I-type instructions
      case (funct3_0)
        test_addi_0: begin
                    resp_data_0 = req_data0_0 + {20'b0, imm12_0};
                    resp_status_0 = `CXU_OK;
                  end
        test_subi_0: begin
                    resp_data_0 = req_data1_0 - {20'b0, imm12_0};
                    resp_status_0 = `CXU_OK;
                  end
        default:  begin // all unspecified operations
                    resp_data_0 = 32'b0;
                    resp_status_0 = `CXU_ERROR_CUSTOM;
                  end
      endcase
    end else begin 
        resp_data_0 = 32'b0;
        resp_status_0 = `CXU_ERROR_CUSTOM;
    end
  end

  //CXU1
  //assign resp_status_1 = 1'b000;
  //assign resp_data_1 = 32'hcafebabe;
  localparam [6:0] test_r_type_c_1 = opcode_custom0_c;
  localparam [6:0] test_i_type_c_1 = opcode_custom1_c;

  // instruction identifiers (funct3 bit-field)
  localparam [2:0] test_deadbeef_1    = 3'b000;
  localparam [2:0] test_cafebabe_1    = 3'b010;

  wire [1:0] itype_1;
  wire [2:0] funct3_1;
  wire [11:0] imm12_1;
  integer i_1;

  assign itype_1 = (req_instr_1[6:0] == test_r_type_c_1) ? 2'b00 : (req_instr_1[6:0] == test_i_type_c_1) ? 2'b01 : 2'b11; // r-type (00) or i-type (01)? 11: neither
  assign funct3_1 = req_instr_1[14:12]; // type function select
  assign imm12_1 = req_instr_1[31:20]; // i-type 12-bit immediate

  always @(*) begin
  // no need for a register stage here; the CFU output is registered inside the ALU module anyway
    if (itype_1 == 2'b00) begin // R-type instructions; function select via "funct3"
      case (funct3_1) // just check "funct3" here
        test_cafebabe_1: begin
                resp_data_1 = 32'hcafebabe;
                resp_status_1 = `CXU_OK;
                end
        default:  begin // all unspecified operations
                resp_data_1 = 32'b0;
                resp_status_1 = `CXU_ERROR_CUSTOM;
                end
      endcase
    end else if (itype_1 == 2'b01) begin // I-type instructions
      case (funct3_1)
        test_deadbeef_1: begin
                resp_data_1 = 32'hdeadbeef;
                resp_status_1 = `CXU_OK;
                end
        default:  begin // all unspecified operations
                resp_data_1 = 32'b0;
                resp_status_1 = `CXU_ERROR_CUSTOM;
                end
      endcase
    end else begin 
        resp_data_1 = 32'b0;
        resp_status_1 = `CXU_ERROR_CUSTOM;
    end
  end

endmodule
`resetall