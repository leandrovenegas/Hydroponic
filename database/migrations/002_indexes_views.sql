-- ============================================================================
-- Etapa 1 - Migración 002: Índices, vista latest_readings y bucket de Storage
-- Script idempotente.
-- ============================================================================

-- Índices para acelerar consultas temporales por dispositivo y cola de comandos
CREATE INDEX IF NOT EXISTS idx_readings_device_recorded_at
  ON public.readings (device_id, recorded_at DESC);

CREATE INDEX IF NOT EXISTS idx_relay_events_device_recorded_at
  ON public.relay_events (device_id, recorded_at DESC);

CREATE INDEX IF NOT EXISTS idx_commands_device_status
  ON public.commands (device_id, status);

-- Vista con la última lectura registrada de cada dispositivo.
-- Se usa security_invoker = true para respetar las políticas RLS del usuario consultante.
CREATE OR REPLACE VIEW public.latest_readings
WITH (security_invoker = true) AS
SELECT DISTINCT ON (r.device_id)
  r.id,
  r.device_id,
  r.recorded_at,
  r.air_temp_c,
  r.air_humidity_pct,
  r.water_temp_c,
  r.ph,
  r.ec_ms_cm,
  r.water_level_ok
FROM public.readings AS r
ORDER BY r.device_id, r.recorded_at DESC, r.id DESC;

COMMENT ON VIEW public.latest_readings IS 'Última lectura disponible por cada dispositivo.';

-- Bucket privado de Supabase Storage para las fotografías del cultivo
INSERT INTO storage.buckets (id, name, public)
VALUES ('plant-photos', 'plant-photos', false)
ON CONFLICT (id) DO UPDATE
  SET name = EXCLUDED.name,
      public = false;
