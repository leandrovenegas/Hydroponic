# Hydroponic

Sistema de hidroponía automatizada para cultivo de pimentones basado en ESP8266/ESP32, Supabase, cámara IP y panel web.

## Arquitectura

- **ESP8266/ESP32 (`firmware/`):** lee sensores, controla actuadores (relés) y envía las lecturas a Supabase. Ejecuta los horarios de forma local aunque no haya conexión a internet.
- **Servidor de captura (`capture-server/`):** obtiene instantáneas de la cámara IP y sube las fotos a Supabase Storage.
- **Base de datos y almacenamiento (`database/migrations/`):** esquema SQL, políticas RLS y Storage en Supabase.
- **Panel web y alertas (`dashboard/`):** leen lecturas, estados e imágenes desde Supabase y envían notificaciones.

## Estructura del proyecto

```text
Hydroponic/
├── firmware/              # Código del ESP8266/ESP32
├── database/
│   └── migrations/        # Scripts SQL numerados
├── capture-server/        # Servidor de captura de fotos de la cámara IP
├── dashboard/             # Panel web
└── docs/                  # Diagramas, etapas y decisiones técnicas
```

## Etapas del proyecto

- [x] **Etapa 0:** Repositorio y entorno
- [x] **Etapa 1:** Base de datos en Supabase (SQL)
- [x] **Etapa 2:** Seguridad y RLS
- [ ] **Etapa 3:** Firmware base (WiFi, servidor web, relés) *(en progreso — Etapa 3a en `firmware/`)*
- [ ] **Etapa 4:** Sensores y envío de lecturas
- [ ] **Etapa 5:** Horarios, reglas y comandos
- [ ] **Etapa 6:** Cámara y servidor de captura
- [ ] **Etapa 7:** Panel web
- [ ] **Etapa 8:** Alertas
- [ ] **Etapa 9:** Pruebas y puesta en marcha

## Reglas de seguridad

- La clave `service_role` de Supabase **nunca** va en el ESP ni en el repositorio.
- No subir archivos `.env`, credenciales WiFi, tokens ni claves privadas al repositorio; usar `.env.example` como plantilla sin valores reales.
