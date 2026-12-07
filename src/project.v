`default_nettype none

module tt_um_candado_digital_8bits (
    input  wire [7:0] ui_in,
    output wire [7:0] uo_out,
    input  wire [7:0] uio_in,
    output wire [7:0] uio_out,
    output wire [7:0] uio_oe,
    input  wire       ena,
    input  wire       clk,
    input  wire       rst_n
);
    // 100 000 ciclos de estabilidad equivalen a 10 ms con clk de 10 MHz.
    localparam [16:0] ULTIMA_CUENTA = 17'd99_999;
    localparam [16:0] ULTIMA_CUENTA_DEMO = 17'd3;

    reg [7:0] x_meta;
    reg [7:0] x_sync;
    reg [1:0] botones_meta;
    reg [1:0] botones_sync;
    reg [1:0] botones_filtrados;
    reg [1:0] botones_previos;
    reg demo_meta;
    reg demo_sync;
    reg [7:0] K;
    reg Q2, Q1, Q0;
    reg [6:0] segmentos;

    wire guardar_pulso = botones_filtrados[0] & ~botones_previos[0];
    wire intento_pulso = ~botones_filtrados[1] & botones_previos[1];
    wire coincide = (x_sync == K);
    wire alarma = Q1 & Q0;

    // Los DIP y los botones se muestrean con el reloj de Tiny Tapeout.
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            x_meta          <= 8'b0;
            x_sync          <= 8'b0;
            botones_meta    <= 2'b00;
            botones_sync    <= 2'b00;
            botones_previos <= 2'b00;
            demo_meta       <= 1'b0;
            demo_sync       <= 1'b0;
        end else begin
            x_meta          <= ui_in;
            x_sync          <= x_meta;
            botones_meta    <= uio_in[1:0];
            botones_sync    <= botones_meta;
            botones_previos <= botones_filtrados;
            demo_meta       <= uio_in[5];
            demo_sync       <= demo_meta;
        end
    end

    // Filtra cada boton por separado. UIO_IN[5] selecciona 4 ciclos para el visor.
    // Cambiar el modo con ambos botones en reposo.
    genvar boton;
    generate
        for (boton = 0; boton < 2; boton = boton + 1) begin : antirrebote
            reg [16:0] cuenta;

            always @(posedge clk or negedge rst_n) begin
                if (!rst_n) begin
                    cuenta <= 17'd0;
                    botones_filtrados[boton] <= 1'b0;
                end else if (botones_sync[boton] == botones_filtrados[boton]) begin
                    cuenta <= 17'd0;
                end else if ((cuenta == ULTIMA_CUENTA) ||
                             (demo_sync && cuenta >= ULTIMA_CUENTA_DEMO)) begin
                    cuenta <= 17'd0;
                    botones_filtrados[boton] <= botones_sync[boton];
                end else begin
                    cuenta <= cuenta + 17'd1;
                end
            end
        end
    endgenerate

    // GUARDAR captura la clave al presionar. Cargar una clave al encender.
    // El registro conserva K cuando se pulsa RESET.
    always @(posedge clk) begin
        if (rst_n && ena && guardar_pulso)
            K <= x_sync;
    end

    // Ecuaciones de los flip-flops del esquema de Proteus.
    // El intento se evalua al soltar el boton.
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            {Q2, Q1, Q0} <= 3'b000;
        end else if (ena && intento_pulso) begin
            Q2 <= Q2 | (~alarma & coincide);
            Q1 <= alarma | ((Q1 ^ Q0) & ~coincide & ~Q2);
            Q0 <= alarma | (~Q0 & ~coincide & ~Q2);
        end
    end

    // Catodo comun, salida activa en 1. Orden de bits {g,f,e,d,c,b,a}.
    always @* begin
        case ({Q1, Q0})
            2'd0:    segmentos = 7'b0111111;
            2'd1:    segmentos = 7'b0000110;
            2'd2:    segmentos = 7'b1011011;
            2'd3:    segmentos = 7'b1001111;
            default: segmentos = 7'b0000000;
        endcase
    end

    assign uo_out  = {1'b0, segmentos};                 // dp apagado
    assign uio_out = {3'b000, alarma, ~Q2, Q2, 2'b00};
    assign uio_oe  = 8'b00011100;                     // Solo uio[4:2] son salidas

    wire _unused = &{1'b0, uio_in[7:6], uio_in[4:2]};
endmodule

`default_nettype wire
