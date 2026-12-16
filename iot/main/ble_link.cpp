// Implementasi server BLE GATT dan antrean perintah bebas alokasi dinamis.
#include "ble_link.h"
#include "config.h"

#include <BLE2902.h>
#include <BLEDevice.h>
#include <BLEServer.h>
#include <BLEUtils.h>

namespace {

BLECharacteristic* chStatus = nullptr;
BLECharacteristic* chLog    = nullptr;
volatile bool connected     = false;

char cmdQueue[CMD_Q_SIZE][CMD_MAX_LEN];
int cmdHead  = 0;
int cmdTail  = 0;
int cmdCount = 0;
portMUX_TYPE cmdMux = portMUX_INITIALIZER_UNLOCKED;

// Menangani perubahan status koneksi klien BLE.
class ServerCB : public BLEServerCallbacks {
  void onConnect(BLEServer*) override {
    connected = true;
  }

  void onDisconnect(BLEServer*) override {
    connected = false;
    BLEDevice::startAdvertising();
  }
};

// Menerima perintah tulis dari aplikasi dan memasukkannya ke antrean.
class ControlCB : public BLECharacteristicCallbacks {
  void onWrite(BLECharacteristic* c) override {
    String v = c->getValue();
    if (!v.length()) {
      return;
    }

    portENTER_CRITICAL(&cmdMux);
    if (cmdCount < CMD_Q_SIZE) {
      strncpy(cmdQueue[cmdTail], v.c_str(), CMD_MAX_LEN - 1);
      cmdQueue[cmdTail][CMD_MAX_LEN - 1] = '\0';
      cmdTail = (cmdTail + 1) % CMD_Q_SIZE;
      cmdCount++;
    }
    portEXIT_CRITICAL(&cmdMux);
  }
};

// Mengirim notifikasi BLE jika klien terhubung dan characteristic tersedia.
void notifyChar(BLECharacteristic* ch, const char* msg) {
  if (!connected || !ch || !msg) {
    return;
  }
  ch->setValue(msg);
  ch->notify();
}

} // namespace

void setupBle() {
  BLEDevice::init(BLE_DEVICE_NAME);

  BLEServer* srv = BLEDevice::createServer();
  srv->setCallbacks(new ServerCB());

  BLEService* svc = srv->createService(SERVICE_UUID);

  chStatus = svc->createCharacteristic(
      CHAR_STATUS,
      BLECharacteristic::PROPERTY_NOTIFY | BLECharacteristic::PROPERTY_READ);
  chStatus->addDescriptor(new BLE2902());

  chLog = svc->createCharacteristic(
      CHAR_LOG,
      BLECharacteristic::PROPERTY_NOTIFY | BLECharacteristic::PROPERTY_READ);
  chLog->addDescriptor(new BLE2902());

  BLECharacteristic* chCtrl = svc->createCharacteristic(
      CHAR_CONTROL,
      BLECharacteristic::PROPERTY_WRITE | BLECharacteristic::PROPERTY_WRITE_NR);
  chCtrl->setCallbacks(new ControlCB());

  svc->start();

  BLEAdvertising* adv = BLEDevice::getAdvertising();
  adv->addServiceUUID(SERVICE_UUID);
  adv->setScanResponse(true);
  adv->setMinPreferred(BLE_MIN_INTERVAL);
  adv->setMinPreferred(BLE_MAX_INTERVAL);
  BLEDevice::startAdvertising();
}

bool isBleConnected() {
  return connected;
}

void sendBleStatus(const char* msg) {
  notifyChar(chStatus, msg);
}

void sendBleLog(const char* msg) {
  notifyChar(chLog, msg);
}

bool popBleCommand(char* outCmd, size_t outSize) {
  portENTER_CRITICAL(&cmdMux);
  bool hasCommand = (cmdCount > 0);
  if (hasCommand) {
    strncpy(outCmd, cmdQueue[cmdHead], outSize - 1);
    outCmd[outSize - 1] = '\0';
    cmdHead = (cmdHead + 1) % CMD_Q_SIZE;
    cmdCount--;
  }
  portEXIT_CRITICAL(&cmdMux);

  return hasCommand;
}
