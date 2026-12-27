# AGENTS.md — Posada Mbareté

Sitio de una sola página (Angular standalone) para Posada Mbareté, Paraje Capilla, San Miguel, Corrientes. Este archivo es la guía operativa para agentes; el detalle vive en `docs/`.

## Comandos

| Acción | Comando |
|--------|---------|
| Desarrollo | `npm run start` |
| Build (obligatorio al final de cada etapa) | `npm run build` |
| Tamaño CSS de un componente (métrica del budget) | `npx esbuild <css> --loader:.css=css --minify --outfile=$env:TEMP\opencode\x.min.css` |

## Reglas duras

- **Presupuestos CSS**: 4 kB warn / 8 kB error por componente. No subirlos. Único warning permitido en build: `src/app/app.css exceeded maximum budget` (5.30 kB, preexistente).
- **Sin commits, sin push, sin cambio de rama** salvo pedido explícito. Rama actual: `prueba_jere`.
- **Sin dependencias nuevas, sin Playwright** salvo pedido explícito.
- **No tocar** `.atl/`, `.playwright-mcp/` ni los originales de `D:\Trabajos\MBARETE\` (solo lectura).
- **Fotos con marca de agua de IA** (chispa Gemini): nunca usar — `desayuno.jpg`, `mbarete.jpg`, `pileta-atardecer-1.jpg`, `pileta-atardecer-2.jpg`, `atardecer mbarete.jpg`, `Piscina mbarete.jpg`, `ciervo.jpg`, `yaguareté.jpg`, `yetapá.jpg` (originales) y `src/assets/wildlife/ciervo-photo.jpg` (en producción). Verificar visualmente todo uso de imagen.
- **Verificación visual obligatoria** antes de usar una foto: los inventarios por nombre mintieron (p. ej. `2.jpg` es galería rosada, `26.jpg` es monte). Abrir y mirar el archivo.

## Convenciones

- Componentes standalone con `@if`/`@for`; signals para estado; CSS por componente con tokens de la paleta (`docs/DESIGN_DECISIONS.md`).
- Breakpoints: 1024 (fuentes del hero), 1023 (layout mobile del hero), 900 (grid → 1 columna), 700 (hero mobile compacto).
- Animaciones de entrada: sistema `initReveal` (`src/app/shared/reveal.ts`, IntersectionObserver) + `prefers-reduced-motion`.
- Imágenes: WebP responsive (`srcset` + `sizes`), `loading="lazy"` salvo el hero (`fetchpriority="high"`), `width/height` para evitar CLS. Derivados con PIL/LANCZOS, calidad 54–82 según peso.
- Textos: **en español rioplatense** (voseo). Los textos aprobados no se reescriben sin confirmación.

## Protocolo de documentación (obligatorio)

Al finalizar **cada etapa**, actualizá `docs/CURRENT_STATE.md` **y** la documentación específica correspondiente. Usá `docs/ROADMAP.md` para el plan, el avance y las dependencias, `docs/DESIGN_DECISIONS.md` para las decisiones visuales, `docs/PROJECT_CONTEXT.md` para cambios de arquitectura y `docs/SUPABASE_STAGE_1.md` para el SQL y las pruebas de la etapa 1.1.

1. Registrá el alcance, el estado real, las pruebas o revisiones realizadas, su entorno y resultado, los bloqueos y el próximo paso concreto. Indicá qué validaciones quedaron pendientes y fechá los resultados históricos que cites.
2. Marcá **Aprobado** solo con confirmación explícita del usuario y precisá qué se aprobó. Registrá la verificación técnica por separado.
3. Registrá derivados generados, breakpoints nuevos y warnings de build cuando correspondan. Enlazá el detalle desde `CURRENT_STATE.md` para evitar duplicarlo.

## Leyenda de estados

| Estado | Significado |
|--------|-------------|
| ⚪ Propuesto | Definido para una etapa futura, sin implementación |
| 🟡 Implementado | Presente en código, con el alcance indicado |
| 🔍 Verificado | Comprobado con evidencia registrada, indicando método, alcance y resultado |
| ✅ Aprobado | Confirmado explícitamente por el usuario, dentro del alcance aprobado |
| ❓ Pendiente | Falta una acción, validación, decisión o dato |

Una funcionalidad puede estar implementada y verificada mientras espera confirmación del usuario.
