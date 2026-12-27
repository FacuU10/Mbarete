# ROADMAP — Posada Mbareté

Plan de continuidad hasta producción, actualizado el 2026-12-27. El [estado actual](CURRENT_STATE.md) reúne avances, pruebas y bloqueos. Las [decisiones de diseño](DESIGN_DECISIONS.md) definen qué textos y tratamientos visuales ya están aprobados.

**Próximo paso.** El control remoto se completó y el usuario confirmó que **Exposed schemas** guarda únicamente `public` en `mbarete-posada`. El usuario autorizó el respaldo local. El despliegue tiene su propia autorización pendiente. La dirección aprobada establece primero Huéspedes 1.1 y luego el CMS con migraciones independientes. [Control previo y respaldo](SUPABASE_DEPLOYMENT_PREFLIGHT.md) · [Plan del CMS](CMS_PLAN.md).

## Plan hasta producción

Las etapas de integración dependen de las entregas indicadas en la tabla. Las revisiones del sitio público pueden avanzar en paralelo. Los estados usan la [leyenda del proyecto](../AGENTS.md#leyenda-de-estados).

| Etapa | Estado | Entrega y verificación de cierre |
|---|---|---|
| 1. Refinamiento de seguridad de Supabase 1.1 | 🟡 Implementado · 🔍 Verificado en PostgreSQL local con Storage simulado. | 108/108 pruebas pgTAP, incluida concurrencia real. Build sin warnings. [Resultado](CURRENT_STATE.md#refinamiento-de-supabase-11). |
| 2. Migración remota de huéspedes y administrador | ✅ Control remoto y Data API confirmados · ❓ Despliegue pendiente. | Aplicar Supabase 1.1 en `mbarete-posada` con autorización, configurar el primer admin y verificar roles, descargas y firma de URLs con la API real. |
| 3. Base del CMS y panel unificado | ⚪ Propuesto. | Cerrar el catálogo de campos y espacios, implementar tablas y buckets independientes, validar RLS e iniciar el área `/admin` con inicio, sesión y configuración. El diseño y las pruebas locales pueden avanzar en paralelo con la etapa 2. Resolver la [deuda TS2307](CURRENT_STATE.md#cms-y-deuda-técnica) antes de usar la suite Angular como control de regresión. |
| 4. Edge Function y carga real de recuerdos | ⚪ Propuesto. Formulario visual 🟡 implementado. | Conectar el formulario. Verificar el ingreso como pendiente, autorización, límites, formatos y limpieza ante fallos. Depende de la etapa 2 para probar en remoto. |
| 5. Álbum de huéspedes en el panel | ⚪ Propuesto. | Revisar fotos pendientes y permitir aprobar, rechazar y retirar con historial mediante la RPC 1.1. Depende de las etapas 2 y 3 para probar el flujo en remoto. |
| 6. Piloto de fotografías oficiales | ⚪ Propuesto. | Probar reemplazo en Nuestra esencia y edición de Galería oficial desde el celular. Verificar encuadre, optimización, vista previa, publicación, restauración y respaldo. Depende de la etapa 3. |
| 7. CMS editorial y comercial | ⚪ Propuesto. | Extender las fotos al resto de las secciones. Habilitar campos descriptivos, gastronomía, redes, WhatsApp y datos comerciales y de contacto. Verificar los diseños aprobados. Depende del piloto. |
| 8. Conexión del álbum público | ⚪ Propuesto. Álbum visual 🟡 implementado. | Mostrar solo recuerdos y fotos aprobados. Probar estado vacío y el flujo de envío, aprobación y retiro con las etapas 4 y 5. |
| 9. QR para compartir recuerdos | ⚪ Propuesto. | Definir destino y ubicación. Probar el escaneo en móvil hacia el formulario habilitado en una URL pública estable. Depende de la etapa 4. |
| 10. Revisión de secciones antiguas | ⚪ Propuesto. Secciones existentes 🟡 implementadas, con aprobaciones parciales registradas. | Revisar escritorio y móvil, enlaces y recursos. Comparar la integración con los diseños y textos aprobados. |
| 11. Contacto y consultas por WhatsApp | 🟡 Enlaces implementados. ❓ Número pendiente de confirmación. | Confirmar número y mensaje. Verificar que todos los puntos de contacto usen el valor publicado por el CMS una vez completada la etapa 7. |
| 12. Footer | 🟡 Implementado. ❓ Revisión pendiente. | Verificar marca, datos, enlaces y disposición en escritorio y móvil. Usar el contacto confirmado en la etapa 11. |
| 13. Sonidos ambientales y yaguareté | ⚪ Ajustes propuestos. ✅ Animación y sección de Vecinos aprobadas en el alcance registrado. | Definir controles de sonido, revisar el movimiento y el comportamiento móvil, mantener pausa y reducción de movimiento, y confirmar los derechos de publicación pendientes. |
| 14. SEO, accesibilidad, rendimiento y seguridad | ⚪ Propuesto. | Validar indexación, metadatos, teclado y foco, rendimiento de imágenes, permisos del CMS y regresión de Huéspedes 1.1. Probar el sitio con el CMS inaccesible. |
| 15. Publicación en producción | ❓ Pendiente de aprobación y de las validaciones previas. | Publicar en el destino acordado. Comprobar en la URL final navegación, contenido activo, publicación y recuperación desde el panel, WhatsApp, QR y flujo de huéspedes. Registrar fecha y resultados. |
