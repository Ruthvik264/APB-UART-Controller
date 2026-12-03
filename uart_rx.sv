
`timescale 1ns/1ps

module uart_rx (
    input  logic        clk,
    input  logic        rst_n,
    input  logic        enable,
    input  logic [15:0] baud_div,
    input  logic        rx,
    output logic [7:0]  rx_data,
    output logic        rx_valid,
    output logic        rx_busy,
    output logic        framing_error
);

    typedef enum logic [1:0] {
        RX_IDLE,
        START_CHECK,
        RX_DATA,
        STOP_CHECK
    } state_t;

    state_t state;

    logic rx_meta, rx_sync;
    logic [15:0] baud_count;
    logic [7:0] shift_reg;
    logic [2:0] bit_index;

    assign rx_busy = (state != RX_IDLE);

    // Two-flop synchronizer
    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rx_meta <= 1'b1;
            rx_sync <= 1'b1;
        end else begin
            rx_meta <= rx;
            rx_sync <= rx_meta;
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state         <= RX_IDLE;
            baud_count    <= 0;
            shift_reg     <= 0;
            bit_index     <= 0;
            rx_data       <= 0;
            rx_valid      <= 0;
            framing_error <= 0;
        end else begin

            rx_valid      <= 0;
            framing_error <= 0;

            if (!enable) begin
                state      <= RX_IDLE;
                baud_count <= 0;
                bit_index  <= 0;
            end else begin

                case (state)

                    RX_IDLE: begin
                        if (!rx_sync) begin
                            // Compensate for synchronizer and
                            // FSM detection latency.
                            if (baud_div > 5)
                                baud_count <= (baud_div >> 1) - 3;
                            else
                                baud_count <= 0;

                            state <= START_CHECK;
                        end
                    end

                    START_CHECK: begin
                        if (baud_count == 0) begin
                            if (!rx_sync) begin
                                // Valid start bit.
                                baud_count <= baud_div;
                                bit_index  <= 0;
                                state      <= RX_DATA;
                            end else begin
                                // False start.
                                state <= RX_IDLE;
                            end
                        end else begin
                            baud_count <= baud_count - 1'b1;
                        end
                    end

                    RX_DATA: begin
                        if (baud_count == 0) begin
                            shift_reg[bit_index] <= rx_sync;
                            baud_count <= baud_div;

                            if (bit_index == 7)
                                state <= STOP_CHECK;
                            else
                                bit_index <= bit_index + 1'b1;
                        end else begin
                            baud_count <= baud_count - 1'b1;
                        end
                    end

                    STOP_CHECK: begin
                        if (baud_count == 0) begin
                            if (rx_sync) begin
                                rx_data  <= shift_reg;
                                rx_valid <= 1'b1;
                            end else begin
                                framing_error <= 1'b1;
                            end

                            state <= RX_IDLE;
                        end else begin
                            baud_count <= baud_count - 1'b1;
                        end
                    end

                    default: begin
                        state <= RX_IDLE;
                    end

                endcase
            end
        end
    end

endmodule
