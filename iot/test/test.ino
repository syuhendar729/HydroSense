// Sketch uji tare botol kosong dan reset kalibrasi kembali ke titik awal sebelum ada botol.
#include <Arduino.h>
#include <HX711.h>

constexpr uint8_t  PIN_HX711_DT  = 18;
constexpr uint8_t  PIN_HX711_SCK = 19;
constexpr uint32_t SERIAL_BAUD   = 115200;
constexpr uint32_t READ_MS       = 500;
constexpr float    DEFAULT_SCALE = -420.0f;

HX711 scale;
long  initialOffset = 0;

void setup() {
  Serial.begin(SERIAL_BAUD);
  scale.begin(PIN_HX711_DT, PIN_HX711_SCK);
  scale.set_scale(DEFAULT_SCALE);

  unsigned long start = millis();
  while (!scale.is_ready() && (millis() - start < 3000)) {
    delay(10);
  }
  if (scale.is_ready()) {
    scale.tare(5);
    initialOffset = scale.get_offset();
    Serial.print("Tare awal (tanpa botol) selesai. initialOffset = ");
    Serial.println(initialOffset);
    Serial.println("Perintah Serial: 't' (tare botol kosong) | 'r' (reset ke titik awal)");
  } else {
    Serial.println("HX711 belum siap.");
  }
}

void loop() {
  if (Serial.available()) {
    char cmd = (char)Serial.read();
    if (cmd == 't' || cmd == 'T') {
      scale.tare(5);
      Serial.print("[TARE] Botol kosong disetel 0 g. offset = ");
      Serial.println(scale.get_offset());
    } else if (cmd == 'r' || cmd == 'R') {
      scale.set_scale(DEFAULT_SCALE);
      scale.set_offset(initialOffset);
      Serial.print("[RESET] Kembali ke initialOffset = ");
      Serial.println(initialOffset);
    }
  }

  static uint32_t lastRead = 0;
  uint32_t now = millis();

  if (now - lastRead >= READ_MS) {
    lastRead = now;
    if (scale.is_ready()) {
      long  raw  = scale.read();
      float gram = scale.get_units(5);
      Serial.print("Raw: ");
      Serial.print(raw);
      Serial.print(" | Berat: ");
      Serial.print(gram, 1);
      Serial.print(" g | Offset: ");
      Serial.println(scale.get_offset());
    } else {
      Serial.println("HX711 belum siap");
    }
  }
}
