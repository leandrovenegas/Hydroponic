-- ============================================================================
-- Etapa 2 - Migración 006: Funciones RPC seguras para dispositivos ESP
-- Todas son SECURITY DEFINER con search_path vacío y nombres totalmente
-- calificados. Validan el token al inicio y validan rangos de entrada.
-- ============================================================================

-- 1. Insertar lectura de sensores y actualizar last_seen_at del dispositivo
CREATE OR REPLACE FUNCTION public.device_insert_reading(
  p_device_id uuid,
  p_token text,
  air_temp_c numeric DEFAULT NULL,
  air_humidity_pct numeric DEFAULT NULL,
  water_temp_c numeric DEFAULT NULL,
  ph numeric DEFAULT NULL,
  ec_ms_cm numeric DEFAULT NULL,
  water_level_ok boolean DEFAULT NULL
)
RETURNS bigint
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_reading_id bigint;
BEGIN
  IF NOT private.verify_device_token(p_device_id, p_token) THEN
    RAISE EXCEPTION 'Unauthorized' USING ERRCODE = '42501';
  END IF;

  -- Validación explícita de rangos plausibles antes de insertar
  IF air_temp_c IS NOT NULL AND (air_temp_c < -20 OR air_temp_c > 80) THEN
    RAISE EXCEPTION 'Invalid input: air_temp_c out of range' USING ERRCODE = '22023';
  END IF;

  IF air_humidity_pct IS NOT NULL AND (air_humidity_pct < 0 OR air_humidity_pct > 100) THEN
    RAISE EXCEPTION 'Invalid input: air_humidity_pct out of range' USING ERRCODE = '22023';
  END IF;

  IF water_temp_c IS NOT NULL AND (water_temp_c < -5 OR water_temp_c > 60) THEN
    RAISE EXCEPTION 'Invalid input: water_temp_c out of range' USING ERRCODE = '22023';
  END IF;

  IF ph IS NOT NULL AND (ph < 0 OR ph > 14) THEN
    RAISE EXCEPTION 'Invalid input: ph out of range' USING ERRCODE = '22023';
  END IF;

  IF ec_ms_cm IS NOT NULL AND (ec_ms_cm < 0 OR ec_ms_cm > 20) THEN
    RAISE EXCEPTION 'Invalid input: ec_ms_cm out of range' USING ERRCODE = '22023';
  END IF;

  INSERT INTO public.readings (
    device_id,
    air_temp_c,
    air_humidity_pct,
    water_temp_c,
    ph,
    ec_ms_cm,
    water_level_ok
  )
  VALUES (
    p_device_id,
    air_temp_c,
    air_humidity_pct,
    water_temp_c,
    ph,
    ec_ms_cm,
    water_level_ok
  )
  RETURNING id INTO v_reading_id;

  UPDATE public.devices AS d
  SET last_seen_at = pg_catalog.now()
  WHERE d.id = p_device_id;

  RETURN v_reading_id;
END;
$$;

REVOKE ALL ON FUNCTION public.device_insert_reading(uuid, text, numeric, numeric, numeric, numeric, numeric, boolean) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.device_insert_reading(uuid, text, numeric, numeric, numeric, numeric, numeric, boolean) TO anon, authenticated;

-- 2. Obtener comandos pendientes para el dispositivo
CREATE OR REPLACE FUNCTION public.device_get_pending_commands(
  p_device_id uuid,
  p_token text
)
RETURNS TABLE (
  id bigint,
  relay_channel smallint,
  desired_state boolean
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NOT private.verify_device_token(p_device_id, p_token) THEN
    RAISE EXCEPTION 'Unauthorized' USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  SELECT c.id, c.relay_channel, c.desired_state
  FROM public.commands AS c
  WHERE c.device_id = p_device_id
    AND c.status = 'pending'
  ORDER BY c.created_at ASC, c.id ASC;
END;
$$;

REVOKE ALL ON FUNCTION public.device_get_pending_commands(uuid, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.device_get_pending_commands(uuid, text) TO anon, authenticated;

-- 3. Confirmar ejecución o fallo de un comando perteneciente al dispositivo
CREATE OR REPLACE FUNCTION public.device_ack_command(
  p_device_id uuid,
  p_token text,
  p_command_id bigint,
  p_status text
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_updated_id bigint;
BEGIN
  IF NOT private.verify_device_token(p_device_id, p_token) THEN
    RAISE EXCEPTION 'Unauthorized' USING ERRCODE = '42501';
  END IF;

  IF p_command_id IS NULL THEN
    RAISE EXCEPTION 'Invalid input: command_id is required' USING ERRCODE = '22023';
  END IF;

  IF p_status IS NULL OR p_status NOT IN ('executed', 'failed') THEN
    RAISE EXCEPTION 'Invalid input: status must be executed or failed' USING ERRCODE = '22023';
  END IF;

  UPDATE public.commands AS c
  SET status = p_status,
      executed_at = pg_catalog.now()
  WHERE c.id = p_command_id
    AND c.device_id = p_device_id
    AND c.status = 'pending'
  RETURNING c.id INTO v_updated_id;

  IF v_updated_id IS NULL THEN
    RAISE EXCEPTION 'Command not found or not pending' USING ERRCODE = 'P0002';
  END IF;

  RETURN true;
END;
$$;

REVOKE ALL ON FUNCTION public.device_ack_command(uuid, text, bigint, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.device_ack_command(uuid, text, bigint, text) TO anon, authenticated;

-- 4. Registrar evento de cambio de estado en un canal de relé (1 a 4)
CREATE OR REPLACE FUNCTION public.device_log_relay_event(
  p_device_id uuid,
  p_token text,
  p_relay_channel smallint,
  p_state boolean,
  p_source text
)
RETURNS bigint
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  v_event_id bigint;
BEGIN
  IF NOT private.verify_device_token(p_device_id, p_token) THEN
    RAISE EXCEPTION 'Unauthorized' USING ERRCODE = '42501';
  END IF;

  IF p_relay_channel IS NULL OR p_relay_channel < 1 OR p_relay_channel > 4 THEN
    RAISE EXCEPTION 'Invalid input: relay_channel must be between 1 and 4' USING ERRCODE = '22023';
  END IF;

  IF p_state IS NULL THEN
    RAISE EXCEPTION 'Invalid input: state is required' USING ERRCODE = '22023';
  END IF;

  IF p_source IS NULL OR p_source NOT IN ('schedule', 'manual', 'rule', 'remote') THEN
    RAISE EXCEPTION 'Invalid input: invalid relay event source' USING ERRCODE = '22023';
  END IF;

  INSERT INTO public.relay_events (
    device_id,
    relay_channel,
    state,
    source
  )
  VALUES (
    p_device_id,
    p_relay_channel,
    p_state,
    p_source
  )
  RETURNING id INTO v_event_id;

  RETURN v_event_id;
END;
$$;

REVOKE ALL ON FUNCTION public.device_log_relay_event(uuid, text, smallint, boolean, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.device_log_relay_event(uuid, text, smallint, boolean, text) TO anon, authenticated;

-- 5. Obtener horarios configurados para el dispositivo
CREATE OR REPLACE FUNCTION public.device_get_schedules(
  p_device_id uuid,
  p_token text
)
RETURNS TABLE (
  id bigint,
  relay_channel smallint,
  name text,
  days_of_week smallint[],
  time_on time,
  time_off time,
  enabled boolean,
  updated_at timestamptz
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NOT private.verify_device_token(p_device_id, p_token) THEN
    RAISE EXCEPTION 'Unauthorized' USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  SELECT
    s.id,
    s.relay_channel,
    s.name,
    s.days_of_week,
    s.time_on,
    s.time_off,
    s.enabled,
    s.updated_at
  FROM public.schedules AS s
  WHERE s.device_id = p_device_id
  ORDER BY s.relay_channel ASC, s.id ASC;
END;
$$;

REVOKE ALL ON FUNCTION public.device_get_schedules(uuid, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.device_get_schedules(uuid, text) TO anon, authenticated;

-- 6. Obtener configuración y umbrales del dispositivo
CREATE OR REPLACE FUNCTION public.device_get_settings(
  p_device_id uuid,
  p_token text
)
RETURNS TABLE (
  device_id uuid,
  thresholds jsonb,
  updated_at timestamptz
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $$
BEGIN
  IF NOT private.verify_device_token(p_device_id, p_token) THEN
    RAISE EXCEPTION 'Unauthorized' USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  SELECT
    ds.device_id,
    ds.thresholds,
    ds.updated_at
  FROM public.device_settings AS ds
  WHERE ds.device_id = p_device_id;
END;
$$;

REVOKE ALL ON FUNCTION public.device_get_settings(uuid, text) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.device_get_settings(uuid, text) TO anon, authenticated;
