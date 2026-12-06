library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library neorv32;
use neorv32.neorv32_package.all;

entity neorv32_cpu_alu_cfu_config is
  port (
    clk_i           : in  std_ulogic;
    --rstn_i          : in  std_ulogic;
    start_i         : in  std_ulogic;
    cx_guid         : in  std_ulogic_vector(127 downto 0);
    SelfWriteStrobe : out std_ulogic; 
    SelfWriteData   : out std_ulogic_vector(31 downto 0)
  );
end entity;

architecture neorv32_cpu_alu_cfu_config_rtl of neorv32_cpu_alu_cfu_config is
begin

  --config: process(rstn_i, clk_i)
  --begin
  --  if (start_i = '0') then
  --    csr_mcx_selector <= (others => '0');
  --  elsif rising_edge(clk_i) then
  --    if (csr_we_i = '1') then
  --      for (i = 0; i < MAX_BITBYTES; i = i + 4) begin
  --          self_write_data <= {bitstream[i], bitstream[i+1], bitstream[i+2], bitstream[i+3]};
  --          repeat (2) @(posedge CLK);
  --          self_write_strobe <= 1'b1;
  --          @(posedge CLK);
  --          self_write_strobe <= 1'b0;
  --          repeat (2) @(posedge CLK);
  --      end
  --    end if;
  --  end if;
  --end process;

end architecture;
