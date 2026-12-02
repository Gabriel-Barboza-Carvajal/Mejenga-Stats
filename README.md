# Mejenga Stats

Aplicación responsive en español para registrar mejengas informales y consultar estadísticas individuales. Esta entrega permite probar todo el flujo en modo local: guarda jugadores y partidos en `localStorage` del navegador. En un navegador nuevo inicia con pelon, daniel, pablo, aldo, ian, janro, gabriel y jeff, sin partidos de demostración. No requiere cuenta ni credenciales para la prueba local.

## Funciones disponibles

- Dashboard con resumen, ranking, partidos recientes y gráficos.
- Gestión de jugadores: agregar, cambiar nombre, activar y desactivar; el historial se conserva.
- Registro y edición de mejengas: fecha, meta de 5, 10 o 3 goles, o cualquier meta personalizada positiva (5 por defecto), asignación a equipos y goles individuales.
- Validación de equipos, duplicados, goles y resultado ganador.
- Historial con filtros por fecha y jugador, paginación, edición y eliminación confirmada.
- Estadísticas por jugador y período, con clasificación y perfil individual.

## Requisitos y ejecución local

Requisitos: Node.js 20.19+ o 22.12+ y npm.

```bash
npm install
npm run dev
```

Abre la URL que Vite muestra en la terminal (normalmente `http://localhost:5173`). Los cambios quedan en el mismo navegador. Para volver a cargar la lista inicial, abre las herramientas de desarrollo del navegador y ejecuta `localStorage.removeItem('mejenga-stats-v3')`, luego recarga.

Para comprobar la compilación de producción: `npm run build`. Para revisar el artefacto local: `npm run preview`.

## Conectar Supabase

La aplicación detecta las variables de entorno y, si están configuradas, usa Supabase para guardar jugadores y mejengas sin pedir inicio de sesión. Sin ellas mantiene el modo local.

1. En Supabase copia el **Project URL** y la clave pública **publishable** desde el diálogo **Connect** o **Project Settings → API Keys**. La clave `anon` anterior también funciona. Nunca uses `service_role` ni `secret` en el frontend.
2. Abre `.env.local` en la carpeta del proyecto y completa:

   ```env
   VITE_SUPABASE_URL=https://TU_PROYECTO.supabase.co
   VITE_SUPABASE_ANON_KEY=TU_CLAVE_PUBLICA
   ```

   También puedes usar `VITE_SUPABASE_PUBLISHABLE_KEY` en lugar de `VITE_SUPABASE_ANON_KEY`.
3. Como ya ejecutaste las primeras dos migraciones, vuelve a ejecutar la versión actualizada de `supabase/migrations/002_goal_targets.sql` para aceptar cualquier meta positiva. Después ejecuta `supabase/migrations/004_allow_anonymous_access.sql` para habilitar el acceso sin login bajo RLS.
4. Ejecuta `supabase/seed.sql` en SQL Editor para cargar los ocho jugadores iniciales. El script evita duplicarlos si lo ejecutas más de una vez.
5. Detén y reinicia Vite después de editar `.env.local`:

   ```bash
   npm run dev
   ```

6. La app cargará datos directamente desde Supabase; la etiqueta lateral debe mostrar **Supabase conectado**.

La función `save_match` valida y guarda partido y participantes en una única transacción. Las estadísticas se calculan desde los registros y no se mantienen contadores acumulados. Sin login, las políticas anónimas permiten a cualquiera con acceso a la app y su clave pública ver o modificar todos los registros; para datos privados, reactiva autenticación y usa políticas restringidas.

## GitHub y Vercel

1. Inicializa Git en esta carpeta, crea un repositorio GitHub y sube el código.
2. En Vercel importa ese repositorio. El preset Vite se detecta automáticamente.
3. Configura `VITE_SUPABASE_URL` y `VITE_SUPABASE_ANON_KEY` en Settings → Environment Variables solo al conectar la versión Supabase.
4. Despliega. `vercel.json` redirige rutas de React Router a la SPA.

## Stack y organización

React, TypeScript estricto, Vite, Bootstrap 5, Bootstrap Icons, React Router, TanStack Query, Chart.js/react-chartjs-2, React Hook Form y Supabase JS. Los cálculos y persistencia local están separados en `src/data.ts`; tipos en `src/types.ts`; vistas en `src/App.tsx` y estilos en `src/style.css`.
