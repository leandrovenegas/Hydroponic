#include "wifi_portal.h"
#include "config.h"
#include "relays.h"

#include <ESP8266WiFi.h>
#include <ESP8266mDNS.h>
#include <WiFiManager.h>
#include <time.h>

// Estado interno para supervisar desconexiones y reintentos sin bloquear loop()
static bool wifiWasConnected = false;
static unsigned long lastReconnectAttemptMs = 0;

// Marca de tiempo aproximada (noviembre 2023) para distinguir si NTP ya sincronizó
static const time_t MIN_VALID_EPOCH = 1700000000L;

// Callback informativo cuando WiFiManager entra en modo Access Point
static void onPortalModeStarted(WiFiManager* wm) {
  (void)wm;
  Serial.println(F("[WiFi] No se pudo conectar. Portal cautivo activo."));
  Serial.printf("[WiFi] Conéctate a la red AP: %s\n", AP_CONFIG_NAME);
  Serial.printf("[WiFi] IP del portal: %s\n", WiFi.softAPIP().toString().c_str());
  Serial.printf("[WiFi] Tiempo límite del portal: %u segundos\n", PORTAL_TIMEOUT_SEC);
}

void wifiInitAndPortal() {
  WiFi.mode(WIFI_STA);
  WiFi.hostname(MDNS_HOSTNAME);
  WiFi.setAutoReconnect(true);
  WiFi.persistent(true);

  WiFiManager wm;
  wm.setDebugOutput(true);
  wm.setAPCallback(onPortalModeStarted);
  wm.setConfigPortalTimeout(PORTAL_TIMEOUT_SEC);
  wm.setConnectTimeout(WIFI_CONNECT_TIMEOUT_SEC);

  Serial.println(F("[WiFi] Intentando conexión con credenciales guardadas..."));
  const bool connected = wm.autoConnect(AP_CONFIG_NAME);

  if (!connected) {
    Serial.println(F("[WiFi] Tiempo límite del portal agotado o fallo de conexión. Reiniciando..."));
    delay(1000);
    ESP.restart();
  }

  wifiWasConnected = true;
  Serial.printf("[WiFi] Conectado correctamente a SSID: %s\n", WiFi.SSID().c_str());
  Serial.printf("[WiFi] Dirección IP asignada: %s\n", WiFi.localIP().toString().c_str());
  Serial.printf("[WiFi] Intensidad de señal (RSSI): %d dBm\n", WiFi.RSSI());
}

void wifiHandleMaintenance() {
  const bool isConnected = (WiFi.status() == WL_CONNECTED);

  if (wifiWasConnected && !isConnected) {
    wifiWasConnected = false;
    lastReconnectAttemptMs = millis();
    Serial.println(F("[WiFi] Conexión perdida. Esperando reconexión automática..."));
    return;
  }

  if (!wifiWasConnected && isConnected) {
    wifiWasConnected = true;
    Serial.printf("[WiFi] Reconectado a SSID: %s | IP: %s | RSSI: %d dBm\n",
                  WiFi.SSID().c_str(),
                  WiFi.localIP().toString().c_str(),
                  WiFi.RSSI());
    // Reanuncia el servicio mDNS tras recuperar la interfaz de red
    MDNS.notifyAPChange();
    return;
  }

  // Si sigue desconectado, fuerza un reintento periódico sin bloquear el servidor web
  if (!isConnected) {
    const unsigned long nowMs = millis();
    if (nowMs - lastReconnectAttemptMs >= WIFI_RECONNECT_MS) {
      lastReconnectAttemptMs = nowMs;
      Serial.println(F("[WiFi] Reintentando conexión WiFi (modo no bloqueante)..."));
      WiFi.reconnect();
    }
  }
}

void flashButtonInit() {
  pinMode(PIN_FLASH_BTN, INPUT_PULLUP);
}

void flashButtonHandle() {
  static bool pressing = false;
  static unsigned long pressStartMs = 0;
  static unsigned long lastLowMs = 0;
  static const unsigned long RELEASE_DEBOUNCE_MS = 50UL;

  const unsigned long nowMs = millis();
  const bool pressed = (digitalRead(PIN_FLASH_BTN) == LOW);

  if (pressed) {
    lastLowMs = nowMs;
    if (!pressing) {
      pressing = true;
      pressStartMs = nowMs;
      Serial.println(F("[BOTÓN] FLASH presionado. Mantén 5 segundos para borrar credenciales WiFi..."));
    } else if (nowMs - pressStartMs >= FLASH_RESET_HOLD_MS) {
      Serial.println(F("[BOTÓN] 5 segundos completados. Borrando credenciales WiFi..."));
      relaysAllOff("Reset WiFi");

      WiFiManager wm;
      wm.resetSettings();
      WiFi.disconnect(true);

      // Parpadeo breve del LED integrado como confirmación visual antes de reiniciar
      for (uint8_t i = 0; i < 3; i++) {
        digitalWrite(PIN_STATUS_LED, LED_ON);
        delay(100);
        digitalWrite(PIN_STATUS_LED, LED_OFF);
        delay(100);
      }

      Serial.println(F("[BOTÓN] Reiniciando en modo portal de configuración..."));
      delay(300);
      ESP.restart();
    }
  } else if (pressing && (nowMs - lastLowMs >= RELEASE_DEBOUNCE_MS)) {
    pressing = false;
    Serial.println(F("[BOTÓN] FLASH soltado antes de 5 segundos; reset cancelado."));
  }
}

void timeInitNTP() {
  configTime(TIMEZONE_POSIX, NTP_SERVER_1, NTP_SERVER_2, NTP_SERVER_3);
  Serial.printf("[NTP] Sincronización iniciada (%s | TZ: %s)\n",
                TIMEZONE_LABEL,
                TIMEZONE_POSIX);
}

bool getFormattedLocalTime(char* buffer, size_t bufferSize) {
  if (buffer == nullptr || bufferSize == 0) {
    return false;
  }

  const time_t now = time(nullptr);
  if (now < MIN_VALID_EPOCH) {
    snprintf(buffer, bufferSize, "No sincronizada");
    return false;
  }

  struct tm timeinfo;
  localtime_r(&now, &timeinfo);
  strftime(buffer, bufferSize, "%Y-%m-%d %H:%M:%S", &timeinfo);
  return true;
}
