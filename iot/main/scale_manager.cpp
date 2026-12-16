// Implementasi pembacaan HX711 langsung (tanpa filter EMA), kalibrasi 2 titik, dan deteksi minum.
#include "scale_manager.h"
#include "ble_link.h"
#include "config.h"
#include "drink_log.h"

#include <HX711.h>

namespace {

HX711 scale;

float currentG    = 0.0f;
float prevG       = 0.0f;
float baseG       = 0.0f;
int   stableCount = 0;
int   failCount   = 0;

bool hasBase       = false;
bool stableHandled = false;
bool isStable      = false;
bool isLifted      = false;
bool sensorErr     = false;

// Membandingkan berat stabil terbaru dengan baseline untuk mendeteksi minum/isi ulang.
void checkDrink(float g) {
  if (!hasBase) {
    baseG   = g;
    hasBase = true;
    return;
  }

  float delta = g - baseG;
  if (delta <= -MIN_DRINK_G) {
    emitDrink(g, (int32_t)delta);
    baseG = g;
  } else if (delta >= MIN_DRINK_G) {
    baseG = g;
  }
}

// Mereset skala ke DEFAULT_SCALE dan melakukan tare awal.
void resetAndTareSensor() {
  scale.set_scale(DEFAULT_SCALE);
  scale.tare(HX711_SAMPLES);
}

} // namespace

void setupScale(Preferences& prefsRef) {
  (void)prefsRef;
  scale.begin(PIN_HX711_DT, PIN_HX711_SCK);
  scale.set_scale(DEFAULT_SCALE);

  unsigned long tareStart = millis();
  while (!scale.is_ready() && (millis() - tareStart < BOOT_TARE_TIMEOUT_MS)) {
    delay(10);
  }
  if (scale.is_ready()) {
    scale.tare(HX711_SAMPLES);
  }
}

bool isScaleError() {
  return sensorErr;
}

void publishWeight() {
  char buf[48];
  snprintf(buf, sizeof(buf), "W:%.1f,S:%d,L:%d,E:%d",
           currentG,
           isStable ? 1 : 0,
           isLifted ? 1 : 0,
           sensorErr ? 1 : 0);
  sendBleStatus(buf);
}

void tareScale() {
  if (!scale.wait_ready_timeout(CAL_WAIT_TIMEOUT_MS)) {
    sendBleStatus("TARE_FAIL");
    return;
  }

  resetAndTareSensor();

  currentG      = 0.0f;
  prevG         = 0.0f;
  baseG         = 0.0f;
  hasBase       = true;
  isLifted      = false;
  stableCount   = 0;
  stableHandled = false;

  sendBleStatus("TARE_OK");
  delay(20);
  publishWeight();
}

void calibrateScale() {
  if (!scale.wait_ready_timeout(CAL_WAIT_TIMEOUT_MS)) {
    sendBleStatus("CAL_FAIL");
    return;
  }

  float fullMl = scale.get_units(HX711_SAMPLES);
  if (fullMl < MIN_FULL_BOTTLE_G) {
    sendBleStatus("CAL_FAIL");
    return;
  }

  currentG      = fullMl;
  prevG         = fullMl;
  baseG         = fullMl;
  hasBase       = true;
  isLifted      = false;
  stableCount   = 0;
  stableHandled = false;

  char msg[32];
  snprintf(msg, sizeof(msg), "CAL_OK:%.1f", fullMl);
  sendBleStatus(msg);
  delay(20);
  publishWeight();
}

void resetCalibration() {
  if (scale.wait_ready_timeout(CAL_WAIT_TIMEOUT_MS)) {
    resetAndTareSensor();
  } else {
    scale.set_scale(DEFAULT_SCALE);
  }

  currentG      = 0.0f;
  prevG         = 0.0f;
  baseG         = 0.0f;
  hasBase       = false;
  isLifted      = false;
  stableCount   = 0;
  stableHandled = false;

  sendBleStatus("RESETCAL_OK");
  delay(20);
  publishWeight();
}

void pollScale() {
  if (!scale.is_ready()) {
    failCount++;
    if (failCount >= SENSOR_FAIL_LIMIT && !sensorErr) {
      sensorErr = true;
      if (isBleConnected()) {
        publishWeight();
      }
    }
    return;
  }

  failCount = 0;
  sensorErr = false;

  float berat = scale.get_units(HX711_SAMPLES);

  if (berat < LIFT_THRESHOLD_G) {
    isLifted      = true;
    isStable      = false;
    stableCount   = 0;
    stableHandled = false;
    currentG      = 0.0f;
    prevG         = berat;

    if (isBleConnected()) {
      publishWeight();
    }
    return;
  }

  isLifted = false;
  if (berat < 0.0f) {
    currentG = 0.0f;
  } else {
    currentG = berat;
  }

  if (fabs(berat - prevG) <= STABLE_BAND_G) {
    stableCount++;
    isStable = (stableCount >= STABLE_NEED);
    if (isStable && !stableHandled) {
      stableHandled = true;
      checkDrink(currentG);
    }
  } else {
    stableCount   = 0;
    isStable      = false;
    stableHandled = false;
  }

  prevG = berat;

  if (isBleConnected()) {
    publishWeight();
  }
}
