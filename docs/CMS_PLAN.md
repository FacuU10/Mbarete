# CMS_PLAN — Gestión del sitio de Posada Mbareté

**✅ Dirección técnica aprobada el 2026-12-14.** Primero se desplegará Huéspedes 1.1. El CMS y el panel integral siguen propuestos y se desarrollarán con migraciones posteriores independientes. El alcance incluye contenido oficial autoadministrable y un panel que reúne el CMS y la moderación. [Estado actual](CURRENT_STATE.md) · [Decisiones aprobadas](DESIGN_DECISIONS.md).

## Alcance funcional

| Módulo del panel | Operaciones |
|---|---|
| Inicio | Resumen de borrador, última publicación, imágenes en proceso y recuerdos pendientes. Accesos a las acciones frecuentes. |
| Fotografías oficiales | Reemplazar fotos individuales, agregar, quitar y reordenar en galerías, ajustar el encuadre dentro de las proporciones definidas, editar texto alternativo, previsualizar y recuperar imágenes desde el historial. |
| Contenido del sitio | Editar textos descriptivos y datos gastronómicos o comerciales con campos por sección, límites y validación. Los textos aprobados se cargan como punto de partida. |
| Álbum de huéspedes | Revisar envíos y fotos pendientes, aprobar, rechazar o retirar mediante la API de moderación 1.1. Mostrar el estado de cada recuerdo y las acciones permitidas. |
| Información de contacto | Editar WhatsApp, redes sociales y datos comerciales y de contacto. Generar el enlace de WhatsApp desde el número validado y mostrar una prueba de apertura. |
| Configuración | Gestionar la sesión y consultar el estado de publicación y del respaldo. El alta de administradores sigue el procedimiento de Supabase Auth existente. |

**Fotografías incluidas.** Portada, Nuestra esencia, Alojamiento y descanso, Nuestros espacios, Experiencias, Nuestra cocina, El Iberá, Nuestros vecinos y Galería oficial. Cada espacio tiene una clave, proporción y función fijas. Por ejemplo, los encuadres de Portada pueden ajustarse por variante y las fotos de Vecinos quedan vinculadas a su especie. Las colecciones admiten altas, bajas y reordenamiento dentro de los límites que defina su componente. La animación del yaguareté y las transiciones de Experiencias siguen en el código.

**Uso desde el celular.** Una pantalla por tarea, previsualización con los componentes del sitio, botones para subir o bajar una imagen, indicadores de carga y validación junto al campo. Guardar borrador y publicar son acciones distintas. Antes de publicar, el panel muestra qué se modificó. Desde el historial se puede reutilizar una foto individual en el borrador o recuperar una versión completa para volver a publicarla.

## Arquitectura y permisos

- **Misma aplicación Angular.** Mantener la página pública en `/` y añadir un área `/admin` con carga diferida. Los componentes públicos consumen un contrato tipado de contenido. El esquema acepta campos y espacios definidos en código, como texto plano, enlaces validados, fotos y encuadres. La estructura HTML, tipografías, colores y animaciones quedan en los componentes.
- **Mismo proyecto Supabase, datos separados.** Reutilizar Auth y `admin_users` para comprobar administrador activo. El CMS usa sus propias tablas y buckets. El módulo de huéspedes invoca la RPC existente con el JWT del administrador. No comparte tablas de contenido, buckets ni claves de objetos con el CMS.
- **Lectura pública y edición.** Exponer una proyección de la versión activa que incluya campos públicos, orden y referencias a derivados válidos. Proteger borradores, originales e historial con ACL explícitas y RLS. Las operaciones de guardar, publicar y restaurar pasan por funciones que validan `auth.uid()`, admin activo y esquema de datos. La entrega pública usa privilegios de visitante. Las credenciales privilegiadas de procesamiento quedan en servidor. La protección del panel en Angular se complementa con controles en la API y Storage. [Permisos de la Data API](https://supabase.com/docs/guides/api/securing-your-api) · [Control de acceso de Storage](https://supabase.com/docs/guides/storage/security/access-control).
- **Publicación y restauración.** Un solo borrador operativo y una versión activa para el sitio. Guardar con un número de revisión evita pisar cambios de otra sesión. Validar campos, límites, orden y derivados antes de publicar. En una transacción, bloquear el borrador, confirmar la revisión, guardar una versión inmutable con autor y fecha y actualizar el puntero activo. La restauración copia una versión histórica al borrador para volver a publicarla. Si una validación o procesamiento falla, el visitante sigue recibiendo la versión activa.

## Modelo de datos preliminar

Los nombres son orientativos. El contrato y las restricciones exactas se cierran con el piloto.

| Entidad | Datos principales |
|---|---|
| `cms_site` | Registro único con referencias al borrador y a la versión publicada activa. |
| `cms_versions` | Revisión, estado de borrador o versión publicada inmutable, versión de esquema, contenido estructurado por sección, gastronomía y contacto, editor y fechas. |
| `cms_version_media` | Versión de contenido, espacio fijo, orden, versión de foto, texto alternativo y encuadre. Relación verificable para decidir qué derivados son públicos y qué fotos siguen referenciadas. |
| `cms_media` y `cms_media_variants` | Registro inmutable por carga o edición de imagen, metadatos del original, estado de procesamiento y derivados por proporción/ancho con ruta, dimensiones y peso. |

## Almacenamiento, rendimiento y respaldo

1. Usar dos buckets privados del CMS, uno para originales y otro para derivados. Asignar rutas únicas por versión, validar formato real, límites de peso y dimensiones, corregir orientación y eliminar metadatos sensibles de los archivos publicados. Generar WebP en servidor al guardar el encuadre y marcar el recurso como listo cuando estén todas sus variantes. Validar el entorno de procesamiento antes de elegir una herramienta o dependencia.
2. Servir solo los derivados referenciados por la versión activa, mediante una URL de imagen utilizable en `srcset`. La entrega debe resolver únicamente variantes autorizadas de la versión activa con permisos de visitante, sin convertir el bucket en público ni distribuir firmas persistentes. Confirmar el soporte del hosting para esta entrega o un proxy del mismo origen. La caché debe tener revalidación acotada y considerar la retirada de una foto. Los cambios dejan de autorizar nuevas lecturas en origen. Los archivos ya descargados quedan fuera del control del sitio. [Buckets privados y acceso](https://supabase.com/docs/guides/storage/buckets/fundamentals).
3. Obtener el contenido activo en una sola consulta. Mantener tamaños reservados, `srcset`, `sizes`, carga diferida y prioridad del hero. Confirmar que los textos, metadatos y enlaces de imágenes sean rastreables en el hosting elegido. Si el render actual no alcanza, evaluar prerender o regeneración del HTML ligada a la publicación. Las pantallas administrativas quedan fuera del sitemap y llevan `noindex`, además del control de acceso.
4. Conservar las fotografías actuales y el contenido aprobado como respaldo local. El despliegue de producción incluye únicamente recursos habilitados para publicar. Ante error de red o falta de una versión activa, usar el respaldo desplegado. Una galería vacía publicada se respeta como tal. Un fallo de carga de una imagen no habilita un borrador ni una versión anterior del CMS. Si un recurso del respaldo debe retirarse, se actualiza el respaldo desplegado y se invalida su caché.
5. Conservar originales y derivados referenciados por el historial recuperable. La eliminación del panel quita la referencia del borrador. La limpieza de archivos huérfanos se hace después de un período de gracia, mediante Storage API y tras comprobar referencias activas, borradores y versiones históricas. Definir retención y presupuesto al dimensionar el piloto.

## Etapas y dependencias

1. **Huéspedes 1.1 primero.** Completar las comprobaciones del destino, aplicar la migración existente y probar Auth, primer administrador y Storage real. La moderación tiene su propio modelo y el CMS solo necesita que exista `admin_users` o el contrato equivalente de administrador activo. No hay dependencia técnica que obligue a migrar juntos. Cada incremento de CMS tendrá una migración posterior independiente y deberá pasar la regresión 1.1. Se puede diseñar y probar el CMS localmente antes del despliegue remoto.
2. **Fundación local y panel.** Definir catálogo de espacios y campos, semilla inicial, modelo y permisos. Reparar en una tarea de código el `TS2307` de la suite Angular antes de usarla como control de regresión. Implementar acceso e inicio del panel y luego conectar el módulo de huéspedes con la RPC existente.
3. **Piloto de fotografías.** Usar Nuestra esencia para reemplazo individual y Galería oficial para altas, bajas y orden. Validar carga desde celular, encuadre, derivados, borrador, publicación, restauración y respaldo durante una caída.
4. **Extensión de contenido.** Incorporar las secciones restantes y los campos de gastronomía, contacto y comercial. Unificar los puntos de contacto alrededor del valor publicado de WhatsApp y validar qué cambios de textos requieren confirmación previa.
5. **Salida.** Completar la integración del álbum de huéspedes, revisar accesibilidad, indexación, rendimiento y seguridad, y probar el panel y el sitio en el entorno de publicación. [Roadmap general](ROADMAP.md).

## Riesgos y criterios de aceptación

| Riesgo | Criterio de aceptación |
|---|---|
| Fuga de borradores u originales | Probar API y URL de descarga con visitante, huésped, admin inactivo y activo. El visitante solo obtiene datos y derivados de la versión activa, aun conociendo las rutas. Repetir la suite 1.1 y las pruebas reales de moderación. |
| Interrupción o ediciones simultáneas | Una carga incompleta, una publicación inválida o una revisión desactualizada no cambian la versión visible. Restaurar una versión recupera texto, orden y fotos sin pisar el historial. |
| Controles complejos en móvil | Una persona sin conocimientos técnicos puede reemplazar una imagen, reordenar una galería, verificar el encuadre, publicar y recuperar una foto anterior desde el celular. |
| Regresión visual, de rendimiento o SEO | Comparar con el sitio actual en móvil y escritorio. Validar texto e imágenes rastreables, recortes, peso, estabilidad visual y prioridad del hero. Verificar el respaldo con el CMS inaccesible y probar que una colección vacía publicada no se rellena sola. |
| Costos, caché y archivos sin referencia | Medir tiempos y almacenamiento del piloto. Probar retirada y revalidación de caché, además de la limpieza de un archivo huérfano sin borrar versiones recuperables. |
| Datos editoriales incorrectos | Confirmar WhatsApp, redes y datos comerciales antes de publicar. Probar que su edición solo afecta componentes habilitados y que los diseños aprobados se conservan. |
