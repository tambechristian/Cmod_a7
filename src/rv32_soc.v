`timescale 1ns / 1ps

module rv32_soc #(parameter FIRMWARE_HEX = "firmware.hex", parameter [7:0] SPI_DIVIDER = 8'd59) (
    input wire clk, input wire reset, output wire [2:0] led_rgb,
    input wire [7:0] ja_in, output wire [7:0] ja_out, output wire [7:0] ja_oe,
    output wire [31:0] gpio_out, output wire spi_sck, output wire spi_mosi,
    input wire spi_miso, output wire spi_cs_n
);
    wire [31:0] instruction_address, ram_instruction;
    wire memory_valid, memory_write, memory_ready;
    wire [31:0] memory_address, memory_write_data, memory_read_data;
    wire [3:0] memory_write_strobe;
    reg [31:0] gpio_reg, ja_reg, ja_dir, milliseconds;
    reg [23:0] millisecond_divider;
    wire ram_selected = memory_address >= 32'h00004000 && memory_address < 32'h00014000;
    wire gpio_selected = memory_address[31:8] == 24'hf00000;
    wire spi_selected = memory_address[31:8] == 24'hf00001;
    wire [31:0] ram_read_data;
    wire ram_read_ready;
    wire [7:0] spi_read_data;
    wire spi_busy;

    rv32i_core #(.FIRMWARE_HEX(FIRMWARE_HEX)) cpu (
        .clk(clk), .reset(reset), .instruction_address(instruction_address), .ram_instruction(ram_instruction),
        .memory_valid(memory_valid), .memory_write(memory_write), .memory_address(memory_address),
        .memory_write_data(memory_write_data), .memory_write_strobe(memory_write_strobe),
        .memory_ready(memory_ready), .memory_read_data(memory_read_data)
    );

    rv32_exec_ram ram (
        .clk(clk), .instruction_address(instruction_address), .instruction_data(ram_instruction),
        .data_enable(memory_valid && ram_selected), .data_write(memory_write), .data_address(memory_address),
        .data_write_data(memory_write_data), .data_write_strobe(memory_write_strobe),
        .data_read_data(ram_read_data), .data_read_ready(ram_read_ready)
    );

    always @(posedge clk) begin
        if (reset) begin
            gpio_reg <= 0; ja_reg <= 0; ja_dir <= 0; milliseconds <= 0; millisecond_divider <= 0;
        end else begin
            if (millisecond_divider == 24'd11999) begin millisecond_divider <= 0; milliseconds <= milliseconds + 1'b1; end
            else millisecond_divider <= millisecond_divider + 1'b1;
            if (memory_valid && memory_write && gpio_selected) case (memory_address[7:2])
                6'h00: gpio_reg <= memory_write_data;
                6'h01: ja_reg <= memory_write_data;
                6'h02: ja_dir <= memory_write_data;
            endcase
        end
    end

    pmod_sd_spi spi (
        .clk(clk), .reset(reset), .write_enable(memory_valid && memory_write && spi_selected),
        .address(memory_address[3:2]), .write_data(memory_write_data[7:0]), .read_data(spi_read_data), .busy(spi_busy),
        .sck(spi_sck), .mosi(spi_mosi), .miso(spi_miso), .cs_n(spi_cs_n), .clock_divider_max(SPI_DIVIDER)
    );

    assign memory_ready = ram_selected ? ram_read_ready : 1'b1;
    assign memory_read_data = ram_selected ? ram_read_data :
        (gpio_selected ? (memory_address[7:2] == 6'h03 ? {29'd0, led_rgb} :
                          memory_address[7:2] == 6'h04 ? {24'd0, ja_in} :
                          memory_address[7:2] == 6'h08 ? milliseconds : 32'd0) :
         spi_selected ? (memory_address[3:2] == 2'd2 ? {31'd0, spi_busy} : {24'd0, spi_read_data}) : 32'd0);
    assign led_rgb = gpio_reg[2:0];
    assign ja_out = ja_reg;
    assign ja_oe = ja_dir | 8'b00001011;
    assign gpio_out = gpio_reg;
endmodule

module rv32_exec_ram (
    input wire clk, input wire [31:0] instruction_address, output reg [31:0] instruction_data,
    input wire data_enable, input wire data_write, input wire [31:0] data_address,
    input wire [31:0] data_write_data, input wire [3:0] data_write_strobe,
    output reg [31:0] data_read_data, output reg data_read_ready
);
    (* ram_style = "block" *) reg [31:0] memory [0:16383];
    always @(posedge clk) begin
        if (instruction_address >= 32'h00004000 && instruction_address < 32'h00014000)
            instruction_data <= memory[instruction_address[15:2] - 14'd4096];
        else instruction_data <= 32'h00000013;
    end
    always @(posedge clk) begin
        data_read_ready <= data_enable && !data_write;
        if (data_enable && data_write) begin
            if (data_write_strobe[0]) memory[data_address[15:2] - 14'd4096][7:0] <= data_write_data[7:0];
            if (data_write_strobe[1]) memory[data_address[15:2] - 14'd4096][15:8] <= data_write_data[15:8];
            if (data_write_strobe[2]) memory[data_address[15:2] - 14'd4096][23:16] <= data_write_data[23:16];
            if (data_write_strobe[3]) memory[data_address[15:2] - 14'd4096][31:24] <= data_write_data[31:24];
        end
        if (data_enable && !data_write) data_read_data <= memory[data_address[15:2] - 14'd4096];
    end
endmodule

module pmod_sd_spi (
    input wire clk, input wire reset, input wire write_enable, input wire [1:0] address,
    input wire [7:0] write_data, output reg [7:0] read_data, output reg busy,
    output reg sck, output reg mosi, input wire miso, output reg cs_n, input wire [7:0] clock_divider_max
);
    reg [7:0] shift; reg [3:0] bit_count; reg [7:0] clock_divider;
    always @(posedge clk) begin
        if (reset) begin sck <= 0; mosi <= 1; cs_n <= 1; busy <= 0; bit_count <= 0; clock_divider <= 0; read_data <= 0; end
        else begin
            if (write_enable && address == 2'd0) cs_n <= write_data[0];
            if (write_enable && address == 2'd1 && !busy) begin shift <= write_data; mosi <= write_data[7]; bit_count <= 0; busy <= 1; end
            if (busy) begin
                clock_divider <= clock_divider + 1'b1;
                if (clock_divider == clock_divider_max) begin
                    clock_divider <= 0; sck <= ~sck;
                    if (!sck) begin
                        shift <= {shift[6:0], miso};
                        if (bit_count == 4'd7) begin busy <= 0; read_data <= {shift[6:0], miso}; end
                        bit_count <= bit_count + 1'b1;
                    end else mosi <= shift[7];
                end
            end
        end
    end
endmodule