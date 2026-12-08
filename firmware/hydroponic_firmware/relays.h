#ifndef RELAYS_H
#define RELAYS_H

#include <Arduino.h>

// Inicializa los 4 relés y el LED integrado en estado apagado (HIGH) de forma segura.
// Debe llamarse al inicio de setup(), antes de configurar WiFi.
void relaysInitSafe();

// Cambia el estado de un canal (1 a 4). Devuelve false si el canal es inválido.
bool setRelayState(uint8_t channel, bool on, const char* source = "Sistema");

// Devuelve true si el canal (1 a 4) está encendido, false si está apagado o es inválido.
bool getRelayState(uint8_t channel);

// Apaga los 4 relés de forma segura.
void relaysAllOff(const char* source = "Sistema");

#endif  // RELAYS_H
