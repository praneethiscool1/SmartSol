# KiCad schematic integration record

## Scope

This record captures the engineering facts taken from the supplied `Compressed SmartSol KiCAD.zip` archive and the firmware changes made from them. The archive itself remains outside this repository. Its simulator results are treated as model outputs, not as measurements of the physical insole.

## Verified design facts used by Phase 1 firmware

| Design item | Evidence in supplied schematic/archive | Firmware consequence |
| --- | --- | --- |
| MCU board | `ESP32-S3-DevKitC-1` | PlatformIO environment is `esp32-s3-devkitc-1`; confirm the exact physical module marking before changing memory settings. |
| Mux address lines | GPIO4 → S0, GPIO5 → S1, GPIO6 → S2 | `kMuxSelectPins = {4, 5, 6}`; only three address bits are driven. |
| Mux selection range | S3 and active-low enable tied to ground | The scan is intentionally limited to I0--I7. |
| ADC path | CD74HC4067M output → MCP6001 → 1 kOhm / 10 nF → `ADC_IN` → GPIO1 | `kMuxSignalPin = 1`; the code waits 250 µs before acquisition. |
| Sensor conditioning | 3.3 V → Velostat → 10 kOhm pull-down; 100 nF at each sensor output | Load is expected to lower resistance and raise the ADC signal. This requires bench confirmation. |
| Zone order | P1 heel medial, P2 heel lateral, P3 lateral midfoot, P4 MTH1, P5 MTH2--3, P6 MTH5, P7 big toe, P8 toes 2--4 | The serial CSV header uses these names in exactly that order. |

## Important limits

- A KiCad/ngspice model does not establish the response of fabricated Velostat pads. Sensor area, electrode contact, bend, temperature, hysteresis and the real resistor tolerance all matter.
- The simulator's pressure-source inputs are simulation controls. They are not sensor measurements and do not validate pressure in kPa.
- Arduino-ESP32 documents `analogRead()` as a raw, non-calibrated code. Firmware intentionally preserves it. Its `analogReadMilliVolts()` API may be useful for a later electronics-characterization tool, but it still does not turn a Velostat reading into pressure.
- The ESP32-S3 11 dB attenuation range is approximately 150--3100 mV. The schematic's simulated peak is below that range's upper edge, but the actual buffered ADC signal must be measured before walking tests.

## Hardware gate before upload

1. Inspect the physical ESP32-S3 board and its module marking; ensure it is the S3 DevKitC-1 design used in the schematic.
2. Confirm GPIO4, GPIO5 and GPIO6 reach S0, S1 and S2; confirm S3 and ~E are grounded.
3. With USB bench power only, measure that every analog point at the mux and GPIO1 stays within safe limits.
4. Confirm the MCP6001 is supplied correctly and that its output is stable with no input load.
5. Run the channel-identity protocol in [Phase 1 validation](phase-1-validation.md) before relying on the named zones.

## Primary documentation used for firmware settings

- [ESP32-S3-DevKitC-1 pin reference](https://docs.espressif.com/projects/esp-dev-kits/en/latest/esp32s3/esp32-s3-devkitc-1/user_guide_v1.0.html): GPIO1 is ADC1_CH0 and GPIO4--GPIO6 are exposed on the board headers.
- [PlatformIO ESP32-S3-DevKitC-1 board profile](https://docs.platformio.org/en/latest/boards/espressif32/esp32-s3-devkitc-1.html): uses board ID `esp32-s3-devkitc-1`.
- [Arduino-ESP32 ADC API](https://docs.espressif.com/projects/arduino-esp32/en/latest/api/adc.html): documents raw reads, calibrated millivolt reads, 12-bit resolution, and attenuation.
