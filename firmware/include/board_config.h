#pragma once

#include <Arduino.h>

// -----------------------------------------------------------------------------
// SMARTSOL PHASE 1 BOARD CONFIGURATION
// -----------------------------------------------------------------------------
// This configuration matches the supplied SmartSol KiCad schematic:
//   ESP32-S3-DevKitC-1, CD74HC4067M, MCP6001 buffer, 8 Velostat dividers.
// Confirm the physical assembly and exact S3 module variant before uploading.
// GPIO1 is ADC1_CH0 on the specified DevKitC-1 and receives the buffered ADC_IN
// signal. It must never be driven above the ESP32-S3 analog-input limit.
//
// CD74HC4067 assumptions:
//   * VCC = 3.3 V, GND/VEE = common ground with the ESP32.
//   * S3 and active-low EN (~E) are tied to GND, so only I0 ... I7 are used.
//   * S0/S1/S2 are driven from GPIO4/GPIO5/GPIO6 respectively.
//   * Each Velostat sensor connects to +3.3 V and a 10 kOhm pull-down, with a
//     100 nF filter; its output passes through the mux, MCP6001 buffer and
//     1 kOhm/10 nF output filter before GPIO1.
//   * The source voltage rises as sensor resistance falls in this circuit. That
//     response is a circuit expectation, not a physical-pressure calibration.
// -----------------------------------------------------------------------------

namespace smartsol {

constexpr uint8_t kSensorCount = 8;

// CD74HC4067 address pins S0 ... S2, in least-significant-bit order. The
// schematic grounds S3, restricting the mux to inputs I0 through I7.
constexpr uint8_t kMuxAddressBitCount = 3;
constexpr int kMuxSelectPins[kMuxAddressBitCount] = {4, 5, 6};

// Use -1 if the 4067 EN pin is physically tied LOW.  The 4067 enable is active
// LOW, so the firmware writes LOW when a control pin is supplied.
constexpr int kMuxEnablePin = -1;

// Buffered ADC_IN -> ESP32-S3 GPIO1 (ADC1_CH0).
constexpr int kMuxSignalPin = 1;

// This channel-to-zone mapping is taken from the supplied KiCad schematic's
// P1...P8 locations. Confirm it with the Phase 1 identity test on real hardware.
constexpr const char* kChannelLabels[kSensorCount] = {
    "heel_medial", "heel_lateral", "midfoot_lateral", "mth1",
    "mth2_3", "mth5", "big_toe", "toes_2_4"};

// Serial / sampling parameters. 50 Hz creates useful validation logs without
// hiding noise behind heavy averaging. BLE timing is intentionally not included
// in this Phase 1 firmware.
constexpr uint32_t kSerialBaud = 115200;
constexpr uint32_t kSamplePeriodMs = 20;      // 50 frames/second
constexpr uint16_t kMuxSettleUs = 250;        // schematic simulation settles in <100 us
constexpr uint8_t kReadsPerChannel = 5;       // median rejects a single ADC glitch
constexpr uint16_t kBaselineFrames = 80;      // 1.6 s at kSamplePeriodMs

// ADC values are raw 12-bit codes. They are NOT pressure units.
constexpr uint16_t kAdcCodeMin = 0;
constexpr uint16_t kAdcCodeMax = 4095;
constexpr uint16_t kNearRailMargin = 20;

// A channel whose raw range stays within this many counts for the whole window
// is marked static. This is an observation to investigate, not a diagnosis of
// a disconnected sensor: an unloaded piezoresistive sensor can legitimately be
// almost static.
constexpr uint16_t kStaticWindowFrames = 100;  // 2 seconds at 50 Hz
constexpr uint16_t kStaticSpanCounts = 4;

}  // namespace smartsol

