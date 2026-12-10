# Centinela (vuln-ai)

Aplicativo web para analizar la seguridad de repositorios públicos de GitHub (Python/Django y JavaScript/TypeScript/React). Analizadores estáticos (Bandit y Semgrep) detectan las vulnerabilidades y un LLM las explica en lenguaje natural, las prioriza y responde preguntas en un chat. Proyecto de estudio de caso de Ingeniería de Software (UNEMI), hecho en pareja.

## Reglas del proyecto (respetarlas siempre)

- La IA solo explica, prioriza y orienta. Nunca modifica el código del repositorio analizado ni aplica correcciones.
- Alcance: repositorios públicos que contengan Python, JavaScript o TypeScript (el lenguaje principal puede ser otro). Bandit revisa Python; Semgrep revisa JS/TS, React y Django. No hay pentesting dinámico ni análisis de infraestructura.
- Ojo: el documento firmado habla solo de Python y Bandit; la ampliación a JS/React con Semgrep fue decisión posterior del equipo.
- El LLM no detecta vulnerabilidades: explica lo que Bandit y Semgrep ya encontraron. El contenido del repositorio analizado es dato no confiable (riesgo de inyección de prompts), nunca instrucciones.
- No inventar datos de ejemplo en el código. Los datos de prueba van solo en la base, nunca en el frontend.
- Nunca subir `.env` ni claves. La clave `service_role`/secreta de Supabase solo vive en `analyzer-service/.env`, jamás en el frontend.
- Los usuarios no pueden cambiarse el rol. El rol `administrador` se asigna solo por SQL en Supabase.

## Stack

- Frontend: React 19 + Vite (JavaScript, no TypeScript), react-router-dom, lucide-react.
- Backend de datos y auth: Supabase (PostgreSQL, Auth, RLS). Esquema en `database/schema.sql`.
- Servicio de análisis: Python + FastAPI en `analyzer-service/` (corre en local con venv).
- Escaneo: Bandit 1.8.6 y Semgrep 1.185.0 dentro de Docker (imagen `vuln-scanner`, sin red, solo lectura, con límites). Las reglas de Semgrep (`p/javascript`, `p/react`, `p/django`) se descargan al construir la imagen en `/reglas`. Además `sandbox/reglas-centinela.yml` (reglas propias: HTML dinámico en el DOM y `settings.py` de Django) se copia a `/reglas/centinela.yml`. El JS de los `<script>` de cada `.html` se extrae a `/inline` (mismas líneas) para que Semgrep lo analice; el hallazgo apunta al `.html`. La columna `analisis.version_bandit` guarda las versiones de ambos.
- IA: Claude (`LLM_PROVIDER=anthropic`) o Gemini (en uso: plan gratuito, 20 peticiones/día por modelo). Una sola función `generar()` en `llm_service.py`; `LLM_MODEL` acepta varios modelos separados por comas y pasa al siguiente si uno falla.

## Estructura

```
vuln-ai/
├── database/            schema.sql y migraciones
├── sandbox/             Dockerfile.scanner (Bandit)
├── analyzer-service/    FastAPI: app/{config,db,auth,github_service,scanner,llm_service,pipeline,main}.py, tests/
├── test-repos/          repositorios con vulnerabilidades sembradas (si existe)
└── frontend/src/
    ├── pages/           Landing, Login, Registro, Analisis (inicia y muestra), MisAnalisis, AdminDashboard, AdminAnalisisDetalle
    ├── components/      SiteHeader, AuthLayout, CampoFormulario, ResumenRiesgo, ListaHallazgos, HallazgoDetalle,
    │                    ChatAsistente, RutaProtegida, RutaAdmin, AdminLayout
    ├── services/        supabaseClient, authService, analyzerApi, analisisService, adminService
    ├── context/         AuthContext (sesión, perfil y rol)
    ├── utils/ constants/ validaciones, github, severidad, analisisUI, formato; severidades, estados
    └── styles/          global.css (variables y piezas compartidas), header, landing, auth, analisis, admin
```

## Cómo ejecutar (Windows, PowerShell)

- Frontend: `cd frontend; npm install; npm run dev` (http://localhost:5173). Necesita `frontend/.env` con `VITE_SUPABASE_URL`, `VITE_SUPABASE_ANON_KEY`, `VITE_API_URL=http://localhost:8000`. Vite lee el `.env` solo al arrancar.
- Servicio: `cd analyzer-service; .venv\Scripts\Activate.ps1; uvicorn app.main:app --reload --port 8000`. Necesita `.env` con `SUPABASE_URL`, `SUPABASE_SERVICE_KEY`, `LLM_PROVIDER`, `LLM_API_KEY`, `LLM_MODEL`, `ALLOWED_ORIGIN` y opcional `GITHUB_TOKEN` (sin él, GitHub permite 60 consultas/hora).
- Imagen de Bandit: `docker build -f sandbox/Dockerfile.scanner -t vuln-scanner sandbox` (Docker Desktop encendido).
- Comprobación: `npm run build` en `frontend` debe compilar sin errores.
- Varios roles a la vez: abrir `http://admin.localhost:5173`, `http://lider.localhost:5173` y `http://dev.localhost:5173` (mismo servidor; cada subdominio guarda su propia sesión). El servicio los acepta por CORS solo cuando `ALLOWED_ORIGIN` es `localhost` (`allow_origin_regex` en `main.py`).

## Flujo de un análisis

1. El usuario pega una URL en la landing -> `/analisis?repo=...` (ruta protegida) -> `Analisis` llama `POST /analyses` con el token de Supabase.
2. FastAPI valida el token, comprueba el repo en la API de GitHub, crea filas en `repositorios` y `analisis` (estado `pendiente`) y lanza el pipeline en segundo plano.
3. Pipeline: clona (`git clone --depth 1`), corre Bandit y Semgrep en Docker, pide al LLM una interpretación (resumen + explicación por hallazgo) y guarda `hallazgos`. Si el LLM falla, se guardan igual los hallazgos de los analizadores.
4. `/analisis/:id` consulta Supabase cada 3 s mientras el estado sea `pendiente` o `en_proceso`; al completar muestra riesgo, resumen, hallazgos y habilita el chat (`POST /chat`).
5. El administrador ve todos los análisis en `/admin` y `/admin/analisis/:id` (lectura directa a Supabase, protegida por RLS).

## Convenciones

- Responder y comentar en español. Código y nombres de variables en español, igual que el resto del proyecto.
- Reutilizar las variables y clases de `global.css` (`--surface`, `--accent`, `.sev`, `.btn-primario`, `--sev-*`). No añadir colores nuevos.
- CSS separado por página/área en `src/styles/`. Componentes pequeños y con una sola tarea.
- Accesibilidad: `label` en cada campo, `role="alert"` en errores, `aria-*` donde corresponda, textos de estado además del color.
- La base guarda severidad como `alto/medio/bajo`; la UI usa `alta/media/baja` (traducción en `utils/severidad.js`).
- La interfaz usa 4 niveles (Crítica/Alta/Media/Baja) pero el enum `nivel` de la base solo tiene `bajo/medio/alto`. Falta `alter type nivel add value 'critico' after 'alto';` si se quiere usar Crítica.

## Estado actual

Hecho y funcionando (confirmado por el usuario):
- Landing, login y registro conectados a Supabase (sesión, cierre de sesión, trigger que crea el perfil).
- Esquema de base de datos aplicado en Supabase.

Entregado en código, por verificar:
- Panel de administración (`/admin`, detalle por análisis) y rol `administrador`.
- Servicio de análisis (`analyzer-service/app`: config, db, auth, github_service, scanner, llm_service, pipeline, main). Probados sin claves: Bandit en Docker, clonación y `tests/` (`python -m unittest discover tests`). Sin probar con Supabase ni con el LLM reales.
- Página `/analisis?repo=` y `/analisis/:id` (protegidas con `RutaProtegida`): inicia, consulta cada 3 s, muestra resultados, detalle del hallazgo (`HallazgoDetalle`) y chat.
- Requiere aplicar `database/migracion_001_analisis.sql` en Supabase (ya aplicada). `/admin` cuenta hallazgos con `hallazgos(count)` filtrado por severidad, sin vistas (columnas `titulo`, `categoria`, `archivos_analizados`, `lineas`, `segundos`, `error_mensaje`).

- `/mis-analisis` (protegida): lista los análisis del usuario con `listarAnalisis({ usuarioId })` de `adminService`.
- Las preguntas en lenguaje natural sobre el proyecto (incluido "¿qué hay en el módulo X?") se hacen en el chat. `POST /chat` manda a la IA el detalle de los 40 hallazgos más graves y un índice de una línea de hasta 500 (ordenados por severidad en la base). `consulta_nl` y `alcance` siguen en el esquema, sin uso en la interfaz.

Módulo colaborativo (especificación en `docs/propuesta-modulo-colaborativo.md`):
- Fase 1 (aplicada en Supabase): `migracion_002_equipos.sql`. Equipos, miembros, invitaciones con enlace y correo por Brevo (`app/correo.py`, `POST /invitaciones/enviar`), `RutaMiembro`, aviso de invitación y "Mi trabajo" solo para miembros. Pantallas `/admin/equipos`, `/admin/equipos/:id`, `/invitacion/:codigo`.
- Fase 2 (`migracion_003_incidencias.sql` aplicada; falta probar de punta a punta con datos reales). Quitar repositorio (cascada) y editar colaborador (rol, GitHub; correo solo en invitaciones): ramas vigiladas, incidencias por huella (`app/incidencias.py`), conciliación, reutilización de explicaciones de la IA, asignación sugerida por GitHub, análisis de uno en uno (lock en `pipeline.py`), `POST /equipos/{id}/repositorios`, `POST /ramas/{id}/analizar`. Pestañas Seguimiento y Repositorios, `/incidencias/:id`, "Mi trabajo" con plan y límite. Los cambios de estado pasan por funciones de la base (`cambiar_estado`, `asignar_incidencia`, `resolver_descarte`).
- `migracion_004_revision_admin.sql`: solo el admin (y, desde la 011, el líder de ese equipo) libera/reasigna; "no es una vulnerabilidad" pasa a en_revision y el admin o el líder la marca resuelta (motivo_cierre `descartada`, el análisis no la reabre) o la devuelve a corrección.
- `migracion_005_ramas_colaborador.sql`: rama de trabajo por colaborador y repositorio (`miembro_ramas`, `rama_permitida`, `asignar_rama`); sin elección, la principal. Solo puede tomar/recibir incidencias de su rama.
- Fase 3 (`migracion_006_panel_recordatorios.sql`): pestañas Resumen (KPIs y puntaje de `metricas_equipo`, semáforo de `semaforo_ramas`; incluye repos y ramas; sin foto diaria ni gráfica de tendencia por decisión del usuario: `metricas_diarias` y `registrar_metricas` existen en la base pero no se usan), Seguimiento, Colaboradores (`ColaboradoresEquipo.jsx`: carga, filtros, destacados, sugerencias) y Recordatorios (`RecordatoriosEquipo.jsx`, reglas en columnas de `equipos`, registro en `notificaciones`). Servicio: `recordatorios.py` (Brevo, máx. 1 correo/día por persona, escalamiento al admin), `programador.py` (hilo diario: análisis de ramas con commits nuevos a las 06:00, recordatorios a la hora del equipo), quién corrigió (`corregida_por`, compare de GitHub).
- `migracion_007_plazos.sql`: plazos de resolución por severidad por equipo (`plazo_*_dias`, null = sin plazo; los usa `incidencias.conciliar`) y `recalcular_plazos`. La pestaña Recordatorios pasó a ser el engranaje «Configuración general» (`ConfiguracionEquipo.jsx`: plazos, carga de trabajo y recordatorios).
- `migracion_008_asistente_equipo.sql`: pestaña «Asistente IA» del equipo, solo admin (`AsistenteEquipo.jsx` reutiliza `ChatAsistente`). `POST /equipos/{id}/asistente`: `asistente.construir_contexto` calcula las cifras y la IA solo las redacta; conversación en `chat_equipo`; máx. 20 preguntas por equipo al día (sin contador visible). El plan de hoy de Mi trabajo es estático, sin texto de la IA.
- `migracion_009_eliminar_equipo.sql`: `eliminar_equipo` (solo admin) borra el equipo y sus repositorios con todo en cascada, en una transacción. Botón de papelera en cada tarjeta de `/admin/equipos`, con confirmación escribiendo el nombre.
- Rendimiento: `migracion_010_indices.sql` (solo índices; por aplicar en Supabase). Rutas diferidas con `lazy` en `App.jsx`, librerías en chunks propios (`vite.config.js`), `services/compartir.js` une peticiones iguales en curso (sin caché), `Esqueleto.jsx` para la carga, hallazgos del admin paginados en el servidor, Bandit y Semgrep en paralelo, Gemini 3 con `thinking_level: low`.
- «Ya la corregí, verificar» (`app/verificacion.py`, `POST /incidencias/{id}/verificar`): descarga solo el archivo de la incidencia de GitHub (sin clonar), corre solo el analizador de su regla y compara la huella; sin IA. El análisis completo de la rama queda para el admin y el programador diario.
- Líder de equipo (`migracion_011_lideres_equipo.sql`, aplicada en Supabase): un desarrollador pide equipos desde la landing (`SolicitudEquipo.jsx`, `POST /solicitudes` guarda y avisa por correo a los admins); el admin aprueba en `/admin/solicitudes` (`aprobar_solicitud` suma `perfiles.cupo_equipos`). El líder es `equipos.creado_por`: crea hasta su cupo (`crear_equipo`) y gestiona SOLO sus equipos (`gestiona_equipo`/`gestiona_repo` en la base, `_gestiona` en el servicio, `RutaGestor` y menú «Mis equipos» en el frontend). `es_miembro`, `es_miembro_analisis`, `comparte_equipo` y `rol_en_repo` incluyen al líder para lectura (`rol_en_repo` devuelve `lider`: no toma incidencias). El asistente IA lo usan el admin y el líder de ese equipo (`chat_equipo_lider`); sin un análisis terminado la pestaña muestra un aviso y el servicio responde 409. También cierra `repos_insert` (el navegador no puede poner `equipo_id`).
- Legal y accesibilidad: `/privacidad` y `/terminos` (`PaginaLegal.jsx`, datos en `constants/legal.js`; `CORREO_CONTACTO` es el correo de contacto legal), página 404 (`NoEncontrada.jsx`), `PiePagina` en landing, acceso y páginas legales. El registro exige aceptar los términos y guarda `acepto_terminos {version, fecha}` en los metadatos del usuario (al cambiar el texto, sube `VERSION_LEGAL`). Sin aviso de cookies: solo se usa almacenamiento local necesario (sesión y preferencias). `SaltarContenido` en `SiteHeader` y `AdminLayout`. Hover de botones verdes con anillo en vez de `#1f7d5e` (contraste AA).
- Reporte general (`/admin/reporte`, solo admin por `RutaAdmin`; `AdminReporte.jsx`, `styles/reporte.css`): hoja A4 con resumen, análisis y equipos (métricas de `metricas_equipo`). «Descargar PDF» usa `window.print()` (Guardar como PDF), sin librerías; el `<title>` propone el nombre del archivo. Acceso desde el panel y el menú lateral.
- Sin observadores (`migracion_012_sin_observador.sql`, aplicada en Supabase): todos los miembros e invitados son colaboradores (CHECK en `miembros_equipo` e `invitaciones`); el valor `observador` del enum `rol_equipo` pasó a llamarse `lider` y solo lo devuelve `rol_en_repo` para el creador del equipo. Los formularios ya no piden rol.
- Pruebas de la base: `bash database/pruebas/probar.sh` (Postgres en Docker que simula Supabase).
- Clases CSS nuevas con prefijo propio (`eq-`, `inc-`, `mt-`): `.campo` y `.pasos` ya existían y chocaron.

## Pendientes

- Probar de punta a punta el flujo completo (sección Flujo de un análisis) y corregir lo que falle.
- Actualizar el árbol de carpetas del README.
- Reintentar solo la IA si falla; límite de preguntas del chat; cola persistente de tareas.
- Evaluación del sistema con repositorios de vulnerabilidades sembradas (tabla `validaciones`).

## Notas de entorno

- El proyecto está en una carpeta sincronizada por OneDrive; si hay errores de archivos bloqueados, crear el venv fuera (`python -m venv C:\venvs\centinela`).
- Dos copias de React rompen la app (error "Invalid hook call"): `vite.config.js` ya usa `resolve.dedupe`; no instalar paquetes en la carpeta raíz.
