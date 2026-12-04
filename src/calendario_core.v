/*
 * Calendario perpetuo BCD (DD/MM/AAAA) - núcleo síncrono
 * Basado en "Diseño Lógico de Reloj-Calendario Perpetuo con Alarma"
 * (secciones 3, 4 y 5: meses, años/bisiesto y días dinámicos).
 *
 * Copyright (c) 2026
 * SPDX-License-Identifier: Apache-2.0
 */

`default_nettype none

module calendario_core #(
    // Fecha cargada al reset (en BCD)
    parameter [7:0]  DIA_INI  = 8'h01,
    parameter [7:0]  MES_INI  = 8'h01,
    parameter [15:0] ANIO_INI = 16'h2026
) (
    input  wire        clk,
    input  wire        rst_n,       // reset síncrono, activo en bajo

    input  wire        inc_dia,     // +1 día con acarreo a mes y año (conteo normal)
    input  wire        aj_dia,      // ajuste manual: +1 día, sin acarreo
    input  wire        aj_mes,      // ajuste manual: +1 mes, sin acarreo
    input  wire        aj_anio,     // ajuste manual: +1 año

    output wire [5:0]  dia,         // {DD[1:0], DU[3:0]}  01..31
    output wire [4:0]  mes,         // {MMD0,   MMU[3:0]}  01..12
    output wire [15:0] anio,        // {AM, AC, AD, AU}    0000..9999

    output wire        bis,         // año bisiesto
    output wire        es_feb,      // mes = febrero
    output wire        es_30,       // mes de 30 días
    output wire        es_31,       // mes de 31 días
    output wire        fin_mes,     // hoy es el último día del mes
    output wire        fin_anio     // hoy es 31 de diciembre
);

  // ---------------------------------------------------------------------
  // Registros (cada dígito en BCD, igual que en el diseño TTL)
  // ---------------------------------------------------------------------
  reg [1:0] dd;   // decenas de día   (0..3)
  reg [3:0] du;   // unidades de día  (0..9)
  reg       md;   // decenas de mes   (0..1)
  reg [3:0] mu;   // unidades de mes  (0..9)
  reg [3:0] am, ac, ad, au;  // millares, centenas, decenas, unidades de año

  assign dia  = {dd, du};
  assign mes  = {md, mu};
  assign anio = {am, ac, ad, au};

  // ---------------------------------------------------------------------
  // Clasificador de mes (sección 3)
  // ---------------------------------------------------------------------
  assign es_feb = ~md & (mu == 4'd2);
  assign es_30  = (~md & ((mu == 4'd4) | (mu == 4'd6) | (mu == 4'd9))) |
                  ( md &  (mu == 4'd1));                       // 04 06 09 11
  assign es_31  = ~(es_feb | es_30);

  // ---------------------------------------------------------------------
  // Año bisiesto (sección 4), regla gregoriana completa:
  //   divisible entre 4, excepto los siglos, salvo que sean divisibles entre 400.
  // div4(decena,unidad) = /U0 · (D0 XNOR U1)   <- misma ecuación del documento
  // ---------------------------------------------------------------------
  wire div4_bajo  = ~au[0] & ~(ad[0] ^ au[1]);       // AD AU divisible entre 4
  wire div4_alto  = ~ac[0] & ~(am[0] ^ ac[1]);       // AM AC divisible entre 4
  wire es_siglo   = (ad == 4'd0) & (au == 4'd0);     // termina en 00
  assign bis = es_siglo ? div4_alto : div4_bajo;

  // ---------------------------------------------------------------------
  // Último día del mes (sección 5) en BCD: 28, 29, 30 o 31
  // ---------------------------------------------------------------------
  wire [5:0] ultimo = es_feb ? (bis ? 6'h29 : 6'h28) :
                      es_30  ? 6'h30 : 6'h31;

  // En BCD válido el orden numérico se conserva, así que >= funciona directo.
  // Usar >= (y no ==) evita que el conteo se "escape" si el día quedó
  // fuera de rango tras un ajuste manual.
  assign fin_mes  = (dia >= ultimo);
  wire   fin_ano_m = md & (mu == 4'd2);                     // mes 12
  assign fin_anio = fin_mes & fin_ano_m;

  // ---------------------------------------------------------------------
  // Incrementos BCD con acarreo
  // ---------------------------------------------------------------------
  wire du9 = (du == 4'd9);
  wire au9 = (au == 4'd9);
  wire ad9 = (ad == 4'd9);
  wire ac9 = (ac == 4'd9);
  wire am9 = (am == 4'd9);

  // ---------------------------------------------------------------------
  // Lógica secuencial
  //   Prioridad: reset > conteo normal > ajustes > corrección de rango
  // ---------------------------------------------------------------------
  always @(posedge clk) begin
    if (!rst_n) begin
      dd <= DIA_INI[5:4];  du <= DIA_INI[3:0];
      md <= MES_INI[4];    mu <= MES_INI[3:0];
      am <= ANIO_INI[15:12]; ac <= ANIO_INI[11:8];
      ad <= ANIO_INI[7:4];   au <= ANIO_INI[3:0];
    end else if (inc_dia | aj_dia) begin
      // ---------------- Días ----------------
      if (fin_mes) begin
        dd <= 2'd0; du <= 4'd1;                       // vuelve a 01
        if (inc_dia) begin
          // ---------------- Meses ----------------
          if (fin_ano_m) begin
            md <= 1'b0; mu <= 4'd1;                     // 12 -> 01
            // ---------------- Años ----------------
            au <= au9 ? 4'd0 : au + 4'd1;
            if (au9) begin
              ad <= ad9 ? 4'd0 : ad + 4'd1;
              if (ad9) begin
                ac <= ac9 ? 4'd0 : ac + 4'd1;
                if (ac9) am <= am9 ? 4'd0 : am + 4'd1;  // 9999 -> 0000
              end
            end
          end else if (mu == 4'd9) begin
            md <= 1'b1; mu <= 4'd0;                     // 09 -> 10
          end else begin
            mu <= mu + 4'd1;
          end
        end
      end else if (du9) begin
        dd <= dd + 2'd1; du <= 4'd0;
      end else begin
        du <= du + 4'd1;
      end
    end else if (aj_mes) begin
      if (fin_ano_m) begin
        md <= 1'b0; mu <= 4'd1;
      end else if (mu == 4'd9) begin
        md <= 1'b1; mu <= 4'd0;
      end else begin
        mu <= mu + 4'd1;
      end
    end else if (aj_anio) begin
      au <= au9 ? 4'd0 : au + 4'd1;
      if (au9) begin
        ad <= ad9 ? 4'd0 : ad + 4'd1;
        if (ad9) begin
          ac <= ac9 ? 4'd0 : ac + 4'd1;
          if (ac9) am <= am9 ? 4'd0 : am + 4'd1;
        end
      end
    end else if (dia > ultimo) begin
      // Ej.: estaba en 31 y se ajustó el mes a febrero -> se corrige a 28/29
      dd <= ultimo[5:4]; du <= ultimo[3:0];
    end
  end

endmodule
