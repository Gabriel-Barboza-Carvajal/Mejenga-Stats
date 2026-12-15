# Mejenga Stats

Aplicación responsive en español para registrar mejengas informales y consultar estadísticas individuales. Supabase almacena los datos y gestiona cuentas. Cada cuenta crea un grupo administrable por sus colaboradores mediante credenciales compartidas. Los nombres de grupos, jugadores activos y estadísticas agregadas son públicos; las filas crudas de partidos siguen protegidas entre grupos.

## Funciones disponibles

- Dashboard con resumen, ranking, partidos recientes y gráficos.
- Gestión de jugadores: agregar, cambiar nombre, activar y desactivar; el historial se conserva.
- Registro y edición de mejengas: fecha, meta de 5, 10 o 3 goles, o cualquier meta personalizada positiva (5 por defecto), asignación a equipos y goles individuales.
- Validación de equipos, duplicados, goles y resultado ganador.
- Historial con filtros por fecha y jugador, paginación, edición y eliminación confirmada.
- Estadísticas por jugador y período, con clasificación y perfil individual.
- Directorio público por grupo, con indicadores generales, gráficos de goles, efectividad y promedio individual.

## Requisitos y ejecución local

Requisitos: Node.js 20.19+ o 22.12+ y npm.

```bash
npm install
npm run dev
```

Abre la URL que Vite muestra en la terminal (normalmente `http://localhost:5173`). La aplicación necesita la URL y clave pública de Supabase en `.env.local` para iniciar. Si la conexión falla, muestra un aviso en lugar de guardar datos localmente.

Para comprobar la compilación de producción: `npm run build`. Para revisar el artefacto local: `npm run preview`.

## Conectar Supabase

La aplicación requiere las variables de entorno y usa Supabase Auth para gestionar cuentas y los datos privados de cada grupo.

1. En Supabase copia el **Project URL** y la clave pública **publishable** desde el diálogo **Connect** o **Project Settings → API Keys**. La clave `anon` anterior también funciona. Nunca uses `service_role` ni `secret` en el frontend.
2. Abre `.env.local` en la carpeta del proyecto y completa:

   ```env
   VITE_SUPABASE_URL=https://TU_PROYECTO.supabase.co
   VITE_SUPABASE_PUBLISHABLE_KEY=TU_CLAVE_PUBLICA
   ```

   También puedes usar `VITE_SUPABASE_ANON_KEY` con la clave `anon` anterior.
3. En un proyecto existente, si aún no aplicaste `005_accounts_and_groups.sql`, ejecútala una sola vez y luego aplica `006_public_group_directory.sql` y `007_group_summary_metrics.sql`. Si `005` y `006` ya se ejecutaron, aplica solo `007`; no repitas `005` porque borra los partidos y jugadores existentes. En un proyecto nuevo, aplica `001` a `007` en orden. No ejecutes `004` después de `005`.
4. En Authentication → Settings configura la URL del sitio y los redirect URLs para desarrollo y producción. Si está activa la confirmación por correo, cada usuario debe confirmarlo antes de iniciar sesión.
5. Detén y reinicia Vite después de editar `.env.local`:

   ```bash
   npm run dev
   ```

6. Abre la app y selecciona **Crear cuenta**. La cuenta crea un grupo privado y es su administradora; puede compartir sus credenciales con sus colaboradores.

La función `save_match` valida y guarda partido y participantes en una única transacción. Las estadísticas se calculan desde los registros y no se mantienen contadores acumulados. Cada sesión solo puede editar los datos de su grupo. El directorio público consulta vistas agregadas y no tiene permisos para leer las tablas originales de partidos.

## GitHub y Vercel

1. Inicializa Git en esta carpeta, crea un repositorio GitHub y sube el código.
2. En Vercel importa ese repositorio. El preset Vite se detecta automáticamente.
3. Configura `VITE_SUPABASE_URL` y `VITE_SUPABASE_PUBLISHABLE_KEY` en Settings → Environment Variables.
4. Despliega. `vercel.json` redirige rutas de React Router a la SPA.

## Stack y organización

React, TypeScript estricto, Vite, Bootstrap 5, Bootstrap Icons, React Router, TanStack Query, Chart.js/react-chartjs-2, React Hook Form y Supabase JS. Los cálculos y persistencia local están separados en `src/data.ts`; tipos en `src/types.ts`; vistas en `src/App.tsx` y estilos en `src/style.css`.
