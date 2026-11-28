-- ============================================================================
-- Etapa 1 - Migración 004: Datos de prueba (SEED)
-- Inserta 1 dispositivo de prueba claramente identificado y 3 lecturas de
-- ejemplo. Es idempotente y fácil de limpiar.
-- ============================================================================

-- Dispositivo de prueba con UUID fijo y prefijo [TEST]
INSERT INTO public.devices (id, name, location, is_active, last_seen_at)
VALUES (
  '00000000-0000-4000-8000-000000000001'::uuid,
  '[TEST] ESP32 Pimentones 01',
  '[TEST] Bancada piloto',
  true,
  now()
)
ON CONFLICT (id) DO NOTHING;

-- 3 lecturas de ejemplo escalonadas en el tiempo (solo si aún no existen para este dispositivo)
INSERT INTO public.readings (
  device_id,
  recorded_at,
  air_temp_c,
  air_humidity_pct,
  water_temp_c,
  ph,
  ec_ms_cm,
  water_level_ok
)
SELECT
  v.device_id,
  v.recorded_at,
  v.air_temp_c,
  v.air_humidity_pct,
  v.water_temp_c,
  v.ph,
  v.ec_ms_cm,
  v.water_level_ok
FROM (
  VALUES
    ('00000000-0000-4000-8000-000000000001'::uuid, now() - interval '20 minutes', 23.40, 64.50, 20.80, 5.90, 1.850, true),
    ('00000000-0000-4000-8000-000000000001'::uuid, now() - interval '10 minutes', 24.10, 62.00, 21.10, 5.95, 1.880, true),
    ('00000000-0000-4000-8000-000000000001'::uuid, now(),                       24.60, 60.20, 21.30, 6.00, 1.900, true)
) AS v(device_id, recorded_at, air_temp_c, air_humidity_pct, water_temp_c, ph, ec_ms_cm, water_level_ok)
WHERE NOT EXISTS (
  SELECT 1
  FROM public.readings AS r
  WHERE r.device_id = '00000000-0000-4000-8000-000000000001'::uuid
);

-- ============================================================================
-- Limpieza de datos de prueba (ejecutar manualmente cuando ya no se necesiten):
-- Al borrar el dispositivo de prueba, ON DELETE CASCADE elimina sus lecturas.
-- DELETE FROM public.devices WHERE id = '00000000-0000-4000-8000-000000000001'::uuid;
-- ============================================================================
