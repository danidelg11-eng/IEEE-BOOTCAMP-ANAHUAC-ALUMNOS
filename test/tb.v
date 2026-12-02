`timescale 1ns / 1ps
`default_nettype none

module tb;
    reg clk, rst_n, ena;
    reg [7:0] ui_in, uio_in;
    wire [7:0] uo_out, uio_out, uio_oe;

    initial begin
        clk = 1'b0;
        $dumpfile("tb.fst");
        $dumpvars(1, tb);
    end

    always #50 clk = ~clk;  // 10 MHz

    tt_um_candado_digital_8bits candado (
        .ui_in(ui_in),
        .uo_out(uo_out),
        .uio_in(uio_in),
        .uio_out(uio_out),
        .uio_oe(uio_oe),
        .ena(ena),
        .clk(clk),
        .rst_n(rst_n)
    );
endmodule

`default_nettype wire
