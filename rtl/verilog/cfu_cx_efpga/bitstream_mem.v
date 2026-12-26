`include "neorv32_defs.vh"

module bitstream_mem #(
  // parameter ADDR_WIDTH  = 8, // memory address width, byte-addressing
  //parameter INIT = 0,        // ): RAM, 1: init with readmemh
  parameter NR_BITSTREAMS = 2,
  parameter MAX_BITBYTES = 6744, //should be divisible by four (pad with 0s at the end)
  parameter NR_WORDS = (NR_BITSTREAMS * MAX_BITBYTES) / 4,
  parameter ADDR_WIDTH = $clog2(NR_WORDS)
)(
  input clk,
  input resetn,
  input [ADDR_WIDTH-1:0] addr,
  input [31:0] wdata,
  input write_en,
  output reg [31:0] rdata
);

  reg [7:0] mem [(NR_WORDS * 4) - 1:0];

`ifdef SIMULATION
  initial begin
    $readmemh("cfu_cx_efpga/bitstream.hex", mem, 0, MAX_BITBYTES - 1);
  end
`endif

  always @(posedge clk) begin
    if (resetn) begin
      if (write_en) begin
        mem[addr * 4]       <= wdata[31:24];
        mem[(addr * 4) + 1] <= wdata[23:16];
        mem[(addr * 4) + 2] <= wdata[15:8];
        mem[(addr * 4) + 3] <= wdata[7:0];
      end else begin
        rdata[31:24] <= mem[addr * 4];
        rdata[23:16] <= mem[(addr * 4) + 1];
        rdata[15:8]  <= mem[(addr * 4) + 2];
        rdata[7:0]   <= mem[(addr * 4) + 3];
      end
    end
  end

endmodule
