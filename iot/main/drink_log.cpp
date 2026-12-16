// Implementasi ring buffer catatan minum dan sinkronisasi offline ke BLE.
#include "drink_log.h"
#include "ble_link.h"
#include "config.h"

namespace {

struct Record {
  uint32_t seq;
  uint32_t ts;
  float    weightG;
  int32_t  deltaMl;
};

Record   recBuf[LOG_BUF_SIZE];
uint32_t nextSeq     = 1;
uint32_t bootId      = 0;
uint32_t epochOffset = 0;

// Mengembalikan timestamp saat ini dalam detik.
uint32_t nowSec() {
  return epochOffset + (millis() / 1000);
}

// Memformat satu record menjadi CSV: seq,ts,berat,delta_ml,MINUM,bootId.
void formatRecord(const Record& r, char* out, size_t outSize) {
  uint32_t ts = r.ts;
  if (ts < 1000000000UL) {
    ts += epochOffset;
  }

  snprintf(out, outSize, "%lu,%lu,%.1f,%ld,MINUM,%lu",
           (unsigned long)r.seq,
           (unsigned long)ts,
           r.weightG,
           (long)r.deltaMl,
           (unsigned long)bootId);
}

} // namespace

void initDrinkLog(uint32_t currentBootId) {
  bootId = currentBootId;
}

void setEpochTime(uint32_t epochSec) {
  if (epochSec > 0) {
    epochOffset = epochSec - (millis() / 1000);
  }
}

void emitDrink(float weightG, int32_t deltaMl) {
  Record r;
  r.seq     = nextSeq++;
  r.ts      = nowSec();
  r.weightG = weightG;
  r.deltaMl = deltaMl;

  recBuf[r.seq % LOG_BUF_SIZE] = r;

  char line[LOG_LINE_MAX];
  formatRecord(r, line, sizeof(line));
  sendBleLog(line);
}

void syncDrinkLog(uint32_t lastSeq) {
  uint32_t start = 1;
  if (nextSeq > LOG_BUF_SIZE) {
    start = nextSeq - LOG_BUF_SIZE;
  }
  if (lastSeq + 1 > start) {
    start = lastSeq + 1;
  }

  char line[LOG_LINE_MAX];
  for (uint32_t s = start; s < nextSeq; s++) {
    formatRecord(recBuf[s % LOG_BUF_SIZE], line, sizeof(line));
    sendBleLog(line);
    delay(SYNC_DELAY_MS);
  }

  sendBleStatus("SYNC_DONE");
}
