# SUPABASE_STAGE_1 — Base de datos y seguridad

**Etapa 1.1 implementada y verificada en PostgreSQL local el 2026-12-14.** Se corrigió la migración existente. La base inicial de OpenCode registró 78/78 pruebas el 2026-12-06. El proyecto remoto `mbarete-posada` sigue pendiente de migración y verificación. El formulario continúa desconectado. [Estado actual](CURRENT_STATE.md) · [Roadmap](ROADMAP.md).

## Envío y moderación

- Solo `service_role` puede invocar `submit_guest_memory`. Pasá `p_consent_given = true` desde la aceptación real del huésped y `p_consent_version = 'v1'` desde el contrato del formulario. Si cambia el texto de autorización, coordiná el cambio de versión entre formulario, Edge Function y RPC. Los recuerdos ya guardados conservan su versión original.
- `p_client_ip` es obligatoria y debe ser una dirección IPv4 o IPv6 individual. La Edge Function debe obtenerla de metadatos o cabeceras establecidas y saneadas por el proxy de confianza del despliegue. Si la procedencia no se puede verificar, rechazá el pedido. La RPC valida el formato y unifica IPv4 con su representación IPv6 mapeada.
- `private.submission_limits` guarda hasta cinco marcas por IP. Un `INSERT … ON CONFLICT DO UPDATE` serializa por IP y aplica una ventana móvil de una hora. La cuota y el recuerdo se confirman juntos. Una transacción revertida no consume cuota. Con aislamiento más estricto, un conflicto puede requerir reintentar la transacción completa. La tabla guarda una fila por IP que haya tenido éxito. La purga de filas con la ventana ya vencida queda para operación.
- `moderate_guest_memory` requiere una sesión `authenticated` cuyo `auth.uid()` corresponda a un admin activo. Admite `pending → approved/rejected` y `approved → withdrawn`. Las transiciones bloquean la fila hasta terminar, actualizan los campos de revisión y registran estado anterior, estado nuevo, admin y fecha en el historial privado. Al retirar se conserva la fecha de publicación. La RPC también comprueba que exista la foto antes de aprobar.
- Los clientes carecen de permisos directos de escritura sobre recuerdos. La vista pública proyecta campos de recuerdos aprobados. El esquema privado carece de acceso desde los roles de API. La migración revoca grants por objeto, incluidos los predeterminados de Supabase, y concede solo los permisos necesarios sin cambiar los defaults de todo el proyecto. [Permisos de la API de Supabase](https://supabase.com/docs/guides/api/securing-your-api).

## Storage y próxima integración

- `guest-memories-private` es privado, con límite de 5 MiB y JPEG, PNG o WebP. Las políticas restrictivas aíslan sus objetos y su configuración, incluso frente a otras políticas permisivas. Se conservan las ACL administradas de Storage y las políticas de los demás buckets.
- Los roles de cliente solo pueden descargar y firmar fotos de recuerdos aprobados. Un administrador activo puede además descargar o consultar información de una foto pendiente con su JWT, sin emitir una URL firmada para ella. El panel futuro puede mostrar la descarga autenticada como una URL de objeto local. La migración usa `storage.allow_any_operation(text[])` para distinguir estas operaciones. [Control de acceso](https://supabase.com/docs/guides/storage/security/access-control) · [Permisos de Storage](https://supabase.com/docs/guides/storage/security/permissions).
- Una vez confirmado el retiro, la vista y las políticas deniegan nuevas lecturas y firmas realizadas con roles de cliente. Una URL firmada ya emitida puede seguir funcionando según su vigencia y caché. La aplicación debe preferir descargas controladas o URLs de vigencia breve donde hagan falta. Si se requiere un corte anticipado, gestioná el objeto mediante la API de Storage y verificá la propagación de caché. Las copias descargadas quedan fuera del control del sitio. `service_role` elude RLS y se reserva al servidor. [Buckets privados](https://supabase.com/docs/guides/storage/buckets/fundamentals) · [Caché de Storage](https://supabase.com/docs/guides/storage/cdn/smart-cdn).

### Contrato para la Edge Function

1. Validá consentimiento, tamaño y contenido de la imagen. Aplicá un límite de solicitudes antes de subir para que los intentos fallidos no consuman ancho de banda sin control. La RPC cuenta únicamente envíos confirmados.
2. Generá en servidor una ruta única, por ejemplo `guests/<uuid-v4>.<extensión-validada>`. Subí primero al bucket con `upsert: false`. Luego invocá la RPC con esa misma ruta. La RPC comprueba el registro del objeto en ese bucket y la tabla impide asociar una ruta a dos recuerdos.
3. Ante un fallo confirmado tras una subida exitosa, borrá solo el objeto creado por ese intento, mediante la API de Storage. Si se perdió la respuesta de la RPC, consultá primero si la ruta quedó asociada a un recuerdo. Si el resultado sigue siendo incierto, dejá el objeto para conciliación. Un proceso de limpieza puede eliminar objetos antiguos sin referencia tras un período de gracia que cubra envíos en curso y reintentos. Conservá los objetos referenciados, incluidos los retirados, según la política de retención acordada.

Usá `.env.example` como plantilla. Mantené `SUPABASE_SERVICE_ROLE_KEY` solo en el servidor. La clave pública o anon puede usarse desde Angular cuando se integre la lectura.

## Pruebas locales

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File supabase/tests/run-tests.ps1
npm.cmd run build
```

| Validación del 2026-12-14 | Resultado |
|---|---|
| `test_guest_memories.sql` | 101/101. Permisos efectivos y predeterminados simulados, consentimiento, IP, objeto, cuota móvil, moderación, integridad e historial, y RLS de lectura, escritura y firma. |
| `test_guest_memories_concurrency.sql` | 7/7. Ocho sesiones reales con `dblink` para la misma IP. Siete esperaron el bloqueo y el resultado fue cinco persistidos y tres rechazos. |
| `npm.cmd run build` | Correcto, sin warnings. |
| `npm.cmd test -- --watch=false` | La suite Angular no llegó a ejecutarse. Sigue el error preexistente `TS2307` del import `./app` en `src/app/app.spec.ts`. |

El runner usa un contenedor desechable `public.ecr.aws/supabase/postgres:17.12.0.002`. PostgreSQL y los bloqueos son reales. `harness.sql` simula las tablas y el contexto de operación de Storage. Las pruebas SQL no ejercitan las rutas HTTP, los bytes del objeto, una firma real ni la CDN.

## Siguiente etapa en `mbarete-posada`

El usuario confirmó el control SQL manual del 2026-12-27 y que **Exposed schemas** guarda únicamente `public`. Se verificaron PostgreSQL 17.12, los permisos y funciones requeridos, RLS y la ausencia de objetos previos. [Resultados del control previo de despliegue](SUPABASE_DEPLOYMENT_PREFLIGHT.md#resultados-del-control-remoto).

1. Una vez autorizado el despliegue, aplicá `20261205000001_guest_memories_foundation.sql` una sola vez. Creá el primer usuario en Supabase Auth y registrá su UUID desde un entorno administrativo con `insert into public.admin_users (user_id) values ('<uuid-del-usuario>');`.
2. Probá con roles reales que las credenciales de cliente no pueden enviar ni subir archivos, que la vista solo entrega aprobados y que solo el admin activo puede moderar y descargar pendientes. Probá firmas individuales y por lotes, aprobación y retiro frente a la API real, y distinguí una firma nueva de una URL emitida antes del retiro. Registrá el resultado antes de conectar la Edge Function.
