-- ============================================================================
-- Etapa 2 - Migración 007: Administradores, políticas RLS y Storage
-- Script idempotente. Sin políticas para anon en ninguna tabla ni bucket.
-- ============================================================================

-- 1. Lista blanca de usuarios de Supabase Auth autorizados para el panel web
CREATE TABLE IF NOT EXISTS public.admin_users (
  user_id uuid PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  created_at timestamptz NOT NULL DEFAULT now()
);

COMMENT ON TABLE public.admin_users IS 'Usuarios de auth.users autorizados a operar el panel web.';

ALTER TABLE public.admin_users ENABLE ROW LEVEL SECURITY;

-- Un usuario autenticado solo puede consultar su propio registro en admin_users
DROP POLICY IF EXISTS "admin_users_select_own" ON public.admin_users;
CREATE POLICY "admin_users_select_own"
  ON public.admin_users
  FOR SELECT
  TO authenticated
  USING (user_id = auth.uid());

-- Función auxiliar para validar si el usuario autenticado actual es administrador
CREATE OR REPLACE FUNCTION public.is_admin()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.admin_users AS au
    WHERE au.user_id = auth.uid()
  );
$$;

REVOKE ALL ON FUNCTION public.is_admin() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.is_admin() TO authenticated;

-- 2. Políticas SELECT para authenticated solo si public.is_admin() en todas las tablas

DROP POLICY IF EXISTS "admins_select_devices" ON public.devices;
CREATE POLICY "admins_select_devices"
  ON public.devices FOR SELECT TO authenticated
  USING (public.is_admin());

DROP POLICY IF EXISTS "admins_select_readings" ON public.readings;
CREATE POLICY "admins_select_readings"
  ON public.readings FOR SELECT TO authenticated
  USING (public.is_admin());

DROP POLICY IF EXISTS "admins_select_relay_events" ON public.relay_events;
CREATE POLICY "admins_select_relay_events"
  ON public.relay_events FOR SELECT TO authenticated
  USING (public.is_admin());

DROP POLICY IF EXISTS "admins_select_schedules" ON public.schedules;
CREATE POLICY "admins_select_schedules"
  ON public.schedules FOR SELECT TO authenticated
  USING (public.is_admin());

DROP POLICY IF EXISTS "admins_select_device_settings" ON public.device_settings;
CREATE POLICY "admins_select_device_settings"
  ON public.device_settings FOR SELECT TO authenticated
  USING (public.is_admin());

DROP POLICY IF EXISTS "admins_select_commands" ON public.commands;
CREATE POLICY "admins_select_commands"
  ON public.commands FOR SELECT TO authenticated
  USING (public.is_admin());

DROP POLICY IF EXISTS "admins_select_photos" ON public.photos;
CREATE POLICY "admins_select_photos"
  ON public.photos FOR SELECT TO authenticated
  USING (public.is_admin());

DROP POLICY IF EXISTS "admins_select_alerts" ON public.alerts;
CREATE POLICY "admins_select_alerts"
  ON public.alerts FOR SELECT TO authenticated
  USING (public.is_admin());

-- 3. Políticas de escritura específicas para admins desde el panel web

-- commands: solo INSERT (encolar comandos remotos)
DROP POLICY IF EXISTS "admins_insert_commands" ON public.commands;
CREATE POLICY "admins_insert_commands"
  ON public.commands FOR INSERT TO authenticated
  WITH CHECK (public.is_admin());

-- schedules: INSERT, UPDATE, DELETE
DROP POLICY IF EXISTS "admins_insert_schedules" ON public.schedules;
CREATE POLICY "admins_insert_schedules"
  ON public.schedules FOR INSERT TO authenticated
  WITH CHECK (public.is_admin());

DROP POLICY IF EXISTS "admins_update_schedules" ON public.schedules;
CREATE POLICY "admins_update_schedules"
  ON public.schedules FOR UPDATE TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

DROP POLICY IF EXISTS "admins_delete_schedules" ON public.schedules;
CREATE POLICY "admins_delete_schedules"
  ON public.schedules FOR DELETE TO authenticated
  USING (public.is_admin());

-- device_settings: INSERT, UPDATE, DELETE
DROP POLICY IF EXISTS "admins_insert_device_settings" ON public.device_settings;
CREATE POLICY "admins_insert_device_settings"
  ON public.device_settings FOR INSERT TO authenticated
  WITH CHECK (public.is_admin());

DROP POLICY IF EXISTS "admins_update_device_settings" ON public.device_settings;
CREATE POLICY "admins_update_device_settings"
  ON public.device_settings FOR UPDATE TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

DROP POLICY IF EXISTS "admins_delete_device_settings" ON public.device_settings;
CREATE POLICY "admins_delete_device_settings"
  ON public.device_settings FOR DELETE TO authenticated
  USING (public.is_admin());

-- alerts: UPDATE (para marcar alertas como resueltas)
DROP POLICY IF EXISTS "admins_update_alerts" ON public.alerts;
CREATE POLICY "admins_update_alerts"
  ON public.alerts FOR UPDATE TO authenticated
  USING (public.is_admin())
  WITH CHECK (public.is_admin());

-- 4. Políticas de Storage: lectura en bucket privado plant-photos solo para admins.
-- La subida la realiza el servidor de captura con su propia credencial, nunca anon.
DROP POLICY IF EXISTS "admins_read_plant_photos" ON storage.objects;
CREATE POLICY "admins_read_plant_photos"
  ON storage.objects FOR SELECT TO authenticated
  USING (bucket_id = 'plant-photos' AND public.is_admin());

-- 5. Confirmar explícitamente que la vista latest_readings respeta RLS del invocante
ALTER VIEW public.latest_readings SET (security_invoker = true);
