#include <Arduino.h>
#include <HX711.h>
#include <Preferences.h>
#include <BLEDevice.h>
#include <BLEServer.h>
#include <BLEUtils.h>
#include <BLE2902.h>

// ===================== PIN & PARAMETER =====================
#define PIN_HX711_DT   18
#define PIN_HX711_SCK  19
#define PIN_LED        23

const float DEFAULT_SCALE  = 500.0f;  // faktor kalibrasi awal
const int   WIN_SIZE       = 10;      // jumlah sampel median (~1 detik @10 Hz)
const float STABLE_BAND_G  = 3.0f;    // batas selisih max-min agar stabil
const int   STABLE_NEED    = 10;      // jumlah jendela stabil berturut-turut
const float MIN_EVENT_G    = 10.0f;   // perubahan minimal dianggap event
const float MAX_DRINK_G    = 500.0f;  // minum > batas ini -> PERLU_KONFIRMASI
const float MAX_WEIGHT_G   = 1500.0f; // batas berat maksimum
const float LIFT_G         = -50.0f;  // di bawah ini = tumbler diangkat

// ===================== BLE UUID =====================
#define SERVICE_UUID   "7a9c0001-4e2b-4d8f-9a1c-5f3e8b2d1000"
#define CHAR_STATUS    "7a9c0002-4e2b-4d8f-9a1c-5f3e8b2d1000"
#define CHAR_LOG       "7a9c0003-4e2b-4d8f-9a1c-5f3e8b2d1000"
#define CHAR_CONTROL   "7a9c0004-4e2b-4d8f-9a1c-5f3e8b2d1000"

// ===================== OBJEK & STATE =====================
HX711 scale;
Preferences prefs;
BLECharacteristic *chStatus = nullptr, *chLog = nullptr;

volatile bool bleConnected = false;
const int CMD_Q_SIZE = 8;
String cmdQueue[CMD_Q_SIZE];
int cmdHead = 0, cmdTail = 0, cmdCount = 0;
portMUX_TYPE cmdMux = portMUX_INITIALIZER_UNLOCKED;

enum EventType : uint8_t { EV_MINUM, EV_ISI_ULANG, EV_ANOMALI, EV_PERLU_KONFIRMASI };
const char* EV_NAME[] = { "MINUM", "ISI_ULANG", "ANOMALI", "PERLU_KONFIRMASI" };

struct Record {
  uint32_t seq, ts;
  float weight_g;
  int32_t delta_ml;
  uint8_t type;
};

const int BUF_SIZE = 64;
Record recBuf[BUF_SIZE];
uint32_t nextSeq = 1, bootId = 0, epochOffset = 0;

float win[WIN_SIZE];
int winIdx = 0, winCount = 0, stableCount = 0, failCount = 0;
bool stableHandled = false, hasBaseline = false, isStable = false, isLifted = false, sensorError = false;
float baselineG = 0.0f, preLiftG = 0.0f, currentG = 0.0f;

// ===================== UTILITAS =====================
uint32_t nowSec() { return epochOffset + (millis() / 1000); }

void resetWindow(bool clearBase = true) {
  winIdx = winCount = stableCount = 0;
  stableHandled = isStable = isLifted = false;
  if (clearBase) hasBaseline = false;
}

void notifyBLE(BLECharacteristic* ch, const String& msg) {
  if (bleConnected && ch) {
    ch->setValue(msg.c_str());
    ch->notify();
  }
}

void publishRealtimeStatus() {
  char b[64];
  snprintf(b, sizeof(b), "W:%.1f,S:%d,L:%d,E:%d", currentG, isStable, isLifted, sensorError);
  Serial.println(b);
  notifyBLE(chStatus, String(b));
}

void saveCal() {
  prefs.putFloat("scale", scale.get_scale());
  prefs.putLong("offset", scale.get_offset());
}

void loadCal() {
  float s = prefs.getFloat("scale", DEFAULT_SCALE);
  long  o = prefs.getLong("offset", 0);
  if (fabs(s) < 1e-6f) s = DEFAULT_SCALE;
  scale.set_scale(s);
  scale.set_offset(o);
  Serial.printf("[CAL] scale=%.4f offset=%ld\n", s, o);
}

// ===================== KALIBRASI & LOG =====================
void doTare() {
  if (!scale.wait_ready_timeout(1000)) {
    Serial.println("[TARE] FAIL");
    notifyBLE(chStatus, "TARE_FAIL");
    return;
  }
  scale.tare(20);
  saveCal();
  resetWindow(true);
  Serial.printf("[TARE] OK offset=%ld\n", scale.get_offset());
  notifyBLE(chStatus, "TARE_OK");
}

void doCalibrate(float knownG) {
  if (knownG <= 0.0f || !scale.wait_ready_timeout(1000)) {
    Serial.println("[CAL] FAIL");
    notifyBLE(chStatus, "CAL_FAIL");
    return;
  }
  float prevScale = scale.get_scale();
  scale.set_scale(1.0f);
  float diff = scale.get_units(20);
  if (fabs(diff) < 100.0f) {
    scale.set_scale(prevScale);
    Serial.println("[CAL] FAIL");
    notifyBLE(chStatus, "CAL_FAIL");
    return;
  }
  scale.set_scale(diff / knownG);
  saveCal();
  resetWindow(true);
  Serial.printf("[CAL] OK scale=%.4f\n", scale.get_scale());
  notifyBLE(chStatus, "CAL_OK");
}

void doResetCal() {
  scale.set_scale(DEFAULT_SCALE);
  scale.set_offset(0);
  saveCal();
  resetWindow(true);
  Serial.println("[CAL] RESET");
  notifyBLE(chStatus, "RESETCAL_OK");
}

String fmtRecord(const Record& r) {
  uint32_t ts = (r.ts < 1000000000UL) ? (r.ts + epochOffset) : r.ts;
  char buf[96];
  snprintf(buf, sizeof(buf), "%lu,%lu,%.1f,%ld,%s,%lu",
           (unsigned long)r.seq, (unsigned long)ts, r.weight_g,
           (long)r.delta_ml, EV_NAME[r.type], (unsigned long)bootId);
  return String(buf);
}

void addRecord(EventType type, float weightG, int32_t deltaMl) {
  Record r = { nextSeq++, nowSec(), weightG, deltaMl, (uint8_t)type };
  recBuf[r.seq % BUF_SIZE] = r;
  String s = fmtRecord(r);
  Serial.println("[EVENT] " + s);
  notifyBLE(chLog, s);
}

void syncFrom(uint32_t lastSeq) {
  uint32_t start = (nextSeq > BUF_SIZE) ? (nextSeq - BUF_SIZE) : 1;
  if (lastSeq + 1 > start) start = lastSeq + 1;
  for (uint32_t s = start; s < nextSeq; s++) {
    notifyBLE(chLog, fmtRecord(recBuf[s % BUF_SIZE]));
    delay(25);
  }
  notifyBLE(chStatus, "SYNC_DONE");
}

// ===================== LOGIKA ANGKAT & MINUM =====================
void checkEvent(float g) {
  if (g < LIFT_G) {
    if (!isLifted && hasBaseline) preLiftG = baselineG;
    isLifted = true;
    return;
  }

  if (g > MAX_WEIGHT_G) {
    isLifted = false;
    addRecord(EV_ANOMALI, g, 0);
    baselineG = g;
    hasBaseline = true;
    return;
  }

  if (isLifted) {
    isLifted = false;
    if (!hasBaseline) {
      baselineG = g;
      hasBaseline = true;
      return;
    }
    float delta = g - preLiftG;
    if (fabs(delta) >= MIN_EVENT_G) {
      if (delta < 0.0f) {
        float drink = -delta;
        addRecord(drink > MAX_DRINK_G ? EV_PERLU_KONFIRMASI : EV_MINUM, g, (int32_t)delta);
      } else {
        addRecord(EV_ISI_ULANG, g, (int32_t)delta);
      }
    }
    baselineG = g;
    return;
  }

  if (!hasBaseline) {
    baselineG = g;
    hasBaseline = true;
    return;
  }

  float delta = g - baselineG;
  if (fabs(delta) >= MIN_EVENT_G) {
    if (delta < 0.0f) {
      float drink = -delta;
      addRecord(drink > MAX_DRINK_G ? EV_PERLU_KONFIRMASI : EV_MINUM, g, (int32_t)delta);
    } else {
      addRecord(EV_ISI_ULANG, g, (int32_t)delta);
    }
    baselineG = g;
  }
}

void sampleScale() {
  if (!scale.is_ready()) {
    if (++failCount >= 10 && !sensorError) {
      sensorError = true;
      publishRealtimeStatus();
    }
    return;
  }
  failCount = 0;
  sensorError = false;

  float g = scale.get_units(1);
  win[winIdx] = g;
  winIdx = (winIdx + 1) % WIN_SIZE;
  if (winCount < WIN_SIZE) winCount++;

  if (winCount < WIN_SIZE) {
    currentG = (fabs(g) < 3.0f) ? 0.0f : g;
    publishRealtimeStatus();
    return;
  }

  float s[WIN_SIZE];
  memcpy(s, win, sizeof(s));
  for (int i = 0; i < WIN_SIZE - 1; i++)
    for (int j = i + 1; j < WIN_SIZE; j++)
      if (s[j] < s[i]) { float t = s[i]; s[i] = s[j]; s[j] = t; }

  float med = (s[WIN_SIZE / 2 - 1] + s[WIN_SIZE / 2]) * 0.5f;
  float range = s[WIN_SIZE - 1] - s[0];
  currentG = (fabs(med) < 3.0f) ? 0.0f : med;

  if (range <= STABLE_BAND_G) stableCount++;
  else { stableCount = 0; stableHandled = false; }

  isStable = (stableCount >= STABLE_NEED);
  if (isStable && !stableHandled) {
    stableHandled = true;
    checkEvent(med);
  }

  publishRealtimeStatus();
}

// ===================== PERINTAH & BLE =====================
void runCmd(String c) {
  c.trim();
  if (!c.length()) return;
  String u = c; u.toUpperCase();

  if (u == "T" || u == "TARE") doTare();
  else if (u == "RESETCAL") doResetCal();
  else if (u.startsWith("CAL:")) doCalibrate(c.substring(4).toFloat());
  else if (u.startsWith("C") && isDigit(u[1])) doCalibrate(c.substring(1).toFloat());
  else if (u.startsWith("SYNC:")) syncFrom(strtoul(c.substring(5).c_str(), nullptr, 10));
  else if (u.startsWith("S") && isDigit(u[1])) syncFrom(strtoul(c.substring(1).c_str(), nullptr, 10));
  else if (u.startsWith("TIME:") || (u.startsWith("E") && isDigit(u[1]))) {
    String num = u.startsWith("TIME:") ? c.substring(5) : c.substring(1);
    uint32_t ep = strtoul(num.c_str(), nullptr, 10);
    if (ep > 0) epochOffset = ep - (millis() / 1000);
  }
  else if (u == "R") { hasBaseline = false; Serial.println("[BASE] reset"); }
}

class ServerCB : public BLEServerCallbacks {
  void onConnect(BLEServer*) override { bleConnected = true; }
  void onDisconnect(BLEServer*) override { bleConnected = false; BLEDevice::startAdvertising(); }
};

class ControlCB : public BLECharacteristicCallbacks {
  void onWrite(BLECharacteristic* c) override {
    String v = String(c->getValue().c_str());
    if (v.length()) {
      portENTER_CRITICAL(&cmdMux);
      if (cmdCount < CMD_Q_SIZE) {
        cmdQueue[cmdTail] = v;
        cmdTail = (cmdTail + 1) % CMD_Q_SIZE;
        cmdCount++;
      }
      portEXIT_CRITICAL(&cmdMux);
    }
  }
};

void setupBLE() {
  BLEDevice::init("HydroSense");
  BLEServer* srv = BLEDevice::createServer();
  srv->setCallbacks(new ServerCB());

  BLEService* svc = srv->createService(SERVICE_UUID);
  chStatus = svc->createCharacteristic(CHAR_STATUS, BLECharacteristic::PROPERTY_NOTIFY | BLECharacteristic::PROPERTY_READ);
  chStatus->addDescriptor(new BLE2902());

  chLog = svc->createCharacteristic(CHAR_LOG, BLECharacteristic::PROPERTY_NOTIFY | BLECharacteristic::PROPERTY_READ);
  chLog->addDescriptor(new BLE2902());

  BLECharacteristic* chCtrl = svc->createCharacteristic(CHAR_CONTROL, BLECharacteristic::PROPERTY_WRITE | BLECharacteristic::PROPERTY_WRITE_NR);
  chCtrl->setCallbacks(new ControlCB());

  svc->start();
  BLEAdvertising* adv = BLEDevice::getAdvertising();
  adv->addServiceUUID(SERVICE_UUID);
  adv->setScanResponse(true);
  BLEDevice::startAdvertising();
}

void updateLed() {
  static uint32_t last = 0;
  static bool led = false;
  uint32_t now = millis();
  uint32_t interval = sensorError ? 150 : (bleConnected ? 0 : 500);

  if (interval == 0) { digitalWrite(PIN_LED, HIGH); return; }
  if (now - last >= interval) { last = now; led = !led; digitalWrite(PIN_LED, led); }
}

// ===================== SETUP & LOOP =====================
void setup() {
  Serial.begin(115200);
  pinMode(PIN_LED, OUTPUT);
  digitalWrite(PIN_LED, LOW);

  prefs.begin("hydro", false);
  bootId = prefs.getULong("boot", 0) + 1;
  prefs.putULong("boot", bootId);

  scale.begin(PIN_HX711_DT, PIN_HX711_SCK);
  loadCal();
  setupBLE();
  Serial.println("Ready: t | c500 | s<seq> | e<epoch> | r");
}

void loop() {
  if (Serial.available()) runCmd(Serial.readStringUntil('\n'));
  while (true) {
    String nextCmd;
    portENTER_CRITICAL(&cmdMux);
    if (cmdCount > 0) {
      nextCmd = cmdQueue[cmdHead];
      cmdHead = (cmdHead + 1) % CMD_Q_SIZE;
      cmdCount--;
    }
    portEXIT_CRITICAL(&cmdMux);
    if (!nextCmd.length()) break;
    runCmd(nextCmd);
  }

  if (scale.is_ready()) {
    sampleScale();
  } else {
    static uint32_t lastErr = 0;
    if (millis() - lastErr >= 100) {
      lastErr = millis();
      sampleScale();
    }
  }

  updateLed();
}