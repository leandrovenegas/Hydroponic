/*
 * Hydroponic - Etapa 3a: WiFi, portal de configuración y servidor web local
 *
 * Placa objetivo : NodeMCU v3 Lolin (ESP8266)
 * Módulo de relés: 4 canales activo en LOW (D1, D2, D5, D6)
 * LED de prueba  : LED_BUILTIN (activo en LOW) refleja el estado del canal 1
 *
 * Todas las constantes de pines, nombres, mDNS y zona horaria están
 * agrupadas en la pestaña config.h para facilitar su modificación.
 */

#include <ESP8266WiFi.h>
#include <ESP8266mDNS.h>

#include "config.h"
#include "relays.h"
#include "wifi_portal.h"
#include "web_server.h"

void setup() {
  // 1. Arranque seguro: fijar los 4 relés (y LED_BUILTIN) en HIGH antes de todo
  relaysInitSafe();

  // 2. Puerto serie para depuración
  Serial.begin(SERIAL_BAUD);
  delay(100);
  Serial.println();
  Serial.println(F("========================================"));
  Serial.println(F(" Hydroponic - Controlador de Reles ESP8266"));
  Serial.println(F("========================================"));
  Serial.println(F("[SISTEMA] Relés inicializados en estado seguro (APAGADOS)."));

  // 3. Configurar botón FLASH (D3 / GPIO0)
  flashButtonInit();

  // 4. Conectar WiFi o iniciar portal cautivo "Reles-Config" (timeout 180 s)
  wifiInitAndPortal();

  // 5. Configurar hora NTP con regla POSIX TZ de Chile (America/Santiago)
  timeInitNTP();

  // 6. Iniciar mDNS (http://reles.local)
  if (MDNS.begin(MDNS_HOSTNAME)) {
    MDNS.addService("http", "tcp", WEB_SERVER_PORT);
    Serial.printf("[mDNS] Disponible en http://%s.local\n", MDNS_HOSTNAME);
  } else {
    Serial.println(F("[mDNS] Error al iniciar el respondedor mDNS."));
  }

  // 7. Iniciar servidor web local en puerto 80
  webServerInit();
}

void loop() {
  webServerHandle();
  MDNS.update();
  wifiHandleMaintenance();
  flashButtonHandle();
}
