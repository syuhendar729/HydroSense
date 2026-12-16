// Manajemen sensor load cell HX711, kalibrasi, dan deteksi minum.
#pragma once

#include <Preferences.h>

// Menginisialisasi HX711 dan memulihkan kalibrasi tersimpan (atau tare awal).
void setupScale(Preferences& prefsRef);

// Membaca sensor secara berkala, memperbarui status stabil, dan cek event minum.
void pollScale();

// Mengirim status berat terkini ke BLE dalam format W:..,S:..,L:..,E:..
void publishWeight();

// Merekam titik nol (botol kosong) dan menyimpannya ke Preferences.
void tareScale();

// Mengukur selisih berat titik penuh dari titik kosong dan menyimpannya ke Preferences.
void calibrateScale();

// Menerapkan data kalibrasi yang dikirim ulang oleh aplikasi Flutter.
void applySavedCalibration(long savedOffset, float savedScale);

// Mengembalikan kalibrasi ke nilai bawaan pabrik (DEFAULT_SCALE).
void resetCalibration();

// Mengembalikan true jika sensor HX711 tidak merespons.
bool isScaleError();
