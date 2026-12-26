`ifndef CFU_CX_DEFS_VH
`define CFU_CX_DEFS_VH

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

`define SIMULATION         1'b1

`endif
