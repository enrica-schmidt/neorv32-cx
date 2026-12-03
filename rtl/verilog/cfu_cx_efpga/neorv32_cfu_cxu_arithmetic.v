`include "neorv32_defs.vh"
module neorv32_cfu_cxu_arithmetic #(
  parameter CXU_DATA_W=32,
  parameter CXU_STATUS_W=3
)(
  //input logic req_valid,
  input logic [31:0] req_instr,
  input logic [CXU_DATA_W - 1:0] req_data0,
  input logic [CXU_DATA_W - 1:0] req_data1,
  output logic [CXU_STATUS_W - 1:0] resp_status,
  output logic [CXU_DATA_W - 1:0] resp_data
);

  // supported CFU opcodes
  localparam [6:0] opcode_custom0_c = 7'b0001011; // CUSTOM-0 opcode
  localparam [6:0] opcode_custom1_c = 7'b0101011; // CUSTOM-1 opcode
  //localparam [6:0] opcode_op32_c    = 7'b0011011; // OP-32 opcode
  //localparam [6:0] opcode_opimm32_c = 7'b0111011; // OP-IMM-32 opcode

  localparam logic [6:0] test_r_type_c = opcode_custom0_c;
  localparam logic [6:0] test_i_type_c = opcode_custom1_c;

  // instruction identifiers (funct3 bit-field)
  localparam logic [2:0] test_addi    = 3'b000;
  localparam logic [2:0] test_subi    = 3'b001;
  localparam logic [2:0] test_add     = 3'b010;
  localparam logic [2:0] test_sub     = 3'b011;
  localparam logic [2:0] test_bitswap = 3'b100;

  //logic start;
  logic [1:0] itype;
  logic [2:0] funct3;
  logic [11:0] imm12;
  integer i;

  //assign start = ((req_instr[6:0] == test_r_type_c) || (req_instr[6:0] == test_i_type_c)) ? req_valid : 1'b0; // valid instruction?
  assign itype = (req_instr[6:0] == test_r_type_c) ? 2'b00 : (req_instr[6:0] == test_i_type_c) ? 2'b01 : 2'b11; // r-type (00) or i-type (01)? 11: neither
  assign funct3 = req_instr[14:12]; // type function select
  assign imm12 = req_instr[31:20]; // i-type 12-bit immediate

  always @(*) begin
    // no need for a register stage here; the CFU output is registered inside the ALU module anyway
    if (itype == 2'b00) begin // R-type instructions; function select via "funct3"
      case (funct3) // just check "funct3" here
        test_add: begin
                    resp_data = req_data0 + req_data1;
                    resp_status = `CXU_OK;
                  end
        test_sub: begin
                    resp_data = req_data0 - req_data1;
                    resp_status = `CXU_OK;
                  end
        test_bitswap: begin
                    for (i = 0; i < 32; i = i + 1) begin
                        resp_data[31-i] = req_data0[i];
                    end
                    resp_status = `CXU_OK;
                  end
        default:  begin // all unspecified operations
                    resp_data = 32'b0;
                    resp_status = `CXU_ERROR_CUSTOM;
                  end
      endcase
    end else if (itype == 2'b01) begin // I-type instructions
      case (funct3)
        test_addi: begin
                    resp_data = req_data0 + {20'b0, imm12};
                    resp_status = `CXU_OK;
                  end
        test_subi: begin
                    resp_data = req_data1 - {20'b0, imm12};
                    resp_status = `CXU_OK;
                  end
        default:  begin // all unspecified operations
                    resp_data = 32'b0;
                    resp_status = `CXU_ERROR_CUSTOM;
                  end
      endcase
    end
  end

endmodule
