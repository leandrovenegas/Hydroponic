# Firmware ESP8266 — Hydroponic (Etapa 3a)

Firmware base para **NodeMCU v3 Lolin (ESP8266)** con arranque seguro de 4 relés, portal cautivo WiFi, botón de borrado de credenciales, hora NTP (Chile), mDNS y servidor web local con API REST.

> [!WARNING]
> **Aviso de seguridad:** Este servidor web local **no tiene autenticación** y está pensado **únicamente para uso dentro de la red doméstica (LAN)**. No expongas la placa a internet ni abras puertos (port forwarding) en el router.

---

## Hardware y pinout

- **Placa:** NodeMCU v3 Lolin (ESP8266 / ESP-12E)
- **Módulo de relés:** 4 canales **activo en LOW** (`LOW` = encendido, `HIGH` = apagado)
- **Botón FLASH:** integrado en la placa (`D3` / `GPIO0`, activo en `LOW`)
- **LED de prueba:** `LED_BUILTIN` (`D4` / `GPIO2`, activo en `LOW`), refleja el estado del **Relé 1** para poder probar sin tener el módulo de relés conectado.

| Función | Pin NodeMCU | GPIO | Notas |
| --- | --- | --- | --- |
| Relé 1 | `D1` | `GPIO5` | Reflejado en `LED_BUILTIN` |
| Relé 2 | `D2` | `GPIO4` | — |
| Relé 3 | `D5` | `GPIO14` | — |
| Relé 4 | `D6` | `GPIO12` | — |
| Botón FLASH | `D3` | `GPIO0` | Mantener 5 s para borrar WiFi |
| LED integrado | `LED_BUILTIN` | `GPIO2` | Solo espejo de Relé 1 (no usar como relé) |

> No se utilizan `D3`, `D4` ni `D8` para controlar relés para garantizar un arranque seguro del ESP8266. Al iniciar `setup()`, los 4 pines se ponen en `HIGH` (apagados) antes de encender el WiFi.

---

## Requisitos en Arduino IDE (2.3.11 en Ubuntu)

### 1. Gestor de placas (Board Manager)
- **esp8266** por **ESP8266 Community** — versión **3.1.2**
  - URL de gestor adicional (si no la tienes): `https://arduino.esp8266.com/stable/package_esp8266com_index.json`
  - Incluye las librerías integradas del core: `ESP8266WiFi`, `ESP8266WebServer`, `ESP8266mDNS` y `DNSServer`.

### 2. Librerías externas (Library Manager)
Instala desde **Programa -> Incluir Librería -> Administrar Bibliotecas...**:
- **WiFiManager** por **tzapu** — versión **2.0.17** (compatible con la serie 2.0.x)

---

## Selección de placa, puerto y subida

1. Conecta la NodeMCU v3 Lolin por USB (con cable de datos).
2. En Arduino IDE abre [hydroponic_firmware.ino](./hydroponic_firmware/hydroponic_firmware.ino). Se cargarán automáticamente todas las pestañas (`config.h`, `relays.h`, `relays.cpp`, `wifi_portal.h`, `wifi_portal.cpp`, `web_server.h`, `web_server.cpp`).
3. Configura en el menú **Herramientas**:
   - **Placa:** `NodeMCU 1.0 (ESP-12E Module)` (corresponde a `esp8266:esp8266:nodemcuv2`)
   - **Upload Speed:** `115200` (puedes usar `921600` si tu adaptador CH340 es estable)
   - **Puerto:** `/dev/ttyUSB0` (puede variar a `/dev/ttyUSB1` o `/dev/ttyACM0`)
4. Haz clic en **Verificar** (✓) y luego en **Subir** (→).
5. Abre el **Monitor Serie** a **115200 baudios** para ver los mensajes de arranque, IP, SSID y cambios de relés.

---

## Hora NTP y zona horaria

Se usa `configTime()` con la regla POSIX TZ vigente para Chile continental (`America/Santiago`, DS 1286/2018 y DS 224/2022):

```text
<-04>4<-03>,M9.1.6/24,M4.1.6/24
```

- **Horario de verano (`-03`, UTC-3):** comienza a las 24:00 del primer sábado de septiembre (`M9.1.6/24`).
- **Horario de invierno (`-04`, UTC-4):** comienza a las 24:00 del primer sábado de abril (`M4.1.6/24`).

---

## Cómo probar

### 1. Portal de configuración WiFi
1. Al encender sin credenciales guardadas (o si falla la conexión), la placa crea el punto de acceso **`Reles-Config`** (sin contraseña).
2. Conéctate desde tu celular o PC a la red **`Reles-Config`**.
3. Se abrirá el portal cautivo automáticamente; si no se abre, entra a `http://192.168.4.1`.
4. Selecciona tu red WiFi doméstica, ingresa la clave y guarda.
5. Si no se configura en **180 segundos**, la placa se reinicia para reintentar.
6. Para borrar las credenciales guardadas en flash, mantén presionado el botón **FLASH (`D3`)** durante **5 segundos** con la placa encendida: parpadeará el LED 3 veces y reiniciará en modo portal.

### 2. Página web local y mDNS
- Desde un equipo en la misma red WiFi, abre:
  - `http://reles.local/` (mDNS)
  - o `http://<IP_DEL_ESP8266>/` (la IP impresa en el Monitor Serie)
- Verás 4 botones (`Relé 1` a `Relé 4`) con estado `ENCENDIDO`/`APAGADO` actualizado vía `fetch()` sin recargar la página.
- Al encender/apagar el **Relé 1**, el **LED integrado** de la placa se encenderá/apagará al mismo tiempo.

### 3. Endpoints HTTP (`GET /api/state` y `POST /api/relay`)

Consultar estado actual:
```bash
curl http://reles.local/api/state
```

Respuesta esperada (`200 OK`):
```json
{
  "relays": [0, 0, 0, 0],
  "time": "2026-12-08 14:55:14",
  "timeSynced": true,
  "timezone": "America/Santiago",
  "ip": "192.168.1.50",
  "hostname": "reles.local",
  "ssid": "MiRedWiFi",
  "rssi": -58,
  "wifiConnected": true,
  "uptimeSec": 120
}
```

Cambiar un relé (`ch`: `1` a `4`, `state`: `0` apagado / `1` encendido):
```bash
curl -X POST -d "ch=1&state=1" http://reles.local/api/relay
```

Pruebas de validación (devuelven `400 Bad Request`):
```bash
curl -i -X POST -d "ch=5&state=1" http://reles.local/api/relay
curl -i -X POST -d "ch=1&state=2" http://reles.local/api/relay
curl -i -X POST -d "ch=abc&state=1" http://reles.local/api/relay
```

---

## Problemas comunes

- **No aparece `/dev/ttyUSB0` en Ubuntu:**
  - Verifica que el cable USB transfiera datos (no sea solo de carga).
  - Agrega tu usuario al grupo `dialout` y reinicia sesión:
    ```bash
    sudo usermod -aG dialout $USER
    ```
  - Si `brltty` interfiere con el chip CH340 en Ubuntu, verifica `dmesg | grep tty` tras conectar la placa.
- **No abre `http://reles.local`:**
  - En Ubuntu asegúrate de tener `avahi-daemon` activo.
  - En algunos celulares Android antiguos mDNS no resuelve `.local`; en ese caso usa directamente la dirección IP que muestra el Monitor Serie.
- **El portal cautivo `Reles-Config` no aparece automáticamente en el navegador:**
  - Abre manualmente `http://192.168.4.1` mientras estás conectado a la red `Reles-Config`.
- **La hora aparece como `"No sincronizada"`:**
  - Espera unos segundos tras conectar al WiFi o comprueba que tu red doméstica permita tráfico NTP (UDP puerto 123).
- **Olvidé o cambié la clave del WiFi:**
  - Mantén presionado el botón **FLASH** (`D3`) por 5 segundos con la placa encendida para borrar credenciales y volver a abrir `Reles-Config`.
