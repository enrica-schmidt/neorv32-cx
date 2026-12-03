`include "neorv32_defs.vh"
module neorv32_cfu_switch #(
  parameter CXU_DATA_W=32,
  parameter CXU_STATUS_W=3
)(
  //input logic clk_i,
  //input logic rstn_i,
  input logic start_i,
  input logic [7:0] cxu_id_i,
  input logic [31:0] inst_i,
  input logic [31:0] rs1_i,
  input logic [31:0] rs2_i,
  output logic [31:0] result_o,
  output logic valid_o,

  output logic req_valid_0,
  output logic [31:0] req_instr_0,
  output logic [CXU_DATA_W - 1:0] req_data0_0,
  output logic [CXU_DATA_W - 1:0] req_data1_0,
  input logic [CXU_STATUS_W - 1:0] resp_status_0,
  input logic [CXU_DATA_W - 1:0] resp_data_0,

  output logic req_valid_1,
  output logic [31:0] req_instr_1,
  output logic [CXU_DATA_W - 1:0] req_data0_1,
  output logic [CXU_DATA_W - 1:0] req_data1_1,
  input logic [CXU_STATUS_W - 1:0] resp_status_1,
  input logic [CXU_DATA_W - 1:0] resp_data_1
);
 
  /*localparam logic [2:0] CXU_OK           = 3'b000;
  localparam logic [2:0] CXU_ERROR_CXU    = 3'b001;
  localparam logic [2:0] CXU_ERROR_STATE  = 3'b010;
  localparam logic [2:0] CXU_ERROR_OFF    = 3'b011;
  localparam logic [2:0] CXU_ERROR_FUNC   = 3'b100;
  localparam logic [2:0] CXU_ERROR_OP     = 3'b101;
  localparam logic [2:0] CXU_ERROR_CUSTOM = 3'b110;
  */

  always_comb begin 
    req_valid_0 = 1'b0;
    req_instr_0 = '0;
    req_data0_0 = '0;
    req_data1_0 = '0;

    req_valid_1 = 1'b0;
    req_instr_1 = '0;
    req_data0_1 = '0;
    req_data1_1 = '0;

    result_o    = '0;
    valid_o     = '0;
    case (cxu_id_i)
      8'h0 : begin
               req_valid_0 = start_i;
               req_instr_0 = inst_i;
               req_data0_0 = rs1_i;
               req_data1_0 = rs2_i;
               valid_o     = (resp_status_0 == `CXU_OK) ? 1'b1 : 1'b0;
               result_o    = resp_data_0;
             end
      8'h1 : begin
               req_valid_1 = start_i;
               req_instr_1 = inst_i;
               req_data0_1 = rs1_i;
               req_data1_1 = rs2_i;
               valid_o     = (resp_status_1 == `CXU_OK) ? 1'b1 : 1'b0;
               result_o    = resp_data_1;
             end
      default: begin
              end
    endcase
  end

endmodule
