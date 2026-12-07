## How it works

This project implements an 8-bit digital lock with a 3-attempt lockout. It is the Verilog version of the team's Proteus schematic (74LS374 key register, XOR/AND comparator and three 74LS74 flip-flops).

Key entry: the 8-bit code is set with DIP switches on ui_in[7:0] (X0–X7).
Store key: pressing GUARDAR (uio_in[0]) copies ui_in into the internal key register K. The key is kept when rst_n is asserted, so a key must be stored after power-up.
Attempt: pressing and releasing INTENTO (uio_in[1]) compares ui_in with K. The attempt is evaluated when the button is released.
State machine: three flip-flops follow the same equations as the Proteus schematic:
Q2 <= Q2 | (~alarm & match) (open, latched)
Q1 <= alarm | ((Q1 ^ Q0) & ~match & ~Q2)
Q0 <= alarm | (~Q0 & ~match & ~Q2)
alarm = Q1 & Q0
Failed attempts: each wrong code advances {Q1,Q0} from 0 to 3. On the third failure the alarm turns on and the lock stays blocked, even with the correct key, until rst_n is asserted.
Debounce: both buttons go through a 2-flip-flop synchronizer and a digital debounce filter. A button must stay stable for 100,000 clock cycles (10 ms at 10 MHz) to be accepted.
Display: a common-cathode 7-segment display on uo_out[6:0] (segments a–g) shows the number of failed attempts (0–3). uo_out[7] (dp) is always off.
Status LEDs: ABIERTO (uio_out[2], = Q2), BLOQUEADO (uio_out[3], = ~Q2) and ALARMA (uio_out[4]).
How to test
Set ena = 1 and reset the design (rst_n = 0, then rst_n = 1). The display shows 0 and BLOQUEADO is on.
Set a key on ui_in (for example 0xA5) and press and release GUARDAR (uio_in[0]). Hold each button for at least 10 ms.
Set a wrong code (for example 0xA4) and press and release INTENTO (uio_in[1]). The display shows 1. Repeat twice more: the display shows 2, then 3, and ALARMA turns on.
Enter the correct key and press INTENTO: the lock stays blocked because the alarm is active.
Reset with rst_n. Enter the correct key and press INTENTO: ABIERTO turns on, BLOQUEADO turns off and the display returns to 0. The lock stays open until the next reset.

The cocotb testbench in test/test.py runs this sequence automatically, including a short bounce that must not count as an attempt.

External hardware
8 DIP switches on ui_in[7:0] (X0–X7).
2 push buttons, active high: GUARDAR on uio_in[0] and INTENTO on uio_in[1].
1 common-cathode 7-segment display on uo_out[6:0].
3 LEDs with series resistors: ABIERTO (uio_out[2], green), BLOQUEADO (uio_out[3], red) and ALARMA (uio_out[4], yellow).
