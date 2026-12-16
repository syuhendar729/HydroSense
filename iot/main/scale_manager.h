// Manajemen sensor load cell HX711, kalibrasi, dan deteksi minum.
#pragma once

#include <Preferences.h>

// Menginisialisasi HX711, memuat kalibrasi, dan tare awal jika belum dikalibrasi.
void setupScale(Preferences& prefsRef);

// Membaca sensor secara berkala, memperbarui status stabil, dan cek event minum.
void pollScale();

// Mengirim status berat terkini ke BLE dalam format W:..,S:..,L:0,E:..
void publishWeight();

// Merekam titik nol (botol kosong) dan menyimpannya ke Preferences.
void tareScale();

// Merekam skala titik penuh berdasarkan berat referensi knownG.
void calibrateScale(float knownG);

// Mengembalikan kalibrasi ke nilai bawaan pabrik (DEFAULT_SCALE).
void resetCalibration();

// Mengembalikan true jika sensor HX711 tidak merespons.
bool isScaleError();
