## How it works

Calendario perpetuo síncrono que lleva la fecha **DD/MM/AAAA** en BCD (un registro de 4 bits por dígito, igual que los contadores 74LS74 del diseño TTL original).

- **Días:** cuentan de 01 hasta el último día del mes (28, 29, 30 o 31) y regresan a 01, generando el acarreo al mes.
- **Meses:** cuentan de 01 a 12 y regresan a 01, generando el acarreo al año. Un clasificador decodifica `ES_FEB`, `ES_30` (abril, junio, septiembre, noviembre) y `ES_31`.
- **Años:** cuatro décadas BCD en cascada, de 0000 a 9999.
- **Bisiesto:** regla gregoriana completa (divisible entre 4, excepto los siglos que no son divisibles entre 400). Para las dos cifras se usa la ecuación `BIS = /U0 · (D0 XNOR U1)`.

El diseño es completamente síncrono (un solo reloj, sin reinicios asíncronos generados por lógica). Las entradas pasan por sincronizadores de 2 flip-flops. Los botones de ajuste se muestrean cada 16 ciclos de reloj (16 ms a 1 kHz), lo que funciona como antirrebote, y cada pulsación cuenta una sola vez.

Los ajustes manuales no generan acarreo: el botón de día da la vuelta 31 → 01 sin cambiar el mes y el de mes da la vuelta 12 → 01 sin cambiar el año. Si después de un ajuste el día queda fuera de rango (por ejemplo, 31 y se cambia a febrero), se corrige solo al último día válido del mes.

Al aplicar reset la fecha es **01/01/2026**.

### Entradas

| Pin | Señal | Función |
|---|---|---|
| ui[0] | DIA_TICK | Flanco de subida = avanza un día (conectar al acarreo de 23:59:59 → 00:00:00 del reloj) |
| ui[1] | BTN_DIA | Ajuste +1 día |
| ui[2] | BTN_MES | Ajuste +1 mes |
| ui[3] | BTN_ANIO | Ajuste +1 año |
| ui[5:4] | SEL | Selecciona qué se ve en uo_out |
| ui[6] | DEMO | 1 = avance automático rápido (un día cada 16 ciclos) |

### Salidas

| SEL | uo_out[7:4] | uo_out[3:0] |
|---|---|---|
| 00 | decenas de día | unidades de día |
| 01 | decenas de mes | unidades de mes |
| 10 | decenas de año | unidades de año |
| 11 | millares de año | centenas de año |

`uio[0]` BIS, `uio[1]` ES_FEB, `uio[2]` ES_30, `uio[3]` ES_31, `uio[4]` FIN_MES (hoy es el último día del mes), `uio[5]` FIN_ANIO (hoy es 31 de diciembre).

## How to test

1. Aplicar reloj de 1 kHz y dar reset: con SEL = 00, 01, 10 y 11 se lee 0x01, 0x01, 0x26 y 0x20 (01/01/2026).
2. Dar pulsos en DIA_TICK y comprobar que la fecha avanza; o poner DEMO = 1 para verla avanzar rápido.
3. Usar BTN_DIA, BTN_MES y BTN_ANIO para fijar una fecha, por ejemplo 28/02/2028, y comprobar que sigue el 29/02 (bisiesto).

## External hardware

Opcional: 4 botones y decodificadores BCD a 7 segmentos (74LS47 + displays de ánodo común) en uo_out, igual que en la simulación de Proteus.
