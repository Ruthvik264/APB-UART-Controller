`timescale 1ns/1ps

module uart_tx_fifo_ctrl (
    input  logic       clk,
    input  logic       rst_n,
    input  logic       uart_enable,
    input  logic       tx_enable,
    input  logic       tx_fifo_empty,
    input  logic [7:0] tx_fifo_rd_data,
    output logic       tx_fifo_rd_en,
    input  logic       tx_busy,
    input  logic       tx_done,
    output logic       tx_start,
    output logic [7:0] tx_data
);
    typedef enum logic [2:0] {IDLE, FIFO_READ, LOAD_DATA, START_TX, WAIT_TX} state_t;
    state_t state, next_state;
    logic [7:0] data_reg;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= IDLE;
            data_reg <= '0;
        end else begin
            state <= next_state;
            if (state == LOAD_DATA)
                data_reg <= tx_fifo_rd_data;
        end
    end

    always_comb begin
        next_state = state;
        case (state)
            IDLE: begin
                if (uart_enable && tx_enable && !tx_fifo_empty && !tx_busy)
                    next_state = FIFO_READ;
            end
            FIFO_READ: next_state = LOAD_DATA;
            LOAD_DATA: next_state = START_TX;
            START_TX:  next_state = WAIT_TX;
            WAIT_TX: begin
                if (tx_done)
                    next_state = IDLE;
            end
            default: next_state = IDLE;
        endcase
    end

    always_comb begin
        tx_fifo_rd_en = 1'b0;
        tx_start = 1'b0;
        tx_data = data_reg;
        case (state)
            FIFO_READ: tx_fifo_rd_en = 1'b1;
            START_TX:  tx_start = 1'b1;
            default: ;
        endcase
    end
endmodule
