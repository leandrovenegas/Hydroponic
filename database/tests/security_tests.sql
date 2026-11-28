-- ============================================================================
-- Pruebas manuales de seguridad y RLS para ejecutar en el SQL Editor de Supabase
-- Verifica aislamiento de anon, validación de tokens en RPC y permisos de admin.
-- No contiene secretos: genera un token efímero en memoria y limpia al final.
-- ============================================================================

DO $$
DECLARE
  v_dev_a uuid := '00000000-0000-4000-8000-0000000000a1';
  v_dev_b uuid := '00000000-0000-4000-8000-0000000000b2';
  v_tok_a text := encode(gen_random_bytes(32), 'hex');
  v_tok_b text := encode(gen_random_bytes(32), 'hex');
  v_non_admin_uid uuid := '00000000-0000-4000-8000-000000000999';
  v_admin_uid uuid;
  v_admin_inserted boolean := false;
  v_count bigint;
  v_reading_id bigint;
BEGIN
  -- Preparación temporal (como rol propietario en SQL Editor)
  INSERT INTO public.devices (id, name, location, is_active)
  VALUES
    (v_dev_a, '[SEC-TEST] Device A', '[SEC-TEST]', true),
    (v_dev_b, '[SEC-TEST] Device B', '[SEC-TEST]', true)
  ON CONFLICT (id) DO NOTHING;

  INSERT INTO private.device_tokens (device_id, token_hash)
  VALUES
    (v_dev_a, encode(pg_catalog.sha256(convert_to(v_tok_a, 'UTF8')), 'hex')),
    (v_dev_b, encode(pg_catalog.sha256(convert_to(v_tok_b, 'UTF8')), 'hex'));

  -- --------------------------------------------------------------------------
  -- Prueba 1: anon intenta SELECT en readings -> debe fallar o devolver 0 filas
  -- --------------------------------------------------------------------------
  BEGIN
    SET LOCAL ROLE anon;
    BEGIN
      SELECT count(*) INTO v_count FROM public.readings;
      IF v_count <> 0 THEN
        RAISE EXCEPTION 'FALLO Prueba 1: anon leyó % filas de readings', v_count;
      END IF;
      RAISE NOTICE 'OK Prueba 1: anon obtuvo 0 filas en readings.';
    EXCEPTION
      WHEN insufficient_privilege THEN
        RAISE NOTICE 'OK Prueba 1: anon recibió permission denied en readings.';
    END;
    RESET ROLE;
  EXCEPTION WHEN OTHERS THEN
    RESET ROLE;
    RAISE;
  END;

  -- --------------------------------------------------------------------------
  -- Prueba 2: anon llama device_insert_reading con token inválido -> debe fallar
  -- --------------------------------------------------------------------------
  BEGIN
    SET LOCAL ROLE anon;
    BEGIN
      PERFORM public.device_insert_reading(v_dev_a, 'token-invalido', 24.0, 60.0, 21.0, 6.0, 1.8, true);
      RAISE EXCEPTION 'FALLO Prueba 2: device_insert_reading aceptó un token inválido';
    EXCEPTION
      WHEN insufficient_privilege THEN
        IF SQLERRM <> 'Unauthorized' THEN
          RAISE EXCEPTION 'FALLO Prueba 2: error inesperado (%).', SQLERRM;
        END IF;
        RAISE NOTICE 'OK Prueba 2: device_insert_reading rechazó el token inválido.';
    END;
    RESET ROLE;
  EXCEPTION WHEN OTHERS THEN
    RESET ROLE;
    RAISE;
  END;

  -- --------------------------------------------------------------------------
  -- Prueba 3: anon llama device_insert_reading con token correcto -> debe funcionar
  -- --------------------------------------------------------------------------
  BEGIN
    SET LOCAL ROLE anon;
    v_reading_id := public.device_insert_reading(
      v_dev_a,
      v_tok_a,
      25.20,
      58.50,
      21.40,
      6.10,
      1.920,
      true
    );
    IF v_reading_id IS NULL THEN
      RAISE EXCEPTION 'FALLO Prueba 3: device_insert_reading devolvió NULL';
    END IF;
    RAISE NOTICE 'OK Prueba 3: device_insert_reading insertó lectura id=%.', v_reading_id;
    RESET ROLE;
  EXCEPTION WHEN OTHERS THEN
    RESET ROLE;
    RAISE;
  END;

  -- --------------------------------------------------------------------------
  -- Prueba 4: device_get_pending_commands con token de otro dispositivo -> debe fallar
  -- --------------------------------------------------------------------------
  BEGIN
    SET LOCAL ROLE anon;
    BEGIN
      PERFORM * FROM public.device_get_pending_commands(v_dev_a, v_tok_b);
      RAISE EXCEPTION 'FALLO Prueba 4: aceptó token de Device B para consultar Device A';
    EXCEPTION
      WHEN insufficient_privilege THEN
        IF SQLERRM <> 'Unauthorized' THEN
          RAISE EXCEPTION 'FALLO Prueba 4: error inesperado (%).', SQLERRM;
        END IF;
        RAISE NOTICE 'OK Prueba 4: rechazó token cruzado entre dispositivos.';
    END;
    RESET ROLE;
  EXCEPTION WHEN OTHERS THEN
    RESET ROLE;
    RAISE;
  END;

  -- --------------------------------------------------------------------------
  -- Prueba 5: authenticated sin estar en admin_users -> no ve nada
  -- --------------------------------------------------------------------------
  BEGIN
    PERFORM set_config('request.jwt.claim.sub', v_non_admin_uid::text, true);
    PERFORM set_config('request.jwt.claims', json_build_object('sub', v_non_admin_uid, 'role', 'authenticated')::text, true);
    SET LOCAL ROLE authenticated;

    SELECT count(*) INTO v_count FROM public.readings;
    IF v_count <> 0 THEN
      RAISE EXCEPTION 'FALLO Prueba 5: usuario no admin vio % filas en readings', v_count;
    END IF;

    SELECT count(*) INTO v_count FROM public.latest_readings;
    IF v_count <> 0 THEN
      RAISE EXCEPTION 'FALLO Prueba 5: usuario no admin vio % filas en latest_readings', v_count;
    END IF;

    RAISE NOTICE 'OK Prueba 5: authenticated fuera de admin_users ve 0 filas.';
    RESET ROLE;
  EXCEPTION WHEN OTHERS THEN
    RESET ROLE;
    RAISE;
  END;

  -- --------------------------------------------------------------------------
  -- Prueba 6: authenticated admin -> lee todo (requiere al menos 1 usuario en auth.users)
  -- --------------------------------------------------------------------------
  SELECT id INTO v_admin_uid FROM auth.users ORDER BY created_at ASC LIMIT 1;

  IF v_admin_uid IS NULL THEN
    RAISE NOTICE 'OMITIDA Prueba 6: crea primero un usuario en Authentication > Users para probar admin_users.';
  ELSE
    IF NOT EXISTS (SELECT 1 FROM public.admin_users WHERE user_id = v_admin_uid) THEN
      INSERT INTO public.admin_users (user_id) VALUES (v_admin_uid);
      v_admin_inserted := true;
    END IF;

    BEGIN
      PERFORM set_config('request.jwt.claim.sub', v_admin_uid::text, true);
      PERFORM set_config('request.jwt.claims', json_build_object('sub', v_admin_uid, 'role', 'authenticated')::text, true);
      SET LOCAL ROLE authenticated;

      SELECT count(*) INTO v_count FROM public.readings WHERE device_id = v_dev_a;
      IF v_count < 1 THEN
        RAISE EXCEPTION 'FALLO Prueba 6: admin no pudo leer readings del dispositivo de prueba';
      END IF;

      SELECT count(*) INTO v_count FROM public.latest_readings WHERE device_id = v_dev_a;
      IF v_count <> 1 THEN
        RAISE EXCEPTION 'FALLO Prueba 6: admin no vio la fila esperada en latest_readings';
      END IF;

      RAISE NOTICE 'OK Prueba 6: authenticated admin leyó readings y latest_readings correctamente.';
      RESET ROLE;
    EXCEPTION WHEN OTHERS THEN
      RESET ROLE;
      RAISE;
    END;
  END IF;

  -- --------------------------------------------------------------------------
  -- Limpieza de los datos de prueba creados por este script
  -- --------------------------------------------------------------------------
  IF v_admin_inserted AND v_admin_uid IS NOT NULL THEN
    DELETE FROM public.admin_users WHERE user_id = v_admin_uid;
  END IF;

  DELETE FROM public.devices WHERE id IN (v_dev_a, v_dev_b);

  RAISE NOTICE 'Limpieza completada correctamente.';
END;
$$;
