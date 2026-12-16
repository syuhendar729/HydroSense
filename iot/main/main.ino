// Program utama ESP32 HydroSense: inisialisasi modul, proses perintah BLE, dan loop sensor.
#include <Arduino.h>
#include <Preferences.h>
#include <ctype.h>
#include <string.h>

#include "ble_link.h"
#include "config.h"
#include "drink_log.h"
#include "scale_manager.h"

namespace {

Preferences prefs;

// Membuang spasi di awal dan akhir string perintah.
char* trimWhitespace(char* text) {
  size_t len = strlen(text);
  while (len > 0 && isspace((unsigned char)text[len - 1])) {
    len--;
    text[len] = '\0';
  }
  while (*text && isspace((unsigned char)*text)) {
    text++;
  }
  return text;
}

// Menjalankan perintah kontrol dari Serial atau BLE.
void handleCommand(char* rawCmd) {
  char* cmd = trimWhitespace(rawCmd);
  if (!*cmd) {
    return;
  }

  if (strcasecmp(cmd, "T") == 0 || strcasecmp(cmd, "TARE") == 0) {
    tareScale();
  } else if (strcasecmp(cmd, "CAL") == 0) {
    calibrateScale(FULL_BOTTLE_G);
  } else if (strcasecmp(cmd, "RESETCAL") == 0) {
    resetCalibration();
  } else if (strcasecmp(cmd, "STATUS") == 0) {
    publishWeight();
  } else if (strncasecmp(cmd, "SYNC:", 5) == 0) {
    uint32_t seq = strtoul(cmd + 5, nullptr, 10);
    syncDrinkLog(seq);
  } else if (strncasecmp(cmd, "TIME:", 5) == 0) {
    uint32_t epoch = strtoul(cmd + 5, nullptr, 10);
    setEpochTime(epoch);
  }
}

// Mengatur pola kedip LED sesuai status koneksi BLE dan error sensor.
void updateLed() {
  static uint32_t lastToggle = 0;
  static bool     ledOn      = false;

  if (isBleConnected() && !isScaleError()) {
    ledOn = false;
    digitalWrite(PIN_LED, LOW);
    return;
  }

  uint32_t interval = LED_BLINK_MS;
  if (isScaleError()) {
    interval = LED_ERROR_BLINK_MS;
  }

  uint32_t now = millis();
  if (now - lastToggle >= interval) {
    lastToggle = now;
    ledOn      = !ledOn;
    digitalWrite(PIN_LED, ledOn ? HIGH : LOW);
  }
}

} // namespace

void setup() {
  pinMode(PIN_LED, OUTPUT);

  prefs.begin(PREFS_NAMESPACE, false);
  uint32_t bootId = prefs.getULong("boot", 0) + 1;
  prefs.putULong("boot", bootId);

  initDrinkLog(bootId);
  setupScale(prefs);
  setupBle();
}

void loop() {
  char bleCmd[CMD_MAX_LEN];
  while (popBleCommand(bleCmd, sizeof(bleCmd))) {
    handleCommand(bleCmd);
  }

  static uint32_t lastRead = 0;
  uint32_t now = millis();
  if (now - lastRead >= READ_MS) {
    lastRead = now;
    pollScale();
  }

  updateLed();
}
