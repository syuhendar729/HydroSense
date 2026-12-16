// Program utama ESP32 HydroSense: inisialisasi modul, proses perintah BLE, dan loop sensor.
#include <Arduino.h>
#include <Preferences.h>
#include <string.h>

#include "ble_link.h"
#include "config.h"
#include "drink_log.h"
#include "scale_manager.h"

namespace {

Preferences preferences;

// Menjalankan perintah kontrol dari aplikasi BLE.
void handleCommand(const char* command) {
  if (!command || !*command) {
    return;
  }

  if (strcasecmp(command, "TARE") == 0) {
    tareScale();
  } else if (strcasecmp(command, "CAL") == 0) {
    calibrateScale();
  } else if (strcasecmp(command, "RESETCAL") == 0) {
    resetCalibration();
  } else if (strcasecmp(command, "STATUS") == 0) {
    publishWeight();
  } else if (strncasecmp(command, "SETCAL:", 7) == 0) {
    char* comma = strchr(command + 7, ',');
    if (comma) {
      *comma = '\0';
      long  savedOffset = strtol(command + 7, nullptr, 10);
      float savedScale  = strtof(comma + 1, nullptr);
      applySavedCalibration(savedOffset, savedScale);
    }
  } else if (strncasecmp(command, "SYNC:", 5) == 0) {
    uint32_t lastSequence = strtoul(command + 5, nullptr, 10);
    syncDrinkLog(lastSequence);
  } else if (strncasecmp(command, "TIME:", 5) == 0) {
    uint32_t epochSeconds = strtoul(command + 5, nullptr, 10);
    setEpochTime(epochSeconds);
  }
}

// Mengatur pola kedip LED sesuai status koneksi BLE dan error sensor.
void updateLedIndicator() {
  static uint32_t lastToggleMs = 0;
  static bool     isLedOn      = false;

  if (isBleConnected() && !isScaleError()) {
    isLedOn = false;
    digitalWrite(PIN_LED, LOW);
    return;
  }

  uint32_t blinkIntervalMs = LED_BLINK_INTERVAL_MS;
  if (isScaleError()) {
    blinkIntervalMs = LED_ERROR_BLINK_INTERVAL_MS;
  }

  uint32_t currentMs = millis();
  if (currentMs - lastToggleMs >= blinkIntervalMs) {
    lastToggleMs = currentMs;
    isLedOn      = !isLedOn;
    if (isLedOn) {
      digitalWrite(PIN_LED, HIGH);
    } else {
      digitalWrite(PIN_LED, LOW);
    }
  }
}

} // namespace

void setup() {
  pinMode(PIN_LED, OUTPUT);

  preferences.begin(PREFS_NAMESPACE, false);
  uint32_t bootId = preferences.getULong("boot", 0) + 1;
  preferences.putULong("boot", bootId);

  initDrinkLog(bootId);
  setupScale(preferences);
  setupBle();
}

void loop() {
  char bleCommand[COMMAND_MAX_LENGTH];
  while (popBleCommand(bleCommand, sizeof(bleCommand))) {
    handleCommand(bleCommand);
  }

  static uint32_t lastSensorReadMs = 0;
  uint32_t currentMs = millis();
  if (currentMs - lastSensorReadMs >= SENSOR_READ_INTERVAL_MS) {
    lastSensorReadMs = currentMs;
    pollScale();
  }

  updateLedIndicator();
}
