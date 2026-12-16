// Pencatatan riwayat minum (ring buffer) dan sinkronisasi waktu/log.
#pragma once

#include <Arduino.h>

// Mengatur ID sesi boot untuk membedakan nomor urut event antar restart.
void initDrinkLog(uint32_t currentBootId);

// Menyelaraskan waktu perangkat terhadap epoch detik dari aplikasi.
void setEpochTime(uint32_t epochSec);

// Menyimpan event minum ke buffer dan mengirimkannya lewat BLE.
void emitDrink(float weightG, int32_t deltaMl);

// Mengirim ulang record yang tersimpan mulai setelah nomor urut lastSeq.
void syncDrinkLog(uint32_t lastSeq);
