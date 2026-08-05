`timescale 1ns / 1ps

module cmod_a7_boot_smoke_tb;
    reg clk = 1'b0;
    reg reset = 1'b1;
    reg spi_miso = 1'b1;
    wire [2:0] led_rgb;
    wire [7:0] ja_out;
    wire [7:0] ja_oe;
    wire [31:0] gpio_out;
    wire spi_sck;
    wire spi_mosi;
    wire spi_cs_n;
    integer spi_clock_edges = 0;

    rv32_soc #(.FIRMWARE_HEX("firmware/firmware.hex")) dut (
        .clk(clk), .reset(reset), .led_rgb(led_rgb), .ja_in({5'b11111, spi_miso, 2'b11}),
        .ja_out(ja_out), .ja_oe(ja_oe), .gpio_out(gpio_out),
        .spi_sck(spi_sck), .spi_mosi(spi_mosi), .spi_miso(spi_miso), .spi_cs_n(spi_cs_n)
    );

    always #41.667 clk = ~clk;
    always @(posedge spi_sck) spi_clock_edges = spi_clock_edges + 1;

    initial begin
        $dumpfile("sim/cmod_a7_boot_smoke.vcd");
        $dumpvars(0, cmod_a7_boot_smoke_tb);
        #500;
        reset = 1'b0;
        #2000000;
        if (spi_clock_edges == 0) begin
            $display("FAIL: bootloader generated no SD SPI clocks");
            $fatal(1);
        end
        $display("PASS: bootloader generated %0d SD SPI clock edges", spi_clock_edges);
        $finish;
    end
endmodule