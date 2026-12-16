// Pusat konfigurasi perangkat keras, BLE GATT, log minum, dan sensor load cell 5 kg.
#pragma once

#include <Arduino.h>

// ===================== PENYIMPANAN =====================
constexpr char PREFS_NAMESPACE[] = "hydro";

// ===================== PIN PERANGKAT KERAS =====================
constexpr uint8_t PIN_HX711_DT  = 18;
constexpr uint8_t PIN_HX711_SCK = 19;
constexpr uint8_t PIN_LED       = 23;

// ===================== INDIKATOR LED =====================
constexpr uint32_t LED_BLINK_INTERVAL_MS       = 500;
constexpr uint32_t LED_ERROR_BLINK_INTERVAL_MS = 150;

// ===================== BLE GATT & ANTREAN =====================
constexpr char     BLE_DEVICE_NAME[]     = "HydroSense";
constexpr char     SERVICE_UUID[]        = "7a9c0001-4e2b-4d8f-9a1c-5f3e8b2d1000";
constexpr char     CHAR_STATUS[]         = "7a9c0002-4e2b-4d8f-9a1c-5f3e8b2d1000";
constexpr char     CHAR_LOG[]            = "7a9c0003-4e2b-4d8f-9a1c-5f3e8b2d1000";
constexpr char     CHAR_CONTROL[]        = "7a9c0004-4e2b-4d8f-9a1c-5f3e8b2d1000";
constexpr uint16_t BLE_MIN_INTERVAL      = 0x06;
constexpr uint16_t BLE_MAX_INTERVAL      = 0x12;
constexpr int      COMMAND_QUEUE_SIZE    = 8;
constexpr int      COMMAND_MAX_LENGTH    = 32;

// ===================== LOG & SINKRONISASI =====================
constexpr int      LOG_BUFFER_SIZE       = 64;
constexpr int      LOG_LINE_MAX_LENGTH   = 80;
constexpr uint32_t SYNC_NOTIFY_DELAY_MS  = 25;

// ===================== LOAD CELL 5 KG & DETEKSI MINUM =====================
constexpr float    DEFAULT_SCALE           = -420.0f; // Polaritas negatif: raw turun saat diberi beban
constexpr float    LIFT_THRESHOLD_GRAMS    = -15.0f;  // Di bawah ini menandakan botol diangkat
constexpr float    MIN_DRINK_GRAMS         = 5.0f;    // Penurunan minimal yang dicatat sebagai minum
constexpr float    STABLE_TOLERANCE_GRAMS  = 2.0f;    // Toleransi selisih antar pembacaan stabil
constexpr int      STABLE_READS_REQUIRED   = 2;       // Jumlah pembacaan stabil berturut-turut
constexpr uint32_t SENSOR_READ_INTERVAL_MS = 500;    // Interval pembacaan dan kirim BLE (ms)
constexpr uint32_t BOOT_TARE_TIMEOUT_MS    = 3000;    // Batas tunggu HX711 saat boot (ms)
constexpr uint32_t CAL_WAIT_TIMEOUT_MS     = 1000;    // Batas tunggu HX711 saat kalibrasi (ms)
constexpr uint8_t  HX711_SAMPLE_COUNT      = 5;       // Jumlah sampel rata-rata per pembacaan
constexpr int      SENSOR_FAIL_LIMIT       = 5;       // Batas gagal baca sebelum status error
