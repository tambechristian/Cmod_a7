`timescale 1ns / 1ps

module cmod_a7_top (
    input  wire        sysclk,
    input  wire        btn0,
    output wire        led,
    output wire        led_g,
    output wire        led_b,
    output wire        led1,
    output wire        led2,
    inout  wire [7:0]  ja,
    input  wire        uart_txd_in,
    output wire        uart_rxd_out,
    inout  wire [3:0]  qspi_dq,
    output wire        qspi_cs,
    inout  wire [7:0]  MemDB,
    output wire [18:0] MemAdr,
    output wire        RamOEn,
    output wire        RamWEn,
    output wire        RamCEn,
    input  wire [1:0]  xa_p,
    input  wire [1:0]  xa_n,
    input  wire        pio,
    output wire [3:0]  data_out
);
    wire reset = ~btn0;
    wire [2:0] led_rgb;
    wire [7:0] ja_out;
    wire [7:0] ja_oe;
    wire [7:0] ja_in = ja;
    wire spi_sck;
    wire spi_mosi;
    wire spi_cs_n;
    wire [31:0] gpio_out;

    assign led   = ~led_rgb[0];
    assign led_g = ~led_rgb[1];
    assign led_b = ~led_rgb[2];
    assign led1 = gpio_out[1];
    assign led2 = gpio_out[2];
    assign ja[0] = ja_oe[0] ? spi_cs_n : 1'bz; // PmodSD pin 1: CS
    assign ja[1] = ja_oe[1] ? spi_mosi : 1'bz; // PmodSD pin 2: MOSI
    assign ja[2] = ja_oe[2] ? ja_out[2] : 1'bz; // PmodSD pin 3: MISO input
    assign ja[3] = ja_oe[3] ? spi_sck : 1'bz; // PmodSD pin 4: SCK
    assign ja[7:4] = ja_oe[7:4] ? ja_out[7:4] : 4'bzzzz;

    // These interfaces are exposed for later memory-mapped controller additions.
    assign uart_rxd_out = 1'b1;
    assign qspi_dq = 4'bzzzz;
    assign qspi_cs = 1'b1;
    assign MemDB = 8'bzzzzzzzz;
    assign MemAdr = 19'd0;
    assign RamOEn = 1'b1;
    assign RamWEn = 1'b1;
    assign RamCEn = 1'b1;
    assign data_out = gpio_out[3:0];

    rv32_soc #(.FIRMWARE_HEX("firmware.hex")) soc (
        .clk(sysclk), .reset(reset), .led_rgb(led_rgb), .ja_in(ja_in),
        .ja_out(ja_out), .ja_oe(ja_oe), .gpio_out(gpio_out),
        .spi_sck(spi_sck), .spi_mosi(spi_mosi), .spi_miso(ja_in[2]), .spi_cs_n(spi_cs_n)
    );
endmodule