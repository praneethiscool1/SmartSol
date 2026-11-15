# Phase 1 firmware

This PlatformIO project obtains one timestamped eight-channel raw frame every 20 ms (50 Hz). It now matches the supplied KiCad schematic: an ESP32-S3-DevKitC-1 drives CD74HC4067 S0/S1/S2 on GPIO4/GPIO5/GPIO6; the buffered mux output `ADC_IN` enters GPIO1 (ADC1_CH0). S3 and active-low enable are grounded in the schematic, constraining scanning to I0--I7.

Each channel is selected, allowed to settle, read once to discard charge from the previous channel, and then read five times; the median of those five readings is emitted.

The code has no external library dependency. Its one non-code dependency is an ESP32 board **known to match** the settings in `include/board_config.h`, or a carefully edited configuration file that matches the actual board.

## Edit before build

Open `include/board_config.h` and confirm:

1. `kMuxSelectPins` agrees with the physical S0--S2 wires on GPIO4, GPIO5 and GPIO6; confirm that S3 and ~E are actually grounded.
2. `kMuxEnablePin` is `-1` only if EN is truly tied LOW; otherwise set its GPIO.
3. `kMuxSignalPin` is GPIO1 and is connected only to the MCP6001-buffered `ADC_IN` net.
4. The board in `platformio.ini` matches the actual ESP32-S3-DevKitC-1 module. The supplied PlatformIO board profile is for its N8/no-PSRAM variant, so inspect the module marking before changing memory settings.

Do not change raw-code limits into pressure values. Those limits only flag ADC values close to 0 or 4095.

## Build and upload on Windows

Install the PlatformIO IDE extension in VS Code, then use its built-in terminal; alternatively install PlatformIO Core using its official installer instructions. From this `firmware` folder run:

```powershell
pio run
pio run -t upload --upload-port COM5
pio device monitor --port COM5 --baud 115200
```

Replace `COM5` with the ESP32's actual serial port. If `pio` is unavailable in a normal PowerShell window, run the commands in the PlatformIO IDE terminal or configure PlatformIO's shell command support.

The first boot prints comments and a CSV header, takes an unloaded baseline for 1.6 seconds, then produces lines like:

```text
timestamp_ms,sequence,heel_medial,heel_lateral,midfoot_lateral,mth1,mth2_3,mth5,big_toe,toes_2_4,near_rail_mask,static_mask
# BASELINE,183,190,176,181,205,201,195,188
2173,0,184,191,177,181,206,200,194,188,0x00,0x00
2193,1,184,190,177,182,206,200,194,188,0x00,0x00
```

The values above are format examples, not expected calibration targets. In the documented 3.3 V / Velostat / 10 kOhm pull-down circuit, loading should increase the output code because the Velostat resistance should fall. Verify that direction experimentally for every physical sensor before relying on it.

Send `b` in the serial monitor to recollect an unloaded baseline, `p` to pause/resume streaming, and `?` to print the command list.

## CSV fields and flags

| Field | Meaning |
| --- | --- |
| `timestamp_ms` | ESP32 uptime in milliseconds; it rolls over normally after about 49.7 days. |
| `sequence` | Monotonically increasing frame number until reboot; future BLE packet-loss detection will use the same concept. |
| Eight named zones | Median-filtered 12-bit raw ADC codes. They retain the schematic's P1--P8 order: heel medial, heel lateral, lateral midfoot, MTH1, MTH2--3, MTH5, big toe and toes 2--4. |
| `near_rail_mask` | Bit *n* is set when channel *n* is within 20 codes of either ADC rail. This indicates possible saturation/open/short or an unsuitable divider range; it is not conclusive by itself. |
| `static_mask` | Bit *n* is set when channel *n* varied by no more than four codes during the last two seconds. This is an investigation flag, not a disconnected-sensor diagnosis. |

`# BASELINE` is recorded for traceability only; Phase 1 does not subtract it from the raw stream. Retaining raw values is necessary for honest circuit and sensor characterization.

See [the validation protocol](../docs/phase-1-validation.md) before declaring the milestone complete.

## Future ADC-to-Pressure (kPa) Calibration

The firmware currently emits raw 12-bit ADC counts (0–4095). Once the physical piezo-resistive (Velostat/FSR) insole undergoes multi-point mechanical or pneumatic calibration:
1. An empirical transfer function or per-zone calibration table will convert raw ADC counts into physical pressure in kilopascals (0–400 kPa range, with typical walking peaks ~250–400 kPa).
2. The mobile application and backend operate on an internal 0–100 load index scale that maps to 0–400 kPa for user display via `mobile/lib/utils/pressure_units.dart` (`100 index = 400 kPa`).
3. When physical calibration tables exist, only the calibration layer in `pressure_units.dart` (or per-sensor polynomial lookup) needs updating.

