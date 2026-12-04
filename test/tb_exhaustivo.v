// Testbench exhaustivo del núcleo: recorre TODOS los días de 01/01/0000 a
// 31/12/9999 (+ el regreso a 0000) y compara contra un modelo de referencia
// en aritmética entera (independiente de la lógica BCD).
//
// Uso:  iverilog -g2012 -o tb_ex ../src/calendario_core.v tb_exhaustivo.v && vvp tb_ex
`default_nettype none
`timescale 1ns / 1ps

module tb_exhaustivo;
  reg clk = 0, rst_n = 0, inc = 0;
  wire [5:0] dia; wire [4:0] mes; wire [15:0] anio;
  wire bis, es_feb, es_30, es_31, fin_mes, fin_anio;

  calendario_core #(.DIA_INI(8'h01), .MES_INI(8'h01), .ANIO_INI(16'h0000)) dut (
      .clk(clk), .rst_n(rst_n), .inc_dia(inc), .aj_dia(1'b0), .aj_mes(1'b0), .aj_anio(1'b0),
      .dia(dia), .mes(mes), .anio(anio), .bis(bis), .es_feb(es_feb), .es_30(es_30),
      .es_31(es_31), .fin_mes(fin_mes), .fin_anio(fin_anio));

  always #5 clk = ~clk;

  integer y, m, d, ndias, errores, total;
  function integer dias_mes(input integer yy, input integer mm);
    begin
      if (mm == 2) dias_mes = (((yy % 4 == 0) && (yy % 100 != 0)) || (yy % 400 == 0)) ? 29 : 28;
      else if (mm == 4 || mm == 6 || mm == 9 || mm == 11) dias_mes = 30;
      else dias_mes = 31;
    end
  endfunction

  function integer bcd2(input [7:0] b);  bcd2 = b[7:4] * 10 + b[3:0]; endfunction

  task revisar;
    integer hd, hm, hy, esp_bis;
    begin
      hd = dia[5:4] * 10 + dia[3:0];
      hm = mes[4] * 10 + mes[3:0];
      hy = anio[15:12] * 1000 + anio[11:8] * 100 + anio[7:4] * 10 + anio[3:0];
      esp_bis = ((y % 4 == 0) && (y % 100 != 0)) || (y % 400 == 0);
      if (hd !== d || hm !== m || hy !== y || bis !== esp_bis[0] ||
          fin_mes !== (d == dias_mes(y, m)) || fin_anio !== (d == 31 && m == 12) ||
          es_feb !== (m == 2) || es_30 !== (dias_mes(y, m) == 30) ||
          es_31 !== (dias_mes(y, m) == 31)) begin
        errores = errores + 1;
        if (errores < 20)
          $display("ERROR: esperado %02d/%02d/%04d  obtenido %02d/%02d/%04d bis=%b fin=%b",
                   d, m, y, hd, hm, hy, bis, fin_mes);
      end
    end
  endtask

  initial begin
    errores = 0; total = 0;
    y = 0; m = 1; d = 1;
    @(negedge clk); @(negedge clk); rst_n = 1;
    inc = 1;
    // recorre 10000 años completos + vuelta a 01/01/0000
    while (!(total > 0 && y == 0 && m == 1 && d == 1)) begin
      @(negedge clk);
      // avanza el modelo
      if (d == dias_mes(y, m)) begin
        d = 1;
        if (m == 12) begin m = 1; y = (y + 1) % 10000; end
        else m = m + 1;
      end else d = d + 1;
      total = total + 1;
      revisar;
    end
    $display("Dias simulados: %0d  (esperado 3652425)  Errores: %0d", total, errores);
    if (errores == 0 && total == 3652425) $display("PASS");
    else $display("FAIL");
    $finish;
  end
endmodule
