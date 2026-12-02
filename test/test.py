import cocotb
from cocotb.triggers import Timer


GUARDAR = 0b01
INTENTO = 0b10
CLAVE = 0xA5
ERROR = 0xA4

SEGMENTOS = (0x3F, 0x06, 0x5B, 0x4F)
BLOQUEADO = 0x08
ABIERTO = 0x04
ALARMA = 0x10


async def estabilizar():
    # Espera el filtro antirrebote y la sincronizacion.
    await Timer(10_001, "us")


async def reiniciar(dut):
    dut.rst_n.value = 0
    await Timer(1, "us")
    dut.rst_n.value = 1
    await Timer(1, "us")


async def intentar(dut, clave):
    dut.ui_in.value = clave
    dut.uio_in.value = INTENTO
    await estabilizar()
    dut.uio_in.value = 0
    await estabilizar()


def comprobar(dut, digito, leds):
    assert int(dut.uo_out.value) == SEGMENTOS[digito], f"Display esperado: {digito}"
    assert int(dut.uio_out.value) == leds, f"LEDs esperados: {leds:#04x}"
    assert int(dut.uio_oe.value) == 0x1C, "uio[4:2] deben ser salidas"


@cocotb.test()
async def probar_candado(dut):
    dut.ena.value = 1
    dut.rst_n.value = 1
    dut.ui_in.value = 0
    dut.uio_in.value = 0
    await Timer(1, "us")
    await reiniciar(dut)
    comprobar(dut, 0, BLOQUEADO)

    dut.ui_in.value = CLAVE
    dut.uio_in.value = GUARDAR
    await estabilizar()
    dut.uio_in.value = 0
    await estabilizar()

    dut.ui_in.value = ERROR
    dut.uio_in.value = INTENTO
    await estabilizar()
    comprobar(dut, 0, BLOQUEADO)

    # Un rebote breve al soltar no debe contar como intento.
    dut.uio_in.value = 0
    await Timer(200, "ns")
    dut.uio_in.value = INTENTO
    await estabilizar()
    comprobar(dut, 0, BLOQUEADO)

    dut.uio_in.value = 0
    await estabilizar()
    comprobar(dut, 1, BLOQUEADO)

    await intentar(dut, ERROR)
    comprobar(dut, 2, BLOQUEADO)
    await intentar(dut, ERROR)
    comprobar(dut, 3, BLOQUEADO | ALARMA)

    await intentar(dut, CLAVE)
    comprobar(dut, 3, BLOQUEADO | ALARMA)

    await reiniciar(dut)
    comprobar(dut, 0, BLOQUEADO)
    await intentar(dut, ERROR)
    comprobar(dut, 1, BLOQUEADO)
    await intentar(dut, CLAVE)
    comprobar(dut, 0, ABIERTO)
    await intentar(dut, ERROR)
    comprobar(dut, 0, ABIERTO)
    await reiniciar(dut)
    comprobar(dut, 0, BLOQUEADO)
