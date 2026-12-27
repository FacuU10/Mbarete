# PROJECT_CONTEXT — Posada Mbareté

Sitio de Posada Mbareté en Paraje Capilla, San Miguel, Corrientes (Esteros del Iberá). La página pública de una sola página muestra la experiencia de estadía y dirige las consultas a WhatsApp. El alcance comercial incluye un sitio autoadministrable con gestión de contenido oficial y moderación de recuerdos desde un panel unificado. [Plan del CMS](CMS_PLAN.md).

## Quick path

1. `npm run start` → dev server.
2. `npm run build` → build de producción (debe pasar sin errores de budget).
3. Estado y textos vigentes → `docs/CURRENT_STATE.md`. Identidad → `docs/DESIGN_DECISIONS.md`.

## Stack

| Tema | Decisión |
|------|----------|
| Framework | Angular 21.2, componentes standalone, signals, control flow `@if`/`@for` |
| Routing | Hoy la página pública se compone en `app.component.html`. Se propone añadir `/admin` con carga diferida y conservar la página pública en `/`. |
| CSS | Tailwind 3.4 presente en `styles.css` pero el estilo real es CSS por componente + tokens; `src/styles.css` tiene lo global (fuentes, tokens, `.btn`) y `src/app/app.css` los estilos del shell root (shell, skip-link, footer, servicios) |
| Build | `@angular/build` (esbuild). Métrica de budget CSS = minificado esbuild |
| Tests | Vitest + jsdom. La suite Angular está bloqueada por `TS2307`. [Deuda técnica](CURRENT_STATE.md#cms-y-deuda-técnica). |
| Fuentes | Piazzolla auto-hospedada (woff2 variable, latin + latin-ext + italic) en `src/assets/fonts/`; texto secundario: `'Segoe UI', Tahoma, sans-serif` |
| Idioma | Español rioplatense (voseo) en toda la copy |
| Supabase | Proyecto remoto `mbarete-posada` (Data API habilitada, permisos automáticos de API deshabilitados, RLS automático según el registro del proyecto). Etapa 1.1 refinada y verificada en local. [Guía de seguridad y pruebas](SUPABASE_STAGE_1.md). |

## Arquitectura propuesta del CMS

Angular mantiene la estructura y las proporciones de las secciones. El panel editará campos controlados y fotos, con borrador, publicación e historial. Supabase Auth y `admin_users` se compartirán con Huéspedes. El CMS tendrá tablas, funciones y buckets propios en migraciones posteriores, con una proyección pública de la versión activa y recursos locales de respaldo. [Modelo y criterios de aceptación](CMS_PLAN.md).

## Arquitectura de componentes

| Componente | Sección / rol |
|------------|---------------|
| `site-header` | Header fijo (`position:fixed`, z-100) con nav por anclas y menú móvil |
| `hero` | Portada `#top`: foto + scrim + título + CTA WhatsApp |
| `nuestra-esencia` | `#esencia`: copy editorial + foto aérea + tarjeta "¿Cómo llegar?" con mapa |
| `alojamiento-descanso` | `#alojamiento`: foto vertical + copy + banda panorámica del muelle con caption |
| `espacios-editorial` | `#espacios`: galería editorial de habitaciones + sonido de amanecer + CTA |
| `experiencias-editorial` | `#experiencias`: selector de 4 momentos del día con foto, copy y transiciones de color |
| `vecinos` | `#vecinos`: stage full-bleed con walk del yaguareté + grid de6 especies |
| `galeria` | `#galeria`: "Álbum de recuerdos" — ≥768:5 fotos impresas + `<dialog>` con las9 (flechas/teclado/swipe); <768: álbum físico refinado (tapa arena "Nuestra posada" sin botón + apertura3D +1 página por foto, swipe/flechas, ampliar reutiliza el `<dialog>`, píldora "Cerrar álbum"; refinamiento 2026-12-04: textura suave, halo del logo, curvatura/lomo/hojas, tapa detrás, folio); CSS en3 archivos (`galeria.component.css` + `galeria-album.css` + `galeria-book.css`) |
| `huespedes` | `#huespedes`: "Cada visita, una historia." — libro de recuerdos (tapa oliva "Recuerdos": ≥901 doble página enfrentada con gutter central + folios, <9011 página a la vez con `1 / 2`) + estado vacío con marco `.hb-ask` (abre el formulario) + CTA "Compartí tu recuerdo" **oliva** → `<dialog>` con formulario (foto/nombre/dedicación/autorización, submit deshabilitado — UI sola, sin Supabase); refinamiento 2026-12-04: textura suave, curvatura, tapa oliva detrás, marco editorial; CSS en4 archivos (`huespedes.component.css` + `huespedes-book.css` + `huespedes-spread.css` + `huespedes-form.css`) |
| Secciones inline en `app.component` | `#noche`, `#servicios` (cards), `#contacto` (CTA WhatsApp), footer |
| `shared/reveal.ts` | Animación de entrada por IntersectionObserver (`reveal` / `reveal-ready` / `is-visible`) |

## Enlaces y funcionalidades

- **WhatsApp**: `enviarWhatsApp()` → `https://wa.me/5493764123456?text=…` (header, hero, CTA contacto, footer). ⚠ Número sin verificar (❓).
- **Anclas**: `#top`, `#esencia`, `#alojamiento`, `#espacios`, `#experiencias`, `#noche`, `#galeria`, `#huespedes`, `#servicios`, `#contacto` (skip-link → `#contenido`).
- **Google Maps**: `https://maps.app.goo.gl/zVXtMeMvkCB6dzhc6` — mapa, botón y link de la sección esencia (nueva pestaña).
- **Visor de galería** (`app-galeria`): `<dialog>` con las9 fotos — flechas, contador, ←/→, swipe, Escape, backdrop; foco y scroll devueltos al cerrar.
- **Álbum de huéspedes** (`app-huespedes`): tapa clicable →2 páginas (desktop) /1 (móvil), Escape y swipe, contador `aria-live`; estado vacío con marco `.hb-ask` (botón con label-in-name) que abre el `<dialog>` y devuelve foco; CTA "Compartí tu recuerdo" **oliva** abre un `<dialog>` con formulario **sin backend** (submit deshabilitado con nota; preview de foto con blob URL revocada al cambiar/cerrar).
- **Backend de recuerdos (etapa 1.1, sin conexión).** RPC de envío para `service_role`, moderación para administradores activos con historial privado, vista de aprobados y bucket privado. [Guía de seguridad y pasos remotos](SUPABASE_STAGE_1.md).
- **Tabs de experiencias**: navegación por teclado (flechas/Home/End), `aria-pressed`, `aria-live` en el copy.
- **Preloads** en `index.html`: fuente Piazzolla + hero mobile (`hero-828/1280`) y desktop (`hero-1280/1920/2560`).

## Restricciones del entorno

- Origen de fotos: `D:\Trabajos\MBARETE\` (solo lectura). Hojas de contacto generadas en `D:\Trabajos\MBARETE\Revision_Fotografica\` (4 por fila, con resolución y origen).
- Pendientes técnicos históricos del sitio: `appConfig` en `main.ts`, aviso NG0913 del logo del footer y SEO (robots, sitemap y JSON-LD). El último build terminó sin warnings. [Estado actual y deuda de pruebas](CURRENT_STATE.md).
