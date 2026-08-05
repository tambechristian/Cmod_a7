`timescale 1ns / 1ps

module rv32i_core #(parameter FIRMWARE_HEX = "firmware.hex") (
    input wire clk, input wire reset,
    output wire [31:0] instruction_address, input wire [31:0] ram_instruction,
    output reg memory_valid, output reg memory_write, output reg [31:0] memory_address,
    output reg [31:0] memory_write_data, output reg [3:0] memory_write_strobe,
    input wire memory_ready, input wire [31:0] memory_read_data
);
    localparam FETCH_WAIT = 2'd0, FETCH = 2'd1, EXECUTE = 2'd2, LOAD_WAIT = 2'd3;
    reg [1:0] state;
    reg [31:0] registers [0:31];
    reg [31:0] boot_rom [0:4095];
    reg [31:0] program_counter, instruction, pending_address;
    reg [4:0] load_rd;
    reg [2:0] load_funct3;
    reg [1:0] load_offset;
    integer index;

    wire [6:0] opcode = instruction[6:0];
    wire [2:0] funct3 = instruction[14:12];
    wire [6:0] funct7 = instruction[31:25];
    wire [4:0] rd = instruction[11:7];
    wire [4:0] rs1 = instruction[19:15];
    wire [4:0] rs2 = instruction[24:20];
    wire [31:0] imm_i = {{20{instruction[31]}}, instruction[31:20]};
    wire [31:0] imm_s = {{20{instruction[31]}}, instruction[31:25], instruction[11:7]};
    wire [31:0] imm_b = {{19{instruction[31]}}, instruction[31], instruction[7], instruction[30:25], instruction[11:8], 1'b0};
    wire [31:0] imm_u = {instruction[31:12], 12'd0};
    wire [31:0] imm_j = {{11{instruction[31]}}, instruction[31], instruction[19:12], instruction[20], instruction[30:21], 1'b0};
    wire [31:0] store_address = registers[rs1] + imm_s;
    wire [31:0] current_instruction = program_counter < 32'h00004000 ? boot_rom[program_counter[13:2]] : ram_instruction;
    wire [7:0] load_byte = load_offset == 2'd0 ? memory_read_data[7:0] : load_offset == 2'd1 ? memory_read_data[15:8] : load_offset == 2'd2 ? memory_read_data[23:16] : memory_read_data[31:24];
    wire [15:0] load_half = load_offset[1] ? memory_read_data[31:16] : memory_read_data[15:0];

    function [31:0] arithmetic_shift_right;
        input [31:0] value;
        input [4:0] shift_amount;
        begin
            if (value[31]) arithmetic_shift_right = (value >> shift_amount) | ~(32'hffffffff >> shift_amount);
            else arithmetic_shift_right = value >> shift_amount;
        end
    endfunction

    initial begin
        for (index = 0; index < 4096; index = index + 1) boot_rom[index] = 32'h00000013;
        $readmemh(FIRMWARE_HEX, boot_rom);
    end
    assign instruction_address = program_counter;

    always @* begin
        memory_valid = 1'b0; memory_write = 1'b0; memory_address = 0; memory_write_data = 0; memory_write_strobe = 0;
        if (state == EXECUTE && opcode == 7'b0100011) begin
            memory_valid = 1'b1; memory_write = 1'b1; memory_address = store_address;
            case (funct3)
                3'b000: begin memory_write_data = registers[rs2] << (store_address[1:0] * 8); memory_write_strobe = 4'b0001 << store_address[1:0]; end
                3'b001: begin memory_write_data = registers[rs2] << (store_address[1] * 16); memory_write_strobe = 4'b0011 << {store_address[1], 1'b0}; end
                3'b010: begin memory_write_data = registers[rs2]; memory_write_strobe = 4'b1111; end
            endcase
        end else if (state == EXECUTE && opcode == 7'b0000011) begin
            memory_valid = 1'b1; memory_address = registers[rs1] + imm_i;
        end else if (state == LOAD_WAIT) begin
            memory_valid = 1'b1; memory_address = pending_address;
        end
    end

    always @(posedge clk) begin
        if (reset) begin
            program_counter <= 0; state <= FETCH_WAIT;
            for (index = 0; index < 32; index = index + 1) registers[index] <= 0;
        end else begin
            registers[0] <= 0;
            case (state)
                FETCH_WAIT: state <= FETCH;
                FETCH: begin instruction <= current_instruction; state <= EXECUTE; end
                EXECUTE: case (opcode)
                    7'b0110111: begin if (rd != 0) registers[rd] <= imm_u; program_counter <= program_counter + 4; state <= FETCH_WAIT; end
                    7'b0010111: begin if (rd != 0) registers[rd] <= program_counter + imm_u; program_counter <= program_counter + 4; state <= FETCH_WAIT; end
                    7'b1101111: begin if (rd != 0) registers[rd] <= program_counter + 4; program_counter <= program_counter + imm_j; state <= FETCH_WAIT; end
                    7'b1100111: begin if (rd != 0) registers[rd] <= program_counter + 4; program_counter <= (registers[rs1] + imm_i) & ~1; state <= FETCH_WAIT; end
                    7'b1100011: begin
                        case (funct3)
                            3'b000: program_counter <= registers[rs1] == registers[rs2] ? program_counter + imm_b : program_counter + 4;
                            3'b001: program_counter <= registers[rs1] != registers[rs2] ? program_counter + imm_b : program_counter + 4;
                            3'b100: program_counter <= $signed(registers[rs1]) < $signed(registers[rs2]) ? program_counter + imm_b : program_counter + 4;
                            3'b101: program_counter <= $signed(registers[rs1]) >= $signed(registers[rs2]) ? program_counter + imm_b : program_counter + 4;
                            3'b110: program_counter <= registers[rs1] < registers[rs2] ? program_counter + imm_b : program_counter + 4;
                            3'b111: program_counter <= registers[rs1] >= registers[rs2] ? program_counter + imm_b : program_counter + 4;
                            default: program_counter <= program_counter + 4;
                        endcase
                        state <= FETCH_WAIT;
                    end
                    7'b0000011: begin pending_address <= registers[rs1] + imm_i; load_rd <= rd; load_funct3 <= funct3; load_offset <= (registers[rs1] + imm_i) & 2'b11; state <= LOAD_WAIT; end
                    7'b0010011: begin
                        if (rd != 0) case (funct3)
                            3'b000: registers[rd] <= registers[rs1] + imm_i; 3'b010: registers[rd] <= $signed(registers[rs1]) < $signed(imm_i);
                            3'b011: registers[rd] <= registers[rs1] < imm_i; 3'b100: registers[rd] <= registers[rs1] ^ imm_i;
                            3'b110: registers[rd] <= registers[rs1] | imm_i; 3'b111: registers[rd] <= registers[rs1] & imm_i;
                            3'b001: registers[rd] <= registers[rs1] << instruction[24:20];
                            3'b101: registers[rd] <= instruction[30] ? arithmetic_shift_right(registers[rs1], instruction[24:20]) : registers[rs1] >> instruction[24:20];
                        endcase
                        program_counter <= program_counter + 4; state <= FETCH_WAIT;
                    end
                    7'b0110011: begin
                        if (rd != 0) case (funct3)
                            3'b000: registers[rd] <= funct7[5] ? registers[rs1] - registers[rs2] : registers[rs1] + registers[rs2];
                            3'b001: registers[rd] <= registers[rs1] << registers[rs2][4:0]; 3'b010: registers[rd] <= $signed(registers[rs1]) < $signed(registers[rs2]);
                            3'b011: registers[rd] <= registers[rs1] < registers[rs2]; 3'b100: registers[rd] <= registers[rs1] ^ registers[rs2];
                            3'b101: registers[rd] <= funct7[5] ? arithmetic_shift_right(registers[rs1], registers[rs2][4:0]) : registers[rs1] >> registers[rs2][4:0];
                            3'b110: registers[rd] <= registers[rs1] | registers[rs2]; 3'b111: registers[rd] <= registers[rs1] & registers[rs2];
                        endcase
                        program_counter <= program_counter + 4; state <= FETCH_WAIT;
                    end
                    default: begin program_counter <= program_counter + 4; state <= FETCH_WAIT; end
                endcase
                LOAD_WAIT: if (memory_ready) begin
                    if (load_rd != 0) case (load_funct3)
                        3'b000: registers[load_rd] <= {{24{load_byte[7]}}, load_byte}; 3'b001: registers[load_rd] <= {{16{load_half[15]}}, load_half};
                        3'b010: registers[load_rd] <= memory_read_data; 3'b100: registers[load_rd] <= {24'd0, load_byte}; 3'b101: registers[load_rd] <= {16'd0, load_half};
                    endcase
                    program_counter <= program_counter + 4; state <= FETCH_WAIT;
                end
            endcase
        end
    end
endmodule