#ifndef CONFIG_H
#define CONFIG_H

#include <Arduino.h>

// ============================================================================
// Configuración de pines (NodeMCU v3 Lolin - ESP8266)
// ============================================================================
// Nota de arranque seguro: NO usar D3 (GPIO0), D4 (GPIO2) ni D8 (GPIO15)
// para controlar relés, ya que intervienen en el modo de arranque del ESP8266.
static const uint8_t PIN_RELAY_1 = D1;  // GPIO5 - Canal 1
static const uint8_t PIN_RELAY_2 = D2;  // GPIO4 - Canal 2
static const uint8_t PIN_RELAY_3 = D5;  // GPIO14 - Canal 3
static const uint8_t PIN_RELAY_4 = D6;  // GPIO12 - Canal 4

static const uint8_t NUM_RELAYS = 4;
static const uint8_t RELAY_PINS[NUM_RELAYS] = {
  PIN_RELAY_1,
  PIN_RELAY_2,
  PIN_RELAY_3,
  PIN_RELAY_4
};

// Módulo de 4 relés activo en LOW (LOW = encendido, HIGH = apagado)
static const uint8_t RELAY_ON  = LOW;
static const uint8_t RELAY_OFF = HIGH;

// LED integrado de la NodeMCU (GPIO2 / D4, activo en LOW).
// Refleja el estado del canal 1 para poder probar sin el módulo de relés.
static const uint8_t PIN_STATUS_LED = LED_BUILTIN;
static const uint8_t LED_ON  = LOW;
static const uint8_t LED_OFF = HIGH;

// Botón FLASH integrado en la placa (D3 / GPIO0, activo en LOW al presionar)
static const uint8_t PIN_FLASH_BTN = D3;
static const unsigned long FLASH_RESET_HOLD_MS = 5000UL;  // 5 segundos

// ============================================================================
// Red, portal de configuración y mDNS
// ============================================================================
static const char* const AP_CONFIG_NAME = "Reles-Config";
static const char* const MDNS_HOSTNAME  = "reles";        // http://reles.local
static const uint16_t WEB_SERVER_PORT   = 80;

static const uint16_t PORTAL_TIMEOUT_SEC          = 180;      // 3 minutos
static const uint16_t WIFI_CONNECT_TIMEOUT_SEC    = 20;       // Espera al conectar STA
static const unsigned long WIFI_RECONNECT_MS      = 30000UL;  // Reintento no bloqueante

// ============================================================================
// Hora NTP y zona horaria de Chile (America/Santiago)
// ============================================================================
// Regla vigente en Chile continental (DS 1286/2018 y DS 224/2022):
//   - Invierno (-04, UTC-4): desde las 24:00 del primer sábado de abril (M4.1.6/24)
//   - Verano   (-03, UTC-3): desde las 24:00 del primer sábado de septiembre (M9.1.6/24)
// Equivalente a TZ_America_Santiago en <TZ.h> del core ESP8266 3.1.2.
static const char* const TIMEZONE_POSIX = "<-04>4<-03>,M9.1.6/24,M4.1.6/24";
static const char* const TIMEZONE_LABEL = "America/Santiago";
static const char* const NTP_SERVER_1   = "cl.pool.ntp.org";
static const char* const NTP_SERVER_2   = "pool.ntp.org";
static const char* const NTP_SERVER_3   = "time.google.com";

// ============================================================================
// Puerto serie (depuración)
// ============================================================================
static const unsigned long SERIAL_BAUD = 115200UL;

#endif  // CONFIG_H
