// Pusat seluruh konfigurasi perangkat keras, BLE, log, dan sensor load cell 5 kg.
#pragma once

#include <Arduino.h>

// ===================== PENYIMPANAN =====================
constexpr char     PREFS_NAMESPACE[] = "hydro";

// ===================== PIN PERANGKAT KERAS =====================
constexpr uint8_t PIN_HX711_DT  = 18;
constexpr uint8_t PIN_HX711_SCK = 19;
constexpr uint8_t PIN_LED       = 23;

// ===================== INDIKATOR LED =====================
constexpr uint32_t LED_BLINK_MS       = 500; // Kedip saat belum terhubung BLE
constexpr uint32_t LED_ERROR_BLINK_MS = 150; // Kedip cepat saat sensor error

// ===================== BLE GATT & ANTREAN =====================
constexpr char     BLE_DEVICE_NAME[]  = "HydroSense";
constexpr char     SERVICE_UUID[]     = "7a9c0001-4e2b-4d8f-9a1c-5f3e8b2d1000";
constexpr char     CHAR_STATUS[]      = "7a9c0002-4e2b-4d8f-9a1c-5f3e8b2d1000";
constexpr char     CHAR_LOG[]         = "7a9c0003-4e2b-4d8f-9a1c-5f3e8b2d1000";
constexpr char     CHAR_CONTROL[]     = "7a9c0004-4e2b-4d8f-9a1c-5f3e8b2d1000";
constexpr uint16_t BLE_MIN_INTERVAL   = 0x06;
constexpr uint16_t BLE_MAX_INTERVAL   = 0x12;
constexpr int      CMD_Q_SIZE         = 8;
constexpr int      CMD_MAX_LEN        = 32;

// ===================== LOG & SINKRONISASI =====================
constexpr int      LOG_BUF_SIZE       = 64;
constexpr int      LOG_LINE_MAX       = 80;
constexpr uint32_t SYNC_DELAY_MS      = 25;

// ===================== LOAD CELL 5 KG & DETEKSI MINUM =====================
constexpr float    DEFAULT_SCALE        = 420.0f; // Faktor kalibrasi awal
constexpr float    FULL_BOTTLE_G        = 600.0f; // Kapasitas standar botol penuh (g/ml)
constexpr float    LIFT_THRESHOLD_G     = -15.0f; // Di bawah ini = botol diangkat dari alat
constexpr float    MIN_DRINK_G          = 15.0f;  // Perubahan minimal dianggap minum/isi ulang
constexpr float    STABLE_BAND_G        = 2.0f;   // Toleransi selisih agar dianggap stabil
constexpr int      STABLE_NEED          = 3;      // Jumlah pembacaan stabil berturut-turut
constexpr float    EMA_ALPHA            = 0.45f;  // Bobot filter EMA (0..1)
constexpr uint32_t READ_MS              = 500;    // Interval pembacaan sensor (ms)
constexpr uint32_t SETTLE_MS            = 2000;   // Jeda stabilisasi setelah botol diletakkan (ms)
constexpr uint32_t BOOT_TARE_TIMEOUT_MS = 3000;   // Batas tunggu HX711 saat boot (ms)
constexpr uint32_t CAL_WAIT_TIMEOUT_MS  = 1000;   // Batas tunggu HX711 saat kalibrasi (ms)
constexpr uint8_t  TARE_SAMPLES         = 5;      // Jumlah sampel rata-rata saat tare
constexpr uint8_t  CAL_SAMPLES          = 5;      // Jumlah sampel rata-rata saat kalibrasi
constexpr int      SENSOR_FAIL_LIMIT    = 5;      // Batas gagal baca sebelum status error
