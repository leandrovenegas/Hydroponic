# Modelo de seguridad — Hydroponic

## Principios generales

1. **La clave `anon` de Supabase es pública.** Vive dentro del firmware del ESP8266/ESP32 y del panel web, por lo que cualquier persona podría extraerla. Toda la seguridad recae en **RLS**, en las funciones **RPC** y en la validación de **tokens por dispositivo**.
2. **El ESP nunca accede directamente a las tablas.** El rol `anon` no tiene políticas RLS en ninguna tabla de `public` ni en `storage.objects`. El ESP solo puede invocar funciones RPC `SECURITY DEFINER` (`SET search_path = ''`) que exigen `(p_device_id, p_token)`.
3. **Los tokens de dispositivo nunca se guardan en texto plano.** En la base de datos (`private.device_tokens`) únicamente se almacena el hash SHA-256 en hexadecimal. El esquema `private` no está expuesto por la API ni es accesible para `anon` o `authenticated`.
4. **El panel web usa Supabase Auth + lista blanca.** Solo los usuarios presentes en `public.admin_users` (`public.is_admin()`) tienen permisos de lectura y de escritura controlada (comandos, horarios, umbrales y resolución de alertas).
5. **La vista `latest_readings` respeta RLS.** Está configurada con `security_invoker = true`, de modo que aplica las políticas de `public.readings` según el usuario que consulta.
6. **El bucket `plant-photos` es privado.** Solo los administradores autenticados pueden leer fotos vía RLS; la subida la realiza el servidor de captura con su propia credencial privada, nunca con `anon`.

## Qué es público vs. qué es secreto

| Elemento | Clasificación | Dónde vive |
| --- | --- | --- |
| `SUPABASE_URL` | Público | Firmware ESP, panel web, servidor de captura |
| `SUPABASE_ANON_KEY` | Público (tratado como tal) | Firmware ESP, panel web |
| `device_token` (32 bytes hex) | **Secreto por dispositivo** | Memoria/configuración local del ESP (sin subir a Git); solo su hash SHA-256 en `private.device_tokens` |
| Credencial del servidor de captura | **Secreto de servidor** | `.env` local del `capture-server` (fuera de Git) |
| Credenciales WiFi y tokens Telegram | **Secreto** | Configuración local del dispositivo/servidor (fuera de Git) |
| Clave `service_role` de Supabase | **Secreto crítico** | Solo servidor de backend de confianza si aplica; **prohibida** en ESP y repositorio |

## Qué NUNCA va en el ESP ni en el repositorio

- Clave `service_role` de Supabase.
- Tokens de dispositivo en texto plano o hashes de producción.
- SSID/contraseñas WiFi reales (`secrets.h`, `wifi_credentials.h`, etc.).
- Archivos `.env`, certificados privados, claves SSH o tokens de Telegram reales.
- Correos electrónicos personales o credenciales de cuentas de administración.

## Cómo emitir, revocar y rotar tokens de dispositivo

Usa la plantilla manual [008_create_device_token.sql](../database/migrations/008_create_device_token.sql) en el **SQL Editor** de Supabase:

1. **Emisión inicial:** ejecuta el **Paso A** para generar 32 bytes aleatorios en hexadecimal, guardar únicamente su hash SHA-256 en `private.device_tokens` y mostrar el token en texto claro una sola vez para cargarlo en el ESP.
2. **Revocación inmediata (emergencia):** ejecuta el **Paso B** para marcar `revoked_at = now()` en los tokens activos del dispositivo comprometido.
3. **Rotación sin tiempo de inactividad:** ejecuta el **Paso A** para crear un nuevo token, actualiza y verifica el ESP con el token nuevo y finalmente ejecuta el **Paso C** conservando únicamente el nuevo `token_id`.
