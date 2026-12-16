// Implementasi server BLE GATT dan antrean perintah bebas alokasi dinamis.
#include "ble_link.h"
#include "config.h"

#include <BLE2902.h>
#include <BLEDevice.h>
#include <BLEServer.h>
#include <BLEUtils.h>

namespace {

BLECharacteristic* statusCharacteristic = nullptr;
BLECharacteristic* logCharacteristic    = nullptr;
volatile bool      isClientConnected    = false;

char         commandQueue[COMMAND_QUEUE_SIZE][COMMAND_MAX_LENGTH];
int          queueHeadIndex = 0;
int          queueTailIndex = 0;
int          queueItemCount = 0;
portMUX_TYPE queueMutex     = portMUX_INITIALIZER_UNLOCKED;

// Menangani perubahan status koneksi klien BLE.
class ServerCallbacks : public BLEServerCallbacks {
  void onConnect(BLEServer*) override {
    isClientConnected = true;
  }

  void onDisconnect(BLEServer*) override {
    isClientConnected = false;
    BLEDevice::startAdvertising();
  }
};

// Menerima perintah tulis dari aplikasi dan memasukkannya ke antrean.
class ControlCallbacks : public BLECharacteristicCallbacks {
  void onWrite(BLECharacteristic* characteristic) override {
    String incomingValue = characteristic->getValue();
    if (!incomingValue.length()) {
      return;
    }

    portENTER_CRITICAL(&queueMutex);
    if (queueItemCount < COMMAND_QUEUE_SIZE) {
      strncpy(commandQueue[queueTailIndex], incomingValue.c_str(), COMMAND_MAX_LENGTH - 1);
      commandQueue[queueTailIndex][COMMAND_MAX_LENGTH - 1] = '\0';
      queueTailIndex = (queueTailIndex + 1) % COMMAND_QUEUE_SIZE;
      queueItemCount++;
    }
    portEXIT_CRITICAL(&queueMutex);
  }
};

// Mengirim notifikasi BLE jika klien terhubung dan characteristic tersedia.
void notifyCharacteristic(BLECharacteristic* characteristic, const char* message) {
  if (!isClientConnected || !characteristic || !message) {
    return;
  }
  characteristic->setValue(message);
  characteristic->notify();
}

} // namespace

void setupBle() {
  BLEDevice::init(BLE_DEVICE_NAME);

  BLEServer* server = BLEDevice::createServer();
  server->setCallbacks(new ServerCallbacks());

  BLEService* service = server->createService(SERVICE_UUID);

  statusCharacteristic = service->createCharacteristic(
      CHAR_STATUS,
      BLECharacteristic::PROPERTY_NOTIFY | BLECharacteristic::PROPERTY_READ);
  statusCharacteristic->addDescriptor(new BLE2902());

  logCharacteristic = service->createCharacteristic(
      CHAR_LOG,
      BLECharacteristic::PROPERTY_NOTIFY | BLECharacteristic::PROPERTY_READ);
  logCharacteristic->addDescriptor(new BLE2902());

  BLECharacteristic* controlCharacteristic = service->createCharacteristic(
      CHAR_CONTROL,
      BLECharacteristic::PROPERTY_WRITE | BLECharacteristic::PROPERTY_WRITE_NR);
  controlCharacteristic->setCallbacks(new ControlCallbacks());

  service->start();

  BLEAdvertising* advertising = BLEDevice::getAdvertising();
  advertising->addServiceUUID(SERVICE_UUID);
  advertising->setScanResponse(true);
  advertising->setMinPreferred(BLE_MIN_INTERVAL);
  advertising->setMinPreferred(BLE_MAX_INTERVAL);
  BLEDevice::startAdvertising();
}

bool isBleConnected() {
  return isClientConnected;
}

void sendBleStatus(const char* message) {
  notifyCharacteristic(statusCharacteristic, message);
}

void sendBleLog(const char* message) {
  notifyCharacteristic(logCharacteristic, message);
}

bool popBleCommand(char* outCommand, size_t outSize) {
  portENTER_CRITICAL(&queueMutex);
  bool hasCommand = (queueItemCount > 0);
  if (hasCommand) {
    strncpy(outCommand, commandQueue[queueHeadIndex], outSize - 1);
    outCommand[outSize - 1] = '\0';
    queueHeadIndex = (queueHeadIndex + 1) % COMMAND_QUEUE_SIZE;
    queueItemCount--;
  }
  portEXIT_CRITICAL(&queueMutex);

  return hasCommand;
}
