# SPDX-FileCopyrightText: © 2026
# SPDX-License-Identifier: Apache-2.0
#
# Pruebas del calendario perpetuo (solo usa los pines, así que sirve también
# para la simulación a nivel compuertas / gate level).

import datetime

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles

PRESC = 16  # ciclos entre muestras de botones (2^PRESC_BITS)

# bits de ui_in
DIA_TICK, BTN_DIA, BTN_MES, BTN_ANIO, DEMO = 0, 1, 2, 3, 6

ui = 0  # copia local de ui_in


def bcd(b):
    return (b >> 4) * 10 + (b & 0xF)


async def poner(dut, bit, valor):
    global ui
    ui = (ui | (1 << bit)) if valor else (ui & ~(1 << bit))
    dut.ui_in.value = ui


async def leer_fecha(dut):
    global ui
    campos = []
    for sel in range(4):
        ui = (ui & 0xCF) | (sel << 4)
        dut.ui_in.value = ui
        await ClockCycles(dut.clk, 1)
        campos.append(int(dut.uo_out.value))
    d, m = bcd(campos[0]), bcd(campos[1])
    y = bcd(campos[3]) * 100 + bcd(campos[2])
    return d, m, y


def banderas(dut):
    v = int(dut.uio_out.value)
    return {
        "bis": v & 1, "feb": (v >> 1) & 1, "m30": (v >> 2) & 1,
        "m31": (v >> 3) & 1, "fin_mes": (v >> 4) & 1, "fin_anio": (v >> 5) & 1,
    }


async def tick_dia(dut):
    await poner(dut, DIA_TICK, 1)
    await ClockCycles(dut.clk, 4)
    await poner(dut, DIA_TICK, 0)
    await ClockCycles(dut.clk, 4)


async def boton(dut, bit):
    await poner(dut, bit, 1)
    await ClockCycles(dut.clk, 3 * PRESC)
    await poner(dut, bit, 0)
    await ClockCycles(dut.clk, 3 * PRESC)


async def inicio(dut):
    global ui
    clock = Clock(dut.clk, 1, unit="ms")  # 1 kHz
    cocotb.start_soon(clock.start())
    ui = 0
    dut.ena.value = 1
    dut.ui_in.value = 0
    dut.uio_in.value = 0
    dut.rst_n.value = 0
    await ClockCycles(dut.clk, 10)
    dut.rst_n.value = 1
    await ClockCycles(dut.clk, 2)


def verificar_banderas(dut, fecha):
    f = banderas(dut)
    y, m = fecha.year, fecha.month
    bis = (y % 4 == 0 and y % 100 != 0) or y % 400 == 0
    manana = fecha + datetime.timedelta(days=1)
    assert f["bis"] == int(bis), f"BIS mal en {fecha}"
    assert f["feb"] == int(m == 2), f"ES_FEB mal en {fecha}"
    assert f["m30"] == int(m in (4, 6, 9, 11)), f"ES_30 mal en {fecha}"
    assert f["m31"] == int(m in (1, 3, 5, 7, 8, 10, 12)), f"ES_31 mal en {fecha}"
    assert f["fin_mes"] == int(manana.month != m), f"FIN_MES mal en {fecha}"
    assert f["fin_anio"] == int(manana.year != y), f"FIN_ANIO mal en {fecha}"


@cocotb.test()
async def test_reset(dut):
    await inicio(dut)
    assert int(dut.uio_oe.value) == 0xFF
    assert await leer_fecha(dut) == (1, 1, 2026)


@cocotb.test()
async def test_conteo_3_anios(dut):
    """Avanza día por día de 01/01/2026 a 01/01/2029 (incluye 2028 bisiesto)."""
    await inicio(dut)
    fecha = datetime.date(2026, 1, 1)
    while fecha < datetime.date(2029, 1, 1):
        assert await leer_fecha(dut) == (fecha.day, fecha.month, fecha.year), f"Fecha mal: {fecha}"
        verificar_banderas(dut, fecha)
        await tick_dia(dut)
        fecha += datetime.timedelta(days=1)
    assert await leer_fecha(dut) == (1, 1, 2029)


@cocotb.test()
async def test_ajustes(dut):
    """Botones: día sin acarreo, mes sin acarreo, corrección 31 -> 28, año."""
    await inicio(dut)
    for _ in range(30):
        await boton(dut, BTN_DIA)
    assert await leer_fecha(dut) == (31, 1, 2026)
    await boton(dut, BTN_DIA)                    # 31 -> 01, el mes NO cambia
    assert await leer_fecha(dut) == (1, 1, 2026)

    for _ in range(30):
        await boton(dut, BTN_DIA)
    await boton(dut, BTN_MES)                    # 31/01 -> febrero: se corrige a 28
    await ClockCycles(dut.clk, 2)
    assert await leer_fecha(dut) == (28, 2, 2026)

    for _ in range(10):
        await boton(dut, BTN_MES)
    assert await leer_fecha(dut) == (28, 12, 2026)
    await boton(dut, BTN_MES)                    # 12 -> 01, el año NO cambia
    assert await leer_fecha(dut) == (28, 1, 2026)

    await boton(dut, BTN_ANIO)
    assert await leer_fecha(dut) == (28, 1, 2027)

    # Mantener presionado cuenta solo una vez
    await poner(dut, BTN_ANIO, 1)
    await ClockCycles(dut.clk, 20 * PRESC)
    await poner(dut, BTN_ANIO, 0)
    await ClockCycles(dut.clk, 3 * PRESC)
    assert await leer_fecha(dut) == (28, 1, 2028)


@cocotb.test()
async def test_siglos(dut):
    """2100 NO es bisiesto: 28/02/2100 -> 01/03/2100."""
    await inicio(dut)
    for _ in range(2100 - 2026):
        await boton(dut, BTN_ANIO)
    await boton(dut, BTN_MES)                    # febrero
    for _ in range(27):
        await boton(dut, BTN_DIA)
    assert await leer_fecha(dut) == (28, 2, 2100)
    assert banderas(dut)["bis"] == 0
    assert banderas(dut)["fin_mes"] == 1
    await tick_dia(dut)
    assert await leer_fecha(dut) == (1, 3, 2100)


@cocotb.test()
async def test_demo(dut):
    """Modo demo: un día por cada muestra del preescalador."""
    await inicio(dut)
    await poner(dut, DEMO, 1)
    await ClockCycles(dut.clk, 3)                 # pasa por el sincronizador
    await ClockCycles(dut.clk, 100 * PRESC)
    await poner(dut, DEMO, 0)
    await ClockCycles(dut.clk, 4)
    d, m, y = await leer_fecha(dut)
    dias = (datetime.date(y, m, d) - datetime.date(2026, 1, 1)).days
    assert 99 <= dias <= 101, f"Avanzó {dias} días"
