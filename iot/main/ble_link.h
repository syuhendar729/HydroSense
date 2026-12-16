// Antarmuka komunikasi BLE GATT dan antrean perintah masuk.
#pragma once

#include <Arduino.h>

// Menginisialisasi server BLE, service, characteristic, dan advertising.
void setupBle();

// Mengembalikan true jika perangkat sedang terhubung melalui BLE.
bool isBleConnected();

// Mengirim pesan status ke Serial dan characteristic Status.
void sendBleStatus(const char* msg);

// Mengirim record event minum ke characteristic Log.
void sendBleLog(const char* msg);

// Mengambil satu perintah dari antrean BLE; mengembalikan false jika kosong.
bool popBleCommand(char* outCmd, size_t outSize);
