// Implementasi ring buffer catatan minum dan sinkronisasi offline ke BLE.
#include "drink_log.h"
#include "ble_link.h"
#include "config.h"

namespace {

struct DrinkRecord {
  uint32_t sequenceNumber;
  uint32_t timestampSeconds;
  float    weightGrams;
  int32_t  deltaMl;
};

DrinkRecord recordBuffer[LOG_BUFFER_SIZE];
uint32_t    nextSequenceNumber = 1;
uint32_t    sessionBootId      = 0;
uint32_t    epochOffsetSeconds = 0;

// Mengembalikan timestamp saat ini dalam detik.
uint32_t currentEpochSeconds() {
  return epochOffsetSeconds + (millis() / 1000);
}

// Memformat satu record menjadi CSV: seq,ts,berat,delta_ml,MINUM,bootId.
void formatDrinkRecord(const DrinkRecord& record, char* outBuffer, size_t outSize) {
  uint32_t recordTimestamp = record.timestampSeconds;
  if (recordTimestamp < 1000000000UL) {
    recordTimestamp += epochOffsetSeconds;
  }

  snprintf(outBuffer, outSize, "%lu,%lu,%.1f,%ld,MINUM,%lu",
           (unsigned long)record.sequenceNumber,
           (unsigned long)recordTimestamp,
           record.weightGrams,
           (long)record.deltaMl,
           (unsigned long)sessionBootId);
}

} // namespace

void initDrinkLog(uint32_t currentBootId) {
  sessionBootId = currentBootId;
}

void setEpochTime(uint32_t epochSeconds) {
  if (epochSeconds > 0) {
    epochOffsetSeconds = epochSeconds - (millis() / 1000);
  }
}

void emitDrink(float weightGrams, int32_t deltaMl) {
  DrinkRecord record;
  record.sequenceNumber   = nextSequenceNumber;
  record.timestampSeconds = currentEpochSeconds();
  record.weightGrams      = weightGrams;
  record.deltaMl          = deltaMl;
  nextSequenceNumber++;

  recordBuffer[record.sequenceNumber % LOG_BUFFER_SIZE] = record;

  char formattedLine[LOG_LINE_MAX_LENGTH];
  formatDrinkRecord(record, formattedLine, sizeof(formattedLine));
  sendBleLog(formattedLine);
}

void syncDrinkLog(uint32_t lastSequence) {
  uint32_t startSequence = 1;
  if (nextSequenceNumber > LOG_BUFFER_SIZE) {
    startSequence = nextSequenceNumber - LOG_BUFFER_SIZE;
  }
  if (lastSequence + 1 > startSequence) {
    startSequence = lastSequence + 1;
  }

  char formattedLine[LOG_LINE_MAX_LENGTH];
  for (uint32_t seq = startSequence; seq < nextSequenceNumber; seq++) {
    formatDrinkRecord(recordBuffer[seq % LOG_BUFFER_SIZE], formattedLine, sizeof(formattedLine));
    sendBleLog(formattedLine);
    delay(SYNC_NOTIFY_DELAY_MS);
  }

  sendBleStatus("SYNC_DONE");
}
