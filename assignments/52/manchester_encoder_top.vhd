library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity manchester_encoder_top is
  port (
    key_i  : in    std_logic_vector(1 downto 0);
    sw_i   : in    std_logic_vector(1 downto 0);
    ledr_o : out   std_logic_vector(9 downto 0);
    hex0_o : out   std_logic_vector(6 downto 0));
end entity manchester_encoder_top;

architecture arch of manchester_encoder_top is

  component manchester_encoder is
    port (
      clk_i : in    std_logic;
      rst_i : in    std_logic;
      v_i   : in    std_logic;
      d_i   : in    std_logic;
      y_o   : out   std_logic);
  end component manchester_encoder;

  signal clk_s     : std_logic;
  signal rst_s     : std_logic;
  signal y_s       : std_logic;
  signal count_reg : unsigned(3 downto 0);

begin

  -- Active-low pushbuttons.
  clk_s <= not key_i(0);
  rst_s <= not key_i(1);

  u_encoder : component manchester_encoder
    port map (
      clk_i => clk_s,
      rst_i => rst_s,
      v_i   => sw_i(1),
      d_i   => sw_i(0),
      y_o   => y_s);

  ledr_o(0)          <= y_s;
  ledr_o(9)          <= clk_s;
  ledr_o(8 downto 1) <= (others => '0');

  -- Four-bit modulo-16 clock counter with asynchronous reset.
  process(clk_s, rst_s) is
  begin

    if rst_s = '1' then
      count_reg <= (others => '0');
    elsif rising_edge(clk_s) then
      count_reg <= count_reg + 1;
    end if;

  end process;

  -- Active-low seven-segment decoder, bit order gfedcba.
  seven_seg: process(count_reg) is
  begin

    case count_reg is

      when "0000" =>

        hex0_o <= "1000000"; -- 0

      when "0001" =>

        hex0_o <= "1111001"; -- 1

      when "0010" =>

        hex0_o <= "0100100"; -- 2

      when "0011" =>

        hex0_o <= "0110000"; -- 3

      when "0100" =>

        hex0_o <= "0011001"; -- 4

      when "0101" =>

        hex0_o <= "0010010"; -- 5

      when "0110" =>

        hex0_o <= "0000010"; -- 6

      when "0111" =>

        hex0_o <= "1111000"; -- 7

      when "1000" =>

        hex0_o <= "0000000"; -- 8

      when "1001" =>

        hex0_o <= "0010000"; -- 9

      when "1010" =>

        hex0_o <= "0001000"; -- A

      when "1011" =>

        hex0_o <= "0000011"; -- b

      when "1100" =>

        hex0_o <= "1000110"; -- C

      when "1101" =>

        hex0_o <= "0100001"; -- d

      when "1110" =>

        hex0_o <= "0000110"; -- E

      when "1111" =>

        hex0_o <= "0001110"; -- F

      when others =>

        hex0_o <= "1111111";

    end case;

  end process seven_seg;

end architecture arch;
