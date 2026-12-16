// Implementasi pembacaan HX711 dengan filter EMA, kalibrasi 2 titik, dan deteksi minum.
#include "scale_manager.h"
#include "ble_link.h"
#include "config.h"
#include "drink_log.h"

#include <HX711.h>

namespace {

HX711        scale;
Preferences* prefs = nullptr;

float currentG    = 0.0f;
float prevG       = 0.0f;
float baseG       = 0.0f;
float smoothG     = 0.0f;
int      stableCount   = 0;
int      failCount     = 0;
uint32_t settleUntilMs = 0;

bool hasBase       = false;
bool hasSmooth     = false;
bool stableHandled = false;
bool isStable      = false;
bool isLifted      = false;
bool wasLifted     = false;
bool sensorErr     = false;

// Menyimpan faktor scale dan offset ke memori non-volatil.
void saveCalibration() {
  if (!prefs) {
    return;
  }
  prefs->putFloat("scale", scale.get_scale());
  prefs->putLong("offset", scale.get_offset());
}

// Memuat faktor scale dan offset dari memori non-volatil.
void loadCalibration() {
  float s = DEFAULT_SCALE;
  long  o = 0;

  if (prefs) {
    s = prefs->getFloat("scale", DEFAULT_SCALE);
    o = prefs->getLong("offset", 0);
  }
  if (fabs(s) < 1e-6f) {
    s = DEFAULT_SCALE;
  }

  scale.set_scale(s);
  scale.set_offset(o);
}

// Membandingkan berat stabil terbaru dengan baseline untuk mendeteksi minum/isi ulang.
void checkDrink(float g) {
  if (!hasBase) {
    baseG     = g;
    hasBase   = true;
    wasLifted = false;
    return;
  }

  float delta = g - baseG;
  if (delta <= -MIN_DRINK_G) {
    emitDrink(g, (int32_t)delta);
    baseG = g;
  } else if (delta >= MIN_DRINK_G) {
    baseG = g;
  }

  wasLifted = false;
}

} // namespace

void setupScale(Preferences& prefsRef) {
  prefs = &prefsRef;
  scale.begin(PIN_HX711_DT, PIN_HX711_SCK);
  loadCalibration();

  if (!prefs->getBool("cal_done", false)) {
    unsigned long start = millis();
    while (!scale.is_ready() && (millis() - start < BOOT_TARE_TIMEOUT_MS)) {
      delay(10);
    }

    if (scale.is_ready()) {
      scale.tare(TARE_SAMPLES);
    }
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

  scale.tare(TARE_SAMPLES);
  if (prefs) {
    prefs->putBool("cal_done", true);
  }
  saveCalibration();

  currentG      = 0.0f;
  prevG         = 0.0f;
  baseG         = 0.0f;
  smoothG       = 0.0f;
  hasBase       = true;
  hasSmooth     = true;
  isLifted      = false;
  wasLifted     = false;
  settleUntilMs = 0;
  stableCount   = 0;
  stableHandled = false;

  sendBleStatus("TARE_OK");
  delay(20);
  publishWeight();
}

void calibrateScale(float knownG) {
  if (knownG <= 0.0f || !scale.wait_ready_timeout(CAL_WAIT_TIMEOUT_MS)) {
    sendBleStatus("CAL_FAIL");
    return;
  }

  float prevScale = scale.get_scale();
  scale.set_scale(1.0f);
  float raw = scale.get_units(CAL_SAMPLES);

  // Cegah pembagian dengan nol jika selisih raw terlalu kecil.
  if (fabs(raw) < 1.0f) {
    scale.set_scale(prevScale);
    sendBleStatus("CAL_FAIL");
    return;
  }

  scale.set_scale(raw / knownG);
  if (prefs) {
    prefs->putBool("cal_done", true);
  }
  saveCalibration();

  currentG      = knownG;
  prevG         = knownG;
  baseG         = knownG;
  smoothG       = knownG;
  hasBase       = true;
  hasSmooth     = true;
  isLifted      = false;
  wasLifted     = false;
  settleUntilMs = 0;
  stableCount   = 0;
  stableHandled = false;

  sendBleStatus("CAL_OK");
  delay(20);
  publishWeight();
}

void resetCalibration() {
  if (prefs) {
    prefs->putBool("cal_done", false);
  }

  scale.set_scale(DEFAULT_SCALE);
  scale.set_offset(0);
  saveCalibration();

  hasBase       = false;
  hasSmooth     = false;
  isLifted      = false;
  wasLifted     = false;
  settleUntilMs = 0;
  stableCount   = 0;
  stableHandled = false;

  sendBleStatus("RESETCAL_OK");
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

  // Gunakan 1 sampel non-blocking lalu haluskan dengan filter EMA.
  float rawG = scale.get_units(1);
  if (hasSmooth) {
    smoothG = (EMA_ALPHA * rawG) + ((1.0f - EMA_ALPHA) * smoothG);
  } else {
    smoothG   = rawG;
    hasSmooth = true;
  }

  // Jika pembacaan turun di bawah ambang angkat, tahan baseline tanpa deteksi minum.
  if (smoothG < LIFT_THRESHOLD_G) {
    isLifted      = true;
    wasLifted     = true;
    isStable      = false;
    stableCount   = 0;
    stableHandled = false;
    currentG      = 0.0f;
    prevG         = smoothG;

    if (isBleConnected()) {
      publishWeight();
    }
    return;
  }

  // Reset jeda stabilisasi saat botol baru diletakkan kembali dari kondisi diangkat.
  uint32_t now = millis();
  if (isLifted) {
    isLifted      = false;
    settleUntilMs = now + SETTLE_MS;
    isStable      = false;
    stableCount   = 0;
    stableHandled = false;
  }

  // Abaikan lonjakan tekanan tangan selama masa stabilisasi setelah botol diletakkan.
  if ((int32_t)(now - settleUntilMs) < 0) {
    prevG = smoothG;
    return;
  }

  if (smoothG < 0.0f) {
    currentG = 0.0f;
  } else {
    currentG = smoothG;
  }

  if (fabs(smoothG - prevG) <= STABLE_BAND_G) {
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

  prevG = smoothG;

  if (isBleConnected()) {
    publishWeight();
  }
}
