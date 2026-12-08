#include "web_server.h"
#include "config.h"
#include "relays.h"
#include "wifi_portal.h"

#include <Arduino.h>
#include <ESP8266WebServer.h>
#include <ESP8266WiFi.h>

static ESP8266WebServer server(WEB_SERVER_PORT);

// Página web principal almacenada en flash (PROGMEM) para ahorrar RAM en ESP8266.
static const char INDEX_HTML[] PROGMEM = R"rawliteral(
<!DOCTYPE html>
<html lang="es">
<head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1.0">
  <title>Hydroponic - Control de Relés</title>
  <style>
    :root {
      --bg: #0f172a;
      --card: #1e293b;
      --border: #334155;
      --text: #f1f5f9;
      --muted: #94a3b8;
      --on: #16a34a;
      --on-hover: #15803d;
      --off: #475569;
      --off-hover: #334155;
      --err: #dc2626;
    }
    * { box-sizing: border-box; margin: 0; padding: 0; }
    body {
      font-family: system-ui, -apple-system, Segoe UI, Roboto, sans-serif;
      background: var(--bg);
      color: var(--text);
      min-height: 100vh;
      padding: 16px;
      display: flex;
      justify-content: center;
    }
    .container {
      width: 100%;
      max-width: 480px;
    }
    header {
      margin-bottom: 16px;
    }
    h1 {
      font-size: 1.4rem;
      margin-bottom: 4px;
    }
    .subtitle {
      color: var(--muted);
      font-size: 0.9rem;
    }
    .card {
      background: var(--card);
      border: 1px solid var(--border);
      border-radius: 12px;
      padding: 14px;
      margin-bottom: 14px;
    }
    .relay-row {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 12px;
      padding: 12px 0;
      border-bottom: 1px solid var(--border);
    }
    .relay-row:last-child {
      border-bottom: none;
      padding-bottom: 2px;
    }
    .relay-row:first-child {
      padding-top: 2px;
    }
    .relay-info {
      display: flex;
      flex-direction: column;
      gap: 4px;
    }
    .relay-name {
      font-weight: 600;
      font-size: 1.05rem;
    }
    .badge {
      display: inline-block;
      width: fit-content;
      padding: 2px 8px;
      border-radius: 999px;
      font-size: 0.75rem;
      font-weight: 700;
      letter-spacing: 0.03em;
    }
    .badge-on {
      background: rgba(22, 163, 74, 0.2);
      color: #4ade80;
      border: 1px solid rgba(74, 222, 128, 0.4);
    }
    .badge-off {
      background: rgba(148, 163, 184, 0.15);
      color: var(--muted);
      border: 1px solid var(--border);
    }
    .btn {
      min-width: 124px;
      min-height: 48px;
      padding: 10px 16px;
      border: none;
      border-radius: 10px;
      color: #fff;
      font-size: 0.95rem;
      font-weight: 600;
      cursor: pointer;
      transition: background 0.15s ease, opacity 0.15s ease;
    }
    .btn:disabled {
      opacity: 0.55;
      cursor: wait;
    }
    .btn-on {
      background: var(--on);
    }
    .btn-on:hover:not(:disabled) {
      background: var(--on-hover);
    }
    .btn-off {
      background: var(--off);
    }
    .btn-off:hover:not(:disabled) {
      background: var(--off-hover);
    }
    .meta-grid {
      display: grid;
      grid-template-columns: 1fr 1fr;
      gap: 10px;
      font-size: 0.85rem;
    }
    .meta-item span {
      display: block;
      color: var(--muted);
      font-size: 0.75rem;
      margin-bottom: 2px;
    }
    .error-banner {
      display: none;
      background: rgba(220, 38, 38, 0.18);
      border: 1px solid var(--err);
      color: #fecaca;
      padding: 10px 12px;
      border-radius: 10px;
      margin-bottom: 14px;
      font-size: 0.88rem;
    }
    .note {
      color: var(--muted);
      font-size: 0.78rem;
      text-align: center;
      margin-top: 8px;
    }
  </style>
</head>
<body>
  <main class="container">
    <header>
      <h1>Hydroponic - Relés</h1>
      <p class="subtitle">Control local ESP8266 (red doméstica)</p>
    </header>

    <div id="errorBox" class="error-banner"></div>

    <section class="card" id="relaysCard">
      <div class="relay-row">
        <div class="relay-info">
          <span class="relay-name">Relé 1</span>
          <span class="badge badge-off" id="badge-1">APAGADO</span>
        </div>
        <button class="btn btn-off" id="btn-1" onclick="toggleRelay(1)">Encender</button>
      </div>
      <div class="relay-row">
        <div class="relay-info">
          <span class="relay-name">Relé 2</span>
          <span class="badge badge-off" id="badge-2">APAGADO</span>
        </div>
        <button class="btn btn-off" id="btn-2" onclick="toggleRelay(2)">Encender</button>
      </div>
      <div class="relay-row">
        <div class="relay-info">
          <span class="relay-name">Relé 3</span>
          <span class="badge badge-off" id="badge-3">APAGADO</span>
        </div>
        <button class="btn btn-off" id="btn-3" onclick="toggleRelay(3)">Encender</button>
      </div>
      <div class="relay-row">
        <div class="relay-info">
          <span class="relay-name">Relé 4</span>
          <span class="badge badge-off" id="badge-4">APAGADO</span>
        </div>
        <button class="btn btn-off" id="btn-4" onclick="toggleRelay(4)">Encender</button>
      </div>
    </section>

    <section class="card">
      <div class="meta-grid">
        <div class="meta-item"><span>Hora local</span><strong id="meta-time">--</strong></div>
        <div class="meta-item"><span>Tiempo encendido</span><strong id="meta-uptime">--</strong></div>
        <div class="meta-item"><span>Dirección IP</span><strong id="meta-ip">--</strong></div>
        <div class="meta-item"><span>Señal WiFi (RSSI)</span><strong id="meta-rssi">--</strong></div>
      </div>
    </section>

    <p class="note">El LED integrado de la placa refleja el estado del Relé 1.</p>
  </main>

  <script>
    const relayState = [0, 0, 0, 0];

    function showError(msg) {
      const box = document.getElementById('errorBox');
      if (!msg) {
        box.style.display = 'none';
        box.textContent = '';
      } else {
        box.style.display = 'block';
        box.textContent = msg;
      }
    }

    function formatUptime(sec) {
      const d = Math.floor(sec / 86400);
      const h = Math.floor((sec % 86400) / 3600);
      const m = Math.floor((sec % 3600) / 60);
      const s = sec % 60;
      const pad = (n) => String(n).padStart(2, '0');
      return (d > 0 ? d + 'd ' : '') + pad(h) + ':' + pad(m) + ':' + pad(s);
    }

    function renderRelay(ch, state) {
      relayState[ch - 1] = state;
      const badge = document.getElementById('badge-' + ch);
      const btn = document.getElementById('btn-' + ch);
      if (state === 1) {
        badge.textContent = 'ENCENDIDO';
        badge.className = 'badge badge-on';
        btn.textContent = 'Apagar';
        btn.className = 'btn btn-on';
      } else {
        badge.textContent = 'APAGADO';
        badge.className = 'badge badge-off';
        btn.textContent = 'Encender';
        btn.className = 'btn btn-off';
      }
    }

    async function fetchState() {
      try {
        const res = await fetch('/api/state', { cache: 'no-store' });
        if (!res.ok) throw new Error('HTTP ' + res.status);
        const data = await res.json();
        if (Array.isArray(data.relays)) {
          data.relays.forEach((st, idx) => renderRelay(idx + 1, st ? 1 : 0));
        }
        document.getElementById('meta-time').textContent = data.time || '--';
        document.getElementById('meta-uptime').textContent =
          typeof data.uptimeSec === 'number' ? formatUptime(data.uptimeSec) : '--';
        document.getElementById('meta-ip').textContent = data.ip || '--';
        document.getElementById('meta-rssi').textContent =
          typeof data.rssi === 'number' ? data.rssi + ' dBm' : '--';
        showError('');
      } catch (err) {
        showError('Sin comunicación con el ESP8266 (' + err.message + ')');
      }
    }

    async function toggleRelay(ch) {
      const btn = document.getElementById('btn-' + ch);
      const nextState = relayState[ch - 1] === 1 ? 0 : 1;
      btn.disabled = true;
      try {
        const body = new URLSearchParams({ ch: String(ch), state: String(nextState) });
        const res = await fetch('/api/relay', {
          method: 'POST',
          headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
          body: body.toString()
        });
        const data = await res.json();
        if (!res.ok || !data.ok) {
          throw new Error(data.error || ('HTTP ' + res.status));
        }
        renderRelay(ch, nextState);
        showError('');
        fetchState();
      } catch (err) {
        showError('No se pudo cambiar el Relé ' + ch + ': ' + err.message);
      } finally {
        btn.disabled = false;
      }
    }

    fetchState();
    setInterval(fetchState, 2500);
  </script>
</body>
</html>
)rawliteral";

// Parsea un entero sin signo estricto para evitar que "abc".toInt() devuelva 0
static bool parseStrictNonNegativeInt(const String& raw, int& out) {
  if (raw.length() == 0) {
    return false;
  }
  for (unsigned int i = 0; i < raw.length(); i++) {
    if (!isDigit(raw.charAt(i))) {
      return false;
    }
  }
  out = raw.toInt();
  return true;
}

// Escapa comillas y barras invertidas para emitir cadenas seguras dentro de JSON
static void jsonEscape(const String& src, char* dst, size_t dstSize) {
  if (dst == nullptr || dstSize == 0) {
    return;
  }
  size_t pos = 0;
  for (unsigned int i = 0; i < src.length() && pos + 1 < dstSize; i++) {
    const char c = src.charAt(i);
    if (c == '"' || c == '\\') {
      if (pos + 2 >= dstSize) {
        break;
      }
      dst[pos++] = '\\';
      dst[pos++] = c;
    } else if (static_cast<unsigned char>(c) >= 0x20) {
      dst[pos++] = c;
    }
  }
  dst[pos] = '\0';
}

static void sendJsonError(int httpCode, const char* message) {
  char body[160];
  snprintf(body, sizeof(body), "{\"ok\":false,\"error\":\"%s\"}", message);
  server.send(httpCode, "application/json; charset=utf-8", body);
}

static void handleRoot() {
  server.send_P(200, PSTR("text/html; charset=utf-8"), INDEX_HTML);
}

static void handleGetState() {
  char localTime[32];
  const bool timeSynced = getFormattedLocalTime(localTime, sizeof(localTime));

  const bool wifiConnected = (WiFi.status() == WL_CONNECTED);
  const String ipStr = wifiConnected ? WiFi.localIP().toString() : String("0.0.0.0");
  const int rssi = wifiConnected ? WiFi.RSSI() : 0;

  char escapedSsid[72];
  jsonEscape(wifiConnected ? WiFi.SSID() : String(""), escapedSsid, sizeof(escapedSsid));

  const unsigned long uptimeSec = millis() / 1000UL;

  char json[384];
  snprintf(
      json,
      sizeof(json),
      "{\"relays\":[%d,%d,%d,%d],\"time\":\"%s\",\"timeSynced\":%s,"
      "\"timezone\":\"%s\",\"ip\":\"%s\",\"hostname\":\"%s.local\","
      "\"ssid\":\"%s\",\"rssi\":%d,\"wifiConnected\":%s,\"uptimeSec\":%lu}",
      getRelayState(1) ? 1 : 0,
      getRelayState(2) ? 1 : 0,
      getRelayState(3) ? 1 : 0,
      getRelayState(4) ? 1 : 0,
      localTime,
      timeSynced ? "true" : "false",
      TIMEZONE_LABEL,
      ipStr.c_str(),
      MDNS_HOSTNAME,
      escapedSsid,
      rssi,
      wifiConnected ? "true" : "false",
      uptimeSec);

  server.send(200, "application/json; charset=utf-8", json);
}

static void handlePostRelay() {
  if (!server.hasArg("ch") || !server.hasArg("state")) {
    sendJsonError(400, "Faltan parametros obligatorios: ch (1-4) y state (0 o 1)");
    return;
  }

  int ch = 0;
  int state = 0;
  if (!parseStrictNonNegativeInt(server.arg("ch"), ch)) {
    sendJsonError(400, "Parametro 'ch' invalido: debe ser un entero entre 1 y 4");
    return;
  }
  if (!parseStrictNonNegativeInt(server.arg("state"), state)) {
    sendJsonError(400, "Parametro 'state' invalido: debe ser 0 o 1");
    return;
  }

  if (ch < 1 || ch > NUM_RELAYS) {
    sendJsonError(400, "Parametro 'ch' fuera de rango: permitido 1 a 4");
    return;
  }
  if (state != 0 && state != 1) {
    sendJsonError(400, "Parametro 'state' fuera de rango: permitido 0 o 1");
    return;
  }

  setRelayState(static_cast<uint8_t>(ch), state == 1, "HTTP POST /api/relay");

  char json[96];
  snprintf(json, sizeof(json), "{\"ok\":true,\"ch\":%d,\"state\":%d}", ch, state);
  server.send(200, "application/json; charset=utf-8", json);
}

static void handleNotFound() {
  if (server.uri() == "/api/relay") {
    server.sendHeader("Allow", "POST");
    sendJsonError(405, "Metodo no permitido en /api/relay (usar POST)");
    return;
  }
  if (server.uri() == "/api/state") {
    server.sendHeader("Allow", "GET");
    sendJsonError(405, "Metodo no permitido en /api/state (usar GET)");
    return;
  }
  sendJsonError(404, "Ruta no encontrada");
}

void webServerInit() {
  server.on("/", HTTP_GET, handleRoot);
  server.on("/api/state", HTTP_GET, handleGetState);
  server.on("/api/relay", HTTP_POST, handlePostRelay);
  server.onNotFound(handleNotFound);

  server.begin();
  Serial.printf("[HTTP] Servidor web iniciado en puerto %u\n", WEB_SERVER_PORT);
}

void webServerHandle() {
  server.handleClient();
}
