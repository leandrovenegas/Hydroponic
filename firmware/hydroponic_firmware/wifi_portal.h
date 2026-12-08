#ifndef WIFI_PORTAL_H
#define WIFI_PORTAL_H

#include <Arduino.h>

// Conecta al WiFi usando credenciales guardadas o abre el portal cautivo "Reles-Config".
// Si vence el tiempo límite (180 s), reinicia la placa para reintentar.
void wifiInitAndPortal();

// Supervisa la conexión WiFi en loop() y reconecta sin bloquear el servidor web.
void wifiHandleMaintenance();

// Configura el botón FLASH (D3 / GPIO0) como entrada con pull-up.
void flashButtonInit();

// Detecta pulsación continua de 5 s en el botón FLASH para borrar WiFi y reiniciar.
void flashButtonHandle();

// Configura SNTP con los servidores NTP y la regla POSIX TZ de Chile (America/Santiago).
void timeInitNTP();

// Escribe la hora local formateada (YYYY-MM-DD HH:MM:SS) en buffer.
// Devuelve true si la hora ya fue sincronizada por NTP, false en caso contrario.
bool getFormattedLocalTime(char* buffer, size_t bufferSize);

#endif  // WIFI_PORTAL_H
