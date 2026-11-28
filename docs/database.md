# Modelo de base de datos (Supabase / PostgreSQL)

Todas las tablas usan nombres en `snake_case`, marcas de tiempo en `timestamptz` (UTC) y tienen **Row Level Security (RLS)** habilitado por defecto (las políticas de acceso se definirán en la Etapa 2).

## Diagrama ERD

```mermaid
erDiagram
    devices ||--o{ readings : "registra"
    devices ||--o{ relay_events : "genera"
    devices ||--o{ schedules : "programa"
    devices ||--o| device_settings : "configura"
    devices ||--o{ commands : "recibe"
    devices ||--o{ photos : "almacena"
    devices ||--o{ alerts : "emite"
    readings ||--o{ photos : "asocia"

    devices {
        uuid id PK
        text name
        text location
        boolean is_active
        timestamptz created_at
        timestamptz last_seen_at
    }

    readings {
        bigint id PK
        uuid device_id FK
        timestamptz recorded_at
        numeric air_temp_c
        numeric air_humidity_pct
        numeric water_temp_c
        numeric ph
        numeric ec_ms_cm
        boolean water_level_ok
    }

    relay_events {
        bigint id PK
        uuid device_id FK
        smallint relay_channel
        boolean state
        text source
        timestamptz recorded_at
    }

    schedules {
        bigint id PK
        uuid device_id FK
        smallint relay_channel
        text name
        smallint_array days_of_week
        time time_on
        time time_off
        boolean enabled
        timestamptz updated_at
    }

    device_settings {
        uuid device_id PK,FK
        jsonb thresholds
        timestamptz updated_at
    }

    commands {
        bigint id PK
        uuid device_id FK
        smallint relay_channel
        boolean desired_state
        text status
        timestamptz created_at
        timestamptz executed_at
    }

    photos {
        bigint id PK
        uuid device_id FK
        timestamptz taken_at
        text storage_path
        bigint reading_id FK
    }

    alerts {
        bigint id PK
        uuid device_id FK
        text type
        text message
        numeric value
        timestamptz created_at
        timestamptz resolved_at
    }
```

## Propósito de cada tabla, vista y bucket

- `devices`: Registra cada controlador ESP8266/ESP32, su ubicación, estado activo y última conexión.
- `readings`: Almacena las series temporales de sensores ambientales y de agua (nullable por tolerancia a fallos y con `CHECK` de rangos plausibles).
- `relay_events`: Audita cada cambio de estado de los 4 canales de relé indicando su origen (`schedule`, `manual`, `rule`, `remote`).
- `schedules`: Define los horarios de encendido y apagado por canal de relé que el ESP ejecuta localmente incluso sin internet.
- `device_settings`: Guarda en `jsonb` los umbrales operativos de cada dispositivo (ventilador, pH, EC y temperatura del agua).
- `commands`: Cola de comandos remotos enviados desde el panel web hacia un dispositivo y su estado de ejecución.
- `photos`: Indexa las rutas en Storage de las fotografías tomadas por la cámara IP y las vincula opcionalmente con una lectura.
- `alerts`: Registra alertas por valores fuera de umbral o anomalías junto con su marca de resolución.
- `latest_readings` *(vista)*: Expone la lectura más reciente registrada por cada dispositivo.
- `plant-photos` *(bucket privado)*: Almacena en Supabase Storage las imágenes capturadas del cultivo sin acceso público directo.
