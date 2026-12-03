`timescale 1ns/1ps

module uart_tx (
    input  logic        clk,
    input  logic        rst_n,
    input  logic [15:0] baud_div, // clocks per bit = baud_div + 1
    input  logic        tx_start, // one-clock pulse
    input  logic [7:0]  tx_data,
    output logic        tx,
    output logic        tx_busy,
    output logic        tx_done  // one-clock pulse
);
    typedef enum logic [1:0] {IDLE, START_BIT, DATA_BITS, STOP_BIT} state_t;
    state_t state;

    logic [15:0] baud_count;
    logic [7:0] shift_reg;
    logic [2:0] bit_index;

    assign tx_busy = (state != IDLE);

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state      <= IDLE;
            baud_count <= '0;
            shift_reg  <= '0;
            bit_index  <= '0;
            tx         <= 1'b1;
            tx_done    <= 1'b0;
        end else begin
            tx_done <= 1'b0;
            case (state)
                IDLE: begin
                    tx <= 1'b1;
                    baud_count <= '0;
                    if (tx_start) begin
                        shift_reg <= tx_data;
                        bit_index <= 3'd0;
                        tx        <= 1'b0;
                        state     <= START_BIT;
                    end
                end

                START_BIT: begin
                    if (baud_count == baud_div) begin
                        baud_count <= '0;
                        tx <= shift_reg[0];
                        state <= DATA_BITS;
                    end else begin
                        baud_count <= baud_count + 1'b1;
                    end
                end

                DATA_BITS: begin
                    if (baud_count == baud_div) begin
                        baud_count <= '0;
                        if (bit_index == 3'd7) begin
                            tx <= 1'b1;
                            state <= STOP_BIT;
                        end else begin
                            shift_reg <= {1'b0, shift_reg[7:1]};
                            bit_index <= bit_index + 1'b1;
                            tx <= shift_reg[1];
                        end
                    end else begin
                        baud_count <= baud_count + 1'b1;
                    end
                end

                STOP_BIT: begin
                    if (baud_count == baud_div) begin
                        baud_count <= '0;
                        tx_done <= 1'b1;
                        state <= IDLE;
                    end else begin
                        baud_count <= baud_count + 1'b1;
                    end
                end

                default: begin
                    state <= IDLE;
                    tx <= 1'b1;
                    baud_count <= '0;
                end
            endcase
        end
    end
endmodule
