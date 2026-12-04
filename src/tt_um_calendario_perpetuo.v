/*
 * Calendario perpetuo BCD - IEEE Open Silicon Bootcamp 2026 (México–Bajío TRUST Hub)
 * Top level con la interfaz estándar de Tiny Tapeout.
 *
 * Copyright (c) 2026
 * SPDX-License-Identifier: Apache-2.0
 */

`default_nettype none

module tt_um_calendario_perpetuo (
    input  wire [7:0] ui_in,    // Dedicated inputs
    output wire [7:0] uo_out,   // Dedicated outputs
    input  wire [7:0] uio_in,   // IOs: Input path
    output wire [7:0] uio_out,  // IOs: Output path
    output wire [7:0] uio_oe,   // IOs: Enable path (active high: 0=input, 1=output)
    input  wire       ena,      // always 1 when the design is powered, so you can ignore it
    input  wire       clk,      // clock
    input  wire       rst_n     // reset_n - low to reset
);

  // Bits del preescalador para muestrear botones (antirrebote) y modo demo.
  // Con clk = 1 kHz -> muestreo cada 2^4 = 16 ms.
  localparam PRESC_BITS = 4;

  // ---------------------------------------------------------------------
  // Mapa de entradas
  // ---------------------------------------------------------------------
  //  ui[0] DIA_TICK : flanco de subida = +1 día (viene del reloj, 23:59:59 -> 00:00:00)
  //  ui[1] BTN_DIA  : ajuste +1 día   (botón, activo en alto)
  //  ui[2] BTN_MES  : ajuste +1 mes   (botón, activo en alto)
  //  ui[3] BTN_ANIO : ajuste +1 año   (botón, activo en alto)
  //  ui[4] SEL0  \  selección del byte que sale por uo_out
  //  ui[5] SEL1  /
  //  ui[6] DEMO     : 1 = avance automático rápido (1 día por muestreo)
  //  ui[7] (sin uso)

  // ---------------------------------------------------------------------
  // Sincronizadores de 2 flip-flops (entradas asíncronas -> dominio clk)
  // ---------------------------------------------------------------------
  reg [4:0] sync1, sync2;   // {DEMO, BTN_ANIO, BTN_MES, BTN_DIA, DIA_TICK}
  always @(posedge clk) begin
    if (!rst_n) begin
      sync1 <= 5'b0;
      sync2 <= 5'b0;
    end else begin
      sync1 <= {ui_in[6], ui_in[3:0]};
      sync2 <= sync1;
    end
  end

  wire tick_s = sync2[0];
  wire btn_d  = sync2[1];
  wire btn_m  = sync2[2];
  wire btn_a  = sync2[3];
  wire demo   = sync2[4];

  // Detector de flanco de subida para DIA_TICK
  reg tick_prev;
  always @(posedge clk) begin
    if (!rst_n) tick_prev <= 1'b0;
    else        tick_prev <= tick_s;
  end
  wire tick_pulso = tick_s & ~tick_prev;

  // ---------------------------------------------------------------------
  // Preescalador: genera "muestra" cada 2^PRESC_BITS ciclos
  // ---------------------------------------------------------------------
  reg [PRESC_BITS-1:0] presc;
  always @(posedge clk) begin
    if (!rst_n) presc <= {PRESC_BITS{1'b0}};
    else        presc <= presc + 1'b1;
  end
  wire muestra = &presc;

  // ---------------------------------------------------------------------
  // Antirrebote por muestreo lento + detección de flanco (un pulso por pulsación)
  // ---------------------------------------------------------------------
  reg [2:0] btn_prev;   // {anio, mes, dia} en la muestra anterior
  always @(posedge clk) begin
    if (!rst_n)       btn_prev <= 3'b0;
    else if (muestra) btn_prev <= {btn_a, btn_m, btn_d};
  end
  wire aj_dia  = muestra & btn_d & ~btn_prev[0];
  wire aj_mes  = muestra & btn_m & ~btn_prev[1];
  wire aj_anio = muestra & btn_a & ~btn_prev[2];

  wire inc_dia = tick_pulso | (demo & muestra);

  // ---------------------------------------------------------------------
  // Núcleo del calendario
  // ---------------------------------------------------------------------
  wire [5:0]  dia;
  wire [4:0]  mes;
  wire [15:0] anio;
  wire bis, es_feb, es_30, es_31, fin_mes, fin_anio;

  calendario_core #(
      .DIA_INI (8'h01),
      .MES_INI (8'h01),
      .ANIO_INI(16'h2026)
  ) u_cal (
      .clk     (clk),
      .rst_n   (rst_n),
      .inc_dia (inc_dia),
      .aj_dia  (aj_dia),
      .aj_mes  (aj_mes),
      .aj_anio (aj_anio),
      .dia     (dia),
      .mes     (mes),
      .anio    (anio),
      .bis     (bis),
      .es_feb  (es_feb),
      .es_30   (es_30),
      .es_31   (es_31),
      .fin_mes (fin_mes),
      .fin_anio(fin_anio)
  );

  // ---------------------------------------------------------------------
  // Salidas
  // ---------------------------------------------------------------------
  //  SEL = 00 -> {DD, DU}   día        (p. ej. 0x31)
  //  SEL = 01 -> {MD, MU}   mes        (p. ej. 0x12)
  //  SEL = 10 -> {AD, AU}   año bajo   (p. ej. 0x26)
  //  SEL = 11 -> {AM, AC}   año alto   (p. ej. 0x20)
  reg [7:0] dato;
  always @(*) begin
    case (ui_in[5:4])
      2'b00:   dato = {2'b00, dia};
      2'b01:   dato = {3'b000, mes};
      2'b10:   dato = anio[7:0];
      default: dato = anio[15:8];
    endcase
  end

  assign uo_out  = dato;
  assign uio_out = {2'b00, fin_anio, fin_mes, es_31, es_30, es_feb, bis};
  assign uio_oe  = 8'hFF;   // todos los bidireccionales como salida

  // Entradas sin uso
  wire _unused = &{ena, uio_in, ui_in[7], 1'b0};

endmodule
