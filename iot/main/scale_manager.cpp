// Implementasi pembacaan HX711 langsung, kalibrasi 2 titik, dan deteksi minum.
#include "scale_manager.h"
#include "ble_link.h"
#include "config.h"
#include "drink_log.h"

#include <HX711.h>

namespace {

HX711 scale;

float currentWeightGrams      = 0.0f;
float previousWeightGrams     = 0.0f;
float baselineWeightGrams     = 0.0f;
long  initialEmptyOffset      = 0;
int   consecutiveStableReads  = 0;
int   consecutiveReadFailures = 0;

bool hasBaselineWeight   = false;
bool isDrinkEventHandled = false;
bool isWeightStable      = false;
bool isBottleLifted      = false;
bool hasSensorError      = false;

// Membandingkan berat stabil terbaru dengan baseline untuk mendeteksi minum atau isi ulang.
void evaluateDrinkEvent(float stableWeightGrams) {
  if (!hasBaselineWeight) {
    baselineWeightGrams = stableWeightGrams;
    hasBaselineWeight   = true;
    return;
  }

  float weightDelta = stableWeightGrams - baselineWeightGrams;
  if (weightDelta <= -MIN_DRINK_GRAMS) {
    emitDrink(stableWeightGrams, (int32_t)weightDelta);
    baselineWeightGrams = stableWeightGrams;
  } else if (weightDelta >= MIN_DRINK_GRAMS) {
    baselineWeightGrams = stableWeightGrams;
  }
}

// Mereset skala ke DEFAULT_SCALE dan melakukan tare ke titik nol saat ini.
void resetAndTareSensor() {
  scale.set_scale(DEFAULT_SCALE);
  scale.tare(HX711_SAMPLE_COUNT);
}

// Menyetel ulang seluruh state pembacaan berat dan stabilitas.
void resetReadingState(float weightGrams, bool baselineReady) {
  currentWeightGrams     = weightGrams;
  previousWeightGrams    = weightGrams;
  baselineWeightGrams    = weightGrams;
  hasBaselineWeight      = baselineReady;
  isBottleLifted         = false;
  consecutiveStableReads = 0;
  isDrinkEventHandled    = false;
}

} // namespace

void setupScale() {
  scale.begin(PIN_HX711_DT, PIN_HX711_SCK);
  scale.set_scale(DEFAULT_SCALE);

  unsigned long tareStartMs = millis();
  while (!scale.is_ready() && (millis() - tareStartMs < BOOT_TARE_TIMEOUT_MS)) {
    delay(10);
  }

  if (scale.is_ready()) {
    scale.tare(HX711_SAMPLE_COUNT);
    initialEmptyOffset = scale.get_offset();
  }
}

bool isScaleError() {
  return hasSensorError;
}

void publishWeight() {
  int stableFlag = 0;
  if (isWeightStable) {
    stableFlag = 1;
  }

  int liftedFlag = 0;
  if (isBottleLifted) {
    liftedFlag = 1;
  }

  int errorFlag = 0;
  if (hasSensorError) {
    errorFlag = 1;
  }

  char statusPayload[48];
  snprintf(statusPayload, sizeof(statusPayload), "W:%.1f,S:%d,L:%d,E:%d",
           currentWeightGrams,
           stableFlag,
           liftedFlag,
           errorFlag);
  sendBleStatus(statusPayload);
}

void tareScale() {
  if (!scale.wait_ready_timeout(CAL_WAIT_TIMEOUT_MS)) {
    sendBleStatus("TARE_FAIL");
    return;
  }

  resetAndTareSensor();
  resetReadingState(0.0f, true);

  sendBleStatus("TARE_OK");
  delay(20);
  publishWeight();
}

void calibrateScale() {
  if (!scale.wait_ready_timeout(CAL_WAIT_TIMEOUT_MS)) {
    sendBleStatus("CAL_FAIL");
    return;
  }

  float fullBottleMl = scale.get_units(HX711_SAMPLE_COUNT);
  if (fullBottleMl <= 0.0f) {
    sendBleStatus("CAL_FAIL");
    return;
  }

  resetReadingState(fullBottleMl, true);

  char calPayload[32];
  snprintf(calPayload, sizeof(calPayload), "CAL_OK:%.1f", fullBottleMl);
  sendBleStatus(calPayload);
  delay(20);
  publishWeight();
}

void resetCalibration() {
  if (scale.wait_ready_timeout(CAL_WAIT_TIMEOUT_MS)) {
    resetAndTareSensor();
    initialEmptyOffset = scale.get_offset();
  } else {
    scale.set_scale(DEFAULT_SCALE);
    scale.set_offset(initialEmptyOffset);
  }

  resetReadingState(0.0f, false);

  sendBleStatus("RESETCAL_OK");
  delay(20);
  publishWeight();
}

void pollScale() {
  if (!scale.is_ready()) {
    consecutiveReadFailures++;
    if (consecutiveReadFailures >= SENSOR_FAIL_LIMIT && !hasSensorError) {
      hasSensorError = true;
      if (isBleConnected()) {
        publishWeight();
      }
    }
    return;
  }

  consecutiveReadFailures = 0;
  hasSensorError          = false;

  float measuredGrams = scale.get_units(HX711_SAMPLE_COUNT);

  if (measuredGrams < LIFT_THRESHOLD_GRAMS) {
    isBottleLifted         = true;
    isWeightStable         = false;
    consecutiveStableReads = 0;
    isDrinkEventHandled    = false;
    currentWeightGrams     = 0.0f;
    previousWeightGrams    = measuredGrams;

    if (isBleConnected()) {
      publishWeight();
    }
    return;
  }

  isBottleLifted = false;
  if (measuredGrams < 0.0f) {
    currentWeightGrams = 0.0f;
  } else {
    currentWeightGrams = measuredGrams;
  }

  if (fabs(measuredGrams - previousWeightGrams) <= STABLE_TOLERANCE_GRAMS) {
    consecutiveStableReads++;
    isWeightStable = (consecutiveStableReads >= STABLE_READS_REQUIRED);
    if (isWeightStable && !isDrinkEventHandled) {
      isDrinkEventHandled = true;
      evaluateDrinkEvent(currentWeightGrams);
    }
  } else {
    consecutiveStableReads = 0;
    isWeightStable         = false;
    isDrinkEventHandled    = false;
  }

  previousWeightGrams = measuredGrams;

  if (isBleConnected()) {
    publishWeight();
  }
}
