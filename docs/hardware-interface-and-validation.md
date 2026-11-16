# Hardware interface and validation boundary

## Current software contract
The implemented `FirmwareCsvDecoder` accepts ASCII chunks containing the exact Phase 1 serial protocol already emitted by `firmware/src/main.cpp`:

```
timestamp_ms,sequence,heel_medial,heel_lateral,midfoot_lateral,mth1,mth2_3,mth5,big_toe,toes_2_4,near_rail_mask,static_mask
20,1,100,200,300,400,500,600,700,800,0x00,0x00
```

- Timestamp and sequence: unsigned 32-bit integers. Rollover is handled with modular differences; duplicate/backward records are rejected. Create a new decoder when a device reboots/reconnects.
- Eight ADC channels: integer 0–4095. These remain RAW ADC values, not normalized indices or pressure.
- Quality masks: unsigned eight-bit integers; both decimal and 0x-prefixed values are supported.
- Exact header and comment lines beginning # are ignored. Lines may be split across transport notifications. The buffer is bounded at 512 characters; an oversized line is discarded through the next newline.
- Gaps are counted from sequence numbers; malformed and out-of-order lines are counted separately. Do not interpolate raw packet loss silently.
- The app's local workbench exercises split chunks, missing sequences, duplicate packets and malformed input. It does not open a device connection.

## Transport boundary
The existing SensorDataSource interface separates acquisition from recording, storage and analysis. The simulator implements it. The BLE adapter deliberately reports unavailable: no UUIDs, BLE permissions, pairing behavior or advertised services have been fabricated.

When a board is assembled:
1. Confirm the schematic/board and run the existing phase-1 electrical and channel identity checks.
2. Capture serial CSV and exercise this decoder before adding wireless transport.
3. Agree and version BLE service UUIDs, characteristic properties, notification framing, MTU/chunking, reconnection rules and firmware identifiers.
4. Route transport chunks into a fresh decoder per connection. Preserve raw frames separately from normalized analytics.
5. Define a versioned per-channel unloaded/loaded-reference normalization procedure. Mapping ADC to 0–100 is engineering normalization, not pressure calibration. Do not divide by 4095 and label the result pressure.
6. Add hardware adapter tests for disconnects, resets, fragmentation, latency and throughput; verify against real packet captures.
7. Implement calibrated physical units only after measured sensor characterization, geometry and a documented calibration procedure support them.

## Physical acceptance gates
- Safe ADC voltages; stable supply and buffer; correct mux timing.
- Correct physical zone/channel identity.
- Unloaded noise, repeatability, loading/unloading hysteresis, saturation and drift characterized.
- Timestamp/sequence integrity and target sample rate measured on the board and phone.
- Real recording vs simulation labels verified across local history, exports and backend requests.
- Gait events compared with an appropriate independent reference. No clinical accuracy claims arise from synthetic tests.

Firmware and KiCad files were not changed for this software milestone.
