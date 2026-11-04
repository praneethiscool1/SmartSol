# SmartSol

SmartSol is an offline-first research prototype for recording eight plantar-load sensor signals from an instrumented insole. It is **not** a medical device and does not measure physical pressure until the particular sensor stack and circuit have been characterized and calibrated.

This repository starts at Phase 1: dependable raw acquisition and serial logging. BLE, Flutter, persistence, IMU fusion, and machine learning remain deliberately separate future modules so that their inputs are well-defined and testable.

## Current architecture

```text
8 Velostat sensor circuits
       | (eight bounded analog voltages)
CD74HC4067 analog multiplexer
       | (one shared output)
ESP32 ADC1 -> raw acquisition + health flags -> timestamped serial CSV
       |                                      
       +-> future BLE GATT -> Flutter app -> local SQLite -> analytics/insights
```

The Phase 1 firmware reports eight **raw ADC codes**, rather than fabricated pressure values. A future app may render an interpolated foot silhouette, but it must clearly show the eight physical sensor regions and must not describe interpolated pixels as measured points.

The intended full system boundary is documented in [docs/architecture.md](docs/architecture.md). The working firmware and run instructions live in [firmware/README.md](firmware/README.md).

## Repository layout

```text
SmartSol/
├── firmware/                 # ESP32 PlatformIO project: active Phase 1 code
│   ├── include/board_config.h
│   ├── src/main.cpp
│   └── platformio.ini
├── mobile/                   # reserved for Flutter Android app
├── ml/                       # reserved for reproducible Python pipelines
├── docs/
│   ├── architecture.md
│   └── phase-1-validation.md
└── data/                     # ignored local serial captures and calibration data
```

## Before connecting power

Do not upload firmware until the board, mux supply, sensor-divider topology, resistor values, channel-to-foot mapping, and LiPo protection arrangement have been checked. The supplied KiCad schematic now gives the firmware a specific target: ESP32-S3-DevKitC-1, GPIO4/5/6 for mux S0/S1/S2, and GPIO1 for buffered `ADC_IN`. This must still be confirmed against the physical assembly. See [the hardware checklist](docs/phase-1-validation.md#hardware-information-to-confirm) and the [KiCad integration record](docs/kicad-schematic-integration.md).

For initial bench testing, use the ESP32's USB power only. Keep battery/charger experiments outside this milestone, and never allow an ESP32 or CD74HC4067 analog input above its supply voltage.

## Phase 1 acceptance result

Phase 1 is complete only when a saved serial log proves that all eight channels are identifiable, responsive, non-saturated through the intended load range, and repeatable through several loading/unloading cycles. It is not enough for the serial monitor merely to print numbers.

