#include "relays.h"
#include "config.h"

// Estado lógico en memoria de los 4 canales (false = apagado, true = encendido).
// Al arrancar todos inician apagados; en una etapa posterior se persistirá en flash.
static bool relayStates[NUM_RELAYS] = { false, false, false, false };

// Sincroniza el LED integrado con el estado del canal 1.
static void syncChannel1Led(bool on) {
  digitalWrite(PIN_STATUS_LED, on ? LED_ON : LED_OFF);
}

void relaysInitSafe() {
  // Escribir HIGH antes de pinMode(OUTPUT) evita pulsos breves en LOW al energizar.
  for (uint8_t i = 0; i < NUM_RELAYS; i++) {
    digitalWrite(RELAY_PINS[i], RELAY_OFF);
    pinMode(RELAY_PINS[i], OUTPUT);
    digitalWrite(RELAY_PINS[i], RELAY_OFF);
    relayStates[i] = false;
  }

  digitalWrite(PIN_STATUS_LED, LED_OFF);
  pinMode(PIN_STATUS_LED, OUTPUT);
  digitalWrite(PIN_STATUS_LED, LED_OFF);
}

bool setRelayState(uint8_t channel, bool on, const char* source) {
  if (channel < 1 || channel > NUM_RELAYS) {
    return false;
  }

  const uint8_t idx = channel - 1;
  const bool changed = (relayStates[idx] != on);
  relayStates[idx] = on;

  digitalWrite(RELAY_PINS[idx], on ? RELAY_ON : RELAY_OFF);

  // El LED integrado refleja el estado del canal 1 para pruebas sin módulo físico.
  if (channel == 1) {
    syncChannel1Led(on);
  }

  if (changed) {
    Serial.printf("[RELÉ] Canal %u -> %s (origen: %s)\n",
                  channel,
                  on ? "ENCENDIDO" : "APAGADO",
                  source ? source : "Desconocido");
  }

  return true;
}

bool getRelayState(uint8_t channel) {
  if (channel < 1 || channel > NUM_RELAYS) {
    return false;
  }
  return relayStates[channel - 1];
}

void relaysAllOff(const char* source) {
  for (uint8_t ch = 1; ch <= NUM_RELAYS; ch++) {
    setRelayState(ch, false, source);
  }
}
