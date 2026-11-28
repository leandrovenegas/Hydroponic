-- ============================================================================
-- Etapa 2 - Plantilla 008: Generación, revocación y rotación de token de dispositivo
-- ADVERTENCIA: NO ejecutar en migraciones automáticas ni guardar su salida en Git.
-- Ejecutar manualmente en el SQL Editor de Supabase cuando se aprovisione el ESP.
-- ============================================================================

-- ----------------------------------------------------------------------------
-- PASO A: Generar un token aleatorio de 32 bytes (64 caracteres hex), guardar
-- solo su hash SHA-256 en private.device_tokens y mostrar el token UNA vez.
-- Reemplaza el UUID si corresponde a otro dispositivo distinto al de prueba.
-- ----------------------------------------------------------------------------
WITH nuevo_token AS (
  SELECT encode(gen_random_bytes(32), 'hex') AS plain_token
),
inserted AS (
  INSERT INTO private.device_tokens (device_id, token_hash)
  SELECT
    '00000000-0000-4000-8000-000000000001'::uuid,
    encode(pg_catalog.sha256(convert_to(plain_token, 'UTF8')), 'hex')
  FROM nuevo_token
  RETURNING id, device_id, created_at
)
SELECT
  i.id AS token_id,
  i.device_id,
  i.created_at,
  nt.plain_token AS token_texto_claro_copiar_ahora
FROM inserted AS i
CROSS JOIN nuevo_token AS nt;

-- ----------------------------------------------------------------------------
-- PASO B (REVOCAR): Deshabilita inmediatamente todos los tokens activos de un
-- dispositivo (por ejemplo, ante pérdida o compromiso del ESP).
-- ----------------------------------------------------------------------------
-- UPDATE private.device_tokens
-- SET revoked_at = now()
-- WHERE device_id = '00000000-0000-4000-8000-000000000001'::uuid
--   AND revoked_at IS NULL;

-- ----------------------------------------------------------------------------
-- PASO C (ROTAR SIN TIEMPO DE INACTIVIDAD):
-- 1. Ejecuta el PASO A para emitir un nuevo token_id y cópialo al firmware.
-- 2. Verifica que el ESP ya autentica con el token nuevo.
-- 3. Revoca los tokens anteriores conservando únicamente el nuevo token_id:
-- ----------------------------------------------------------------------------
-- UPDATE private.device_tokens
-- SET revoked_at = now()
-- WHERE device_id = '00000000-0000-4000-8000-000000000001'::uuid
--   AND revoked_at IS NULL
--   AND id <> 999999; -- Reemplazar 999999 por el nuevo token_id devuelto en el PASO A
