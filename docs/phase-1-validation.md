# Phase 1: hardware validation and raw data acquisition

## Objective

Produce a repeatable, timestamped raw-data log in which each of eight known sensor circuits can be independently loaded and identified without ADC saturation or unexplained cross-talk. This phase establishes the data contract for later BLE, app, and ML work; it does not calculate pressure, steps, cadence, gait events, or diagnoses.

## Hardware information to confirm

Record these answers in your lab notes before editing `firmware/include/board_config.h`.

| Required fact | Why it matters |
| --- | --- |
| Exact ESP32-S3-DevKitC-1 module marking | The KiCad schematic specifies ESP32-S3-DevKitC-1, while the physical module's flash/PSRAM variant still determines the exact PlatformIO memory configuration. |
| Physical wiring or board photograph | Confirms the schematic's GPIO4, GPIO5, GPIO6 and GPIO1 connections made it to the real assembly without substitutions. |
| CD74HC4067 VCC, GND, VEE, EN, S0--S3, SIG wiring | A wrong supply, enable state, or common ground makes readings meaningless or unsafe. |
| Which physical sensor circuit feeds CH0--CH7 | Needed to prove channel identity, later draw the live foot view, and preserve data provenance. |
| One sensor circuit schematic and actual resistor values/tolerances | The supplied schematic calls for a 3.3 V / Velostat / 10 kOhm pull-down divider and 100 nF filter. Verify actual components and wiring; Velostat cannot be meaningfully calibrated as a bare material. |
| Maximum possible voltage at every 4067 channel and SIG | It must remain within the 3.3 V analog range under normal and fault conditions. |
| Sensor construction and placement | Layer stack, pad area, adhesive, backing, bending and placement all affect repeatability/hysteresis. |
| Power plan | Phase 1 uses USB bench power. Confirm the LiPo cell, charger/protection board, enclosure, strain relief and isolation before a battery test. |

## Example wiring assumption used by this project

This table comes from the supplied KiCad schematic. It is the firmware configuration now used in this project, conditional on the physical hardware matching it.

| CD74HC4067 net | Example ESP32 GPIO | Notes |
| --- | ---: | --- |
| S0, S1, S2 | 4, 5, 6 | Address lines; S0 is the least-significant bit. |
| S3 | tied to GND | Restricts operation to mux channels I0--I7. |
| EN | tied to GND | Active LOW. Set `kMuxEnablePin` instead if it is GPIO-driven. |
| SIG/common output | MCP6001 buffer, then GPIO1 | `ADC_IN` reaches ESP32-S3 ADC1_CH0 after the schematic's 1 kOhm/10 nF output filter. Do not drive it digitally. |
| VCC | 3.3 V | Do not run a 3.3 V ESP32 ADC from a 5 V mux output. |
| GND and VEE | common ground | All sensor circuits, mux, and ESP32 must share the same reference. |
| I0--I7 | P1 heel medial, P2 heel lateral, P3 lateral midfoot, P4 MTH1, P5 MTH2--3, P6 MTH5, P7 big toe, P8 toes 2--4 | Derived from the supplied schematic; prove it with the identity test. |

Place a local decoupling capacitor close to the mux supply according to its datasheet. Keep analogue wiring short and mechanically stable. A breadboard is suitable for initial verification, but is not representative of an insole's flex and noise environment.

The KiCad simulator's pressure sources and its predicted voltage/code values are a design model, not real calibration evidence. In particular, the simulation's kPa-labelled inputs must not be copied into the app or reports as physical pressure measurements.

## Software prerequisites

- Windows computer with VS Code and the PlatformIO IDE extension **or** PlatformIO Core and Python 3.9+.
- USB driver appropriate to the exact board's USB-to-serial chip.
- A known USB data cable (charge-only cables cause a common failure mode).
- A serial port name such as `COM5` visible when the board is plugged in.

PlatformIO recommends its IDE's built-in Core for personal use; its official documentation also explains the installer and Python-package options. Arduino-ESP32 documents `analogRead`, resolution and attenuation APIs used by this project. See [PlatformIO installation](https://docs.platformio.org/en/latest/core/installation/) and [Espressif's Arduino ADC documentation](https://docs.espressif.com/projects/arduino-esp32/en/latest/api/adc.html).

## Implementation and test protocol

1. **Bench-inspect, unpowered.** Compare every wire against the confirmed table. Measure continuity and check for shorts between 3.3 V and GND. Do not include a LiPo cell in this test.
2. **Power and upload.** Build, upload and open the serial monitor using the exact commands in [firmware/README.md](../firmware/README.md#build-and-upload-on-windows). The boot header must identify the configured ADC pin and sample rate.
3. **Unloaded baseline.** Keep all sensors unloaded during the automatic 1.6-second baseline. Save the `# BASELINE` line with the log. Repeat it with the `b` command after any wiring change.
4. **Channel identity test.** Apply the same repeatable load to exactly one physical sensor at a time. Write down which `chN` changes and whether the code increases or decreases. Correct the wiring table or labels until all eight have a unique, expected identity.
5. **Response and saturation test.** For each sensor, perform at least five controlled loading/unloading cycles using the same test object/weight and placement. Check that its value changes substantially and returns toward its unloaded range, without persistent `near_rail_mask` bits in the intended range.
6. **Cross-talk test.** Load one region while watching all other channels. Record any correlated response. Some mechanical coupling is real, but electrical cross-talk, shared wiring errors, and mux settling artifacts must be investigated.
7. **Repeatability/noise test.** Leave the insole still for two minutes, then review the saved log for baseline drift, noise and `static_mask`. A static flag while deliberately unloaded is expected; it is not a sensor-failure conclusion.
8. **Document results.** Keep raw CSV logs, photographs of the wiring, the circuit diagram, sensor map, test loads, ambient conditions, baseline values, observed direction of response and anomalies together in `data/phase1/` locally or another versioned data store.

## What a successful Phase 1 looks like

- The project builds and uploads to the confirmed board with no configuration warning.
- Serial output contains the header, an unloaded baseline line and continuous, parseable rows at approximately 50 Hz.
- Every physical sensor maps to exactly one `ch0`--`ch7` entry and produces a repeatable response.
- ADC values are not unknowingly clipped at either rail during the expected load range.
- The team understands whether a signal rises or falls with load for this particular divider.
- Cross-talk, noise, drift, hysteresis and any failed channels are measured and documented, not ignored.
- At least one timestamped raw CSV capture and the channel/foot-region mapping are preserved.

## Do not advance to BLE yet if

- the actual board or mux/power wiring is still unknown;
- a channel remains near a rail under ordinary expected loading;
- two physical sensors appear to affect the same logical channel unexpectedly;
- unplugging/shorting a test wire cannot be distinguished from normal behavior;
- results cannot be reproduced after restarting the board.

The next milestone begins only after these issues are resolved: it will carry the same ordered frame and sequence number into a BLE GATT service, then measure notification loss and latency against a known serial reference.

