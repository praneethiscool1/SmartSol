#include <Arduino.h>

#include "board_config.h"

namespace {

using namespace smartsol;

struct ChannelWindow {
  uint16_t minimum = kAdcCodeMax;
  uint16_t maximum = kAdcCodeMin;
};

uint16_t baseline[kSensorCount] = {0};
uint16_t values[kSensorCount] = {0};
ChannelWindow windows[kSensorCount];

uint32_t sequenceNumber = 0;
uint32_t nextSampleAtMs = 0;
uint16_t staticMask = 0;
uint16_t windowFrameCount = 0;
bool streaming = true;

void validateConfiguration() {
  if (kMuxSignalPin < 0) {
    Serial.println(F("# ERROR: kMuxSignalPin is not configured."));
    while (true) {
      delay(1000);
    }
  }

  for (uint8_t i = 0; i < kMuxAddressBitCount; ++i) {
    if (kMuxSelectPins[i] < 0) {
      Serial.println(F("# ERROR: multiplexer select pin is invalid."));
      while (true) {
        delay(1000);
      }
    }
    if (kMuxSelectPins[i] == kMuxSignalPin ||
        (kMuxEnablePin >= 0 && kMuxSelectPins[i] == kMuxEnablePin)) {
      Serial.println(F("# ERROR: multiplexer pins conflict with signal/enable pin."));
      while (true) {
        delay(1000);
      }
    }
    for (uint8_t j = i + 1; j < kMuxAddressBitCount; ++j) {
      if (kMuxSelectPins[i] == kMuxSelectPins[j]) {
        Serial.println(F("# ERROR: duplicate multiplexer select pins."));
        while (true) {
          delay(1000);
        }
      }
    }
  }

  if (kMuxEnablePin >= 0 && kMuxEnablePin == kMuxSignalPin) {
    Serial.println(F("# ERROR: multiplexer enable conflicts with ADC signal pin."));
    while (true) {
      delay(1000);
    }
  }
}

void selectMuxChannel(uint8_t channel) {
  for (uint8_t bit = 0; bit < kMuxAddressBitCount; ++bit) {
    digitalWrite(kMuxSelectPins[bit], (channel >> bit) & 0x01U);
  }
}

uint16_t medianOfFive(uint16_t samples[5]) {
  for (uint8_t i = 1; i < 5; ++i) {
    const uint16_t key = samples[i];
    int8_t j = i - 1;
    while (j >= 0 && samples[j] > key) {
      samples[j + 1] = samples[j];
      --j;
    }
    samples[j + 1] = key;
  }
  return samples[2];
}

uint16_t readMuxChannel(uint8_t channel) {
  selectMuxChannel(channel);
  delayMicroseconds(kMuxSettleUs);

  // First conversion can retain charge from the preceding mux channel.
  (void)analogRead(kMuxSignalPin);

  uint16_t samples[5];
  static_assert(kReadsPerChannel == 5,
                "medianOfFive must be updated if kReadsPerChannel changes");
  for (uint8_t i = 0; i < kReadsPerChannel; ++i) {
    samples[i] = static_cast<uint16_t>(analogRead(kMuxSignalPin));
  }
  return medianOfFive(samples);
}

void readFrame(uint16_t destination[kSensorCount]) {
  for (uint8_t channel = 0; channel < kSensorCount; ++channel) {
    destination[channel] = readMuxChannel(channel);
  }
}

void resetStaticWindows() {
  windowFrameCount = 0;
  staticMask = 0;
  for (uint8_t channel = 0; channel < kSensorCount; ++channel) {
    windows[channel].minimum = kAdcCodeMax;
    windows[channel].maximum = kAdcCodeMin;
  }
}

void updateStaticMask(const uint16_t frame[kSensorCount]) {
  for (uint8_t channel = 0; channel < kSensorCount; ++channel) {
    windows[channel].minimum = min(windows[channel].minimum, frame[channel]);
    windows[channel].maximum = max(windows[channel].maximum, frame[channel]);
  }

  ++windowFrameCount;
  if (windowFrameCount < kStaticWindowFrames) {
    return;
  }

  uint16_t nextMask = 0;
  for (uint8_t channel = 0; channel < kSensorCount; ++channel) {
    const uint16_t span = windows[channel].maximum - windows[channel].minimum;
    if (span <= kStaticSpanCounts) {
      nextMask |= (1U << channel);
    }
  }
  staticMask = nextMask;

  // Begin a fresh observation window for the next two seconds.
  windowFrameCount = 0;
  for (uint8_t channel = 0; channel < kSensorCount; ++channel) {
    windows[channel].minimum = kAdcCodeMax;
    windows[channel].maximum = kAdcCodeMin;
  }
}

uint16_t nearRailMask(const uint16_t frame[kSensorCount]) {
  uint16_t mask = 0;
  for (uint8_t channel = 0; channel < kSensorCount; ++channel) {
    if (frame[channel] <= kNearRailMargin ||
        frame[channel] >= kAdcCodeMax - kNearRailMargin) {
      mask |= (1U << channel);
    }
  }
  return mask;
}

void emitHeader() {
  Serial.println(F("# SmartSol Phase 1 raw acquisition"));
  Serial.println(F("# Raw ADC codes only; no calibrated pressure is reported."));
  Serial.printf("# config,sample_hz=%lu,adc_pin=%d,settle_us=%u,reads_per_channel=%u\n",
                1000UL / kSamplePeriodMs, kMuxSignalPin, kMuxSettleUs,
                kReadsPerChannel);
  Serial.println(F("# hardware,ESP32-S3-DevKitC-1,CD74HC4067M,MCP6001"));
  Serial.println(F("# map,ch0=heel_medial,ch1=heel_lateral,ch2=midfoot_lateral,ch3=mth1,ch4=mth2_3,ch5=mth5,ch6=big_toe,ch7=toes_2_4"));
  Serial.println(F("# Commands: b=re-baseline unloaded insole, p=pause/resume, ?=help"));
  Serial.print(F("timestamp_ms,sequence"));
  for (uint8_t channel = 0; channel < kSensorCount; ++channel) {
    Serial.print(',');
    Serial.print(kChannelLabels[channel]);
  }
  Serial.println(F(",near_rail_mask,static_mask"));
}

void calibrateUnloadedBaseline() {
  Serial.printf("# BASELINE_BEGIN,frames=%u; keep the insole unloaded and still.\n",
                kBaselineFrames);

  uint32_t sums[kSensorCount] = {0};
  uint16_t frame[kSensorCount] = {0};
  for (uint16_t frameIndex = 0; frameIndex < kBaselineFrames; ++frameIndex) {
    readFrame(frame);
    for (uint8_t channel = 0; channel < kSensorCount; ++channel) {
      sums[channel] += frame[channel];
    }
    delay(kSamplePeriodMs);
  }

  Serial.print(F("# BASELINE,"));
  for (uint8_t channel = 0; channel < kSensorCount; ++channel) {
    baseline[channel] = sums[channel] / kBaselineFrames;
    Serial.print(baseline[channel]);
    Serial.print(channel == kSensorCount - 1 ? '\n' : ',');
  }
  resetStaticWindows();
  nextSampleAtMs = millis();
}

void emitDataFrame() {
  readFrame(values);
  updateStaticMask(values);
  const uint16_t railMask = nearRailMask(values);

  Serial.printf("%lu,%lu", millis(), sequenceNumber++);
  for (uint8_t channel = 0; channel < kSensorCount; ++channel) {
    Serial.printf(",%u", values[channel]);
  }
  Serial.printf(",0x%02X,0x%02X\n", railMask, staticMask);
}

void printHelp() {
  Serial.println(F("# b: collect a new 1.6-second unloaded baseline"));
  Serial.println(F("# p: pause or resume data streaming"));
  Serial.println(F("# ?: print this help"));
}

void handleSerialCommands() {
  while (Serial.available() > 0) {
    const char command = static_cast<char>(Serial.read());
    switch (command) {
      case 'b':
      case 'B':
        calibrateUnloadedBaseline();
        break;
      case 'p':
      case 'P':
        streaming = !streaming;
        Serial.printf("# STREAMING,%s\n", streaming ? "ON" : "OFF");
        break;
      case '?':
        printHelp();
        break;
      case '\r':
      case '\n':
        break;
      default:
        Serial.printf("# Unknown command: %c (send ? for help)\n", command);
        break;
    }
  }
}

}  // namespace

void setup() {
  Serial.begin(kSerialBaud);
  delay(250);

  validateConfiguration();
  for (uint8_t bit = 0; bit < kMuxAddressBitCount; ++bit) {
    pinMode(kMuxSelectPins[bit], OUTPUT);
    digitalWrite(kMuxSelectPins[bit], LOW);
  }
  if (kMuxEnablePin >= 0) {
    pinMode(kMuxEnablePin, OUTPUT);
    digitalWrite(kMuxEnablePin, LOW);  // CD74HC4067 enable is active LOW.
  }

  pinMode(kMuxSignalPin, INPUT);
  analogReadResolution(12);
  analogSetPinAttenuation(kMuxSignalPin, ADC_11db);

  emitHeader();
  calibrateUnloadedBaseline();
  nextSampleAtMs = millis();
}

void loop() {
  handleSerialCommands();
  if (!streaming) {
    delay(5);
    return;
  }

  const uint32_t now = millis();
  if (static_cast<int32_t>(now - nextSampleAtMs) < 0) {
    return;
  }

  emitDataFrame();
  nextSampleAtMs += kSamplePeriodMs;
  // Avoid a long catch-up burst if serial output or a debugger delayed a frame.
  if (static_cast<int32_t>(now - nextSampleAtMs) >= 0) {
    nextSampleAtMs = now + kSamplePeriodMs;
  }
}

