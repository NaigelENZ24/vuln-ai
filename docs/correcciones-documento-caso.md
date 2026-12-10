# Correcciones al documento del estudio de caso (versión firmada)

Comparado con el proyecto real: rama `lideres-equipo-y-rendimiento`, migraciones 001 a 012, código de `frontend/` y `analyzer-service/`. Cada punto indica la página del PDF, qué dice el documento, qué hace el sistema y el texto propuesto.

Leyenda: 🔴 error de hecho (el tribunal lo puede comprobar en la demo o en el código) · 🟠 dato inexacto · 🟡 forma (numeración, erratas).

---

## 1. 🔴 El rol «Observador» ya no existe; el rol nuevo es «Líder de equipo»

La migración 012 eliminó a los observadores: todos los miembros son colaboradores. El líder de equipo (migración 011) es quien crea el equipo, después de que el administrador aprueba su solicitud desde la página principal. El documento no menciona al líder en ningún requisito ni historia (solo en la Figura 23).

Roles reales:
- **Desarrollador** (rol global): analiza sus repositorios y usa el chat.
- **Administrador** (rol global, asignado solo por SQL): supervisa todo, aprueba solicitudes y genera el reporte general.
- **Líder de equipo**: desarrollador con solicitud aprobada; crea sus equipos (hasta el cupo aprobado) y gestiona solo los suyos.
- **Colaborador**: miembro invitado; toma, corrige y verifica incidencias de su rama.

Dónde cambiarlo:

- **P12, OE3**, cambiar el final por: «…orientado a desarrolladores, líderes de equipo, colaboradores y administradores del sistema.»
- **P18, RU04**: «El líder de equipo (o el administrador) necesita crear equipos de trabajo, invitar colaboradores, vigilar ramas de GitHub y asignar incidencias con plazos.»
- **Añadir RU07**: «El desarrollador necesita solicitar al administrador permiso para crear equipos de trabajo y convertirse en líder de su equipo.»
- **P18, RF01**, descripción: «…diferenciando roles globales (administrador, desarrollador) y roles por equipo (líder, que es quien lo crea, y colaborador).» Actores: «Administrador, Desarrollador, Líder de equipo, Colaborador».
- **P21, RF05**, actores: «Administrador, Líder de equipo, Colaborador». En la descripción, «El administrador puede crear equipos…» pasa a «El líder de equipo o el administrador puede crear equipos…».
- **P21, RF06**, actores: «Administrador, Líder de equipo, Colaborador».
- **P26, HU04**, enunciado: «Como líder de equipo, quiero crear equipos, invitar colaboradores…».
- **P36–P38, casos de uso**: rehacer la **Figura 3**. Quitar «Observador» y su párrafo (CU07 de solo lectura). Añadir «Líder de equipo» con: solicitar equipo, crear equipo (hasta su cupo), invitar, vincular repositorio, asignar incidencias, configuración y asistente IA. Al administrador añadirle «aprobar o rechazar solicitudes» y «reporte general PDF».
- **P56, nota Figura 17**: «…que administra el líder de cada equipo o el administrador…».
- **P68, flujo 2**: «El líder de equipo (tras la aprobación de su solicitud) o el administrador crea un equipo en /admin/equipos…».

### Requisito e historia nuevos (para incluir la funcionalidad de líder)

**RF07 – Solicitud y aprobación de líderes de equipo**
- Descripción: El desarrollador envía desde la página principal una solicitud con el nombre del equipo, el tamaño (2–4, 5–10, más de 10 personas), el número de equipos (1 a 3) y una descripción. El servicio la guarda y avisa por correo (Brevo) a los administradores. El administrador la aprueba o la rechaza en /admin/solicitudes; al aprobarla, el solicitante recibe un cupo de equipos y pasa a ser líder de los equipos que cree.
- Actores: Desarrollador, Administrador.
- Criterios:
  - CA01: una sola solicitud pendiente por persona y solo valores permitidos en el formulario;
  - CA02: el líder solo ve y gestiona sus propios equipos (función `gestiona_equipo` y políticas RLS) y nadie puede aumentarse el cupo.
- RNF asociado: RNF02.

**HU08 – Líder de equipo**
- Enunciado: «Como desarrollador, quiero solicitar ser líder de equipo para coordinar con mis compañeros la corrección de vulnerabilidades de nuestro proyecto.»
- Criterios:
  - CA01: el administrador recibe un correo y aprueba en su panel;
  - CA02: el líder crea su equipo hasta el cupo aprobado y un tutorial de 5 pasos le muestra por dónde empezar.
- Sprint: 3.

Añadir RU07 → RF07 → HU08 → Sprint 3 → CP07 a la matriz de trazabilidad (P33).

---

## 2. 🔴 No existe gráfica SVG de tendencia ni se usa `metricas_diarias`

El frontend no tiene ninguna gráfica: no hay SVG ni librería de gráficos. Se decidió mostrar KPIs, puntaje y semáforo sin tendencia. La tabla `metricas_diarias` existe en la base pero la interfaz no la usa (por eso la Recomendación 3 propone usarla: eso sí es coherente).

- **P21, RF06 CA01**: «Muestra el puntaje de seguridad del equipo, sus indicadores (vencidas, % a tiempo) y el semáforo por rama vigilada.»
- **P27, HU06 CA01**: «Cálculo automatizado del puntaje (0 a 100) e indicadores del equipo mediante la función metricas_equipo.»
- **P34, Frontend**: quitar «gráficas vectoriales SVG nativas sin dependencias externas pesadas»; poner «iconografía vectorial (lucide-react) y estilos propios sin librerías de componentes».
- **P47, Tabla 24, Frontend**: quitar «renderizado de gráficas vectoriales SVG nativas».
- **P31, seguimiento HU06**: quitar «reemplazo de librería de gráficos por SVG nativo».
- **P46, BD**: «metricas_diarias: preparada para guardar una serie diaria del puntaje (0 a 100); en esta versión la interfaz calcula el puntaje en vivo y no muestra la serie histórica.»

---

## 3. 🔴 «Ya la corregí, verificar» no re-analiza la rama

Desde la optimización, la verificación **descarga solo el archivo de la incidencia** desde GitHub (sin clonar), ejecuta **solo el analizador de su regla** (Bandit o Semgrep), compara la huella y **no usa IA**. Endpoint: `POST /incidencias/{id}/verificar` (módulo `verificacion.py`). El re-análisis completo de la rama queda para el líder o el administrador (`POST /ramas/{id}/analizar`) y para el análisis diario de las 06:00 cuando hay commits nuevos.

- **P21, RF05**: «…los colaboradores gestionan estados y solicitan la verificación de su corrección: el sistema revisa únicamente el archivo afectado en el último commit de la rama, confirma si la huella desapareció y registra al autor.»
- **P26, HU05**, enunciado: «…para que el sistema verifique solo el archivo afectado y confirme el cierre vinculando mi commit.»
- **P42, actividades, paso 3**: «Verificación puntual: el colaborador pulsa "Ya la corregí, verificar", la incidencia pasa a en_revision y el servicio descarga solo ese archivo del último commit y ejecuta solo el analizador de su regla.»
- **P33 (CP05) y P70 (tabla de resultados)**: entrada `POST /incidencias/{id}/verificar` + `verificacion.py` (no `/ramas/{id}/analizar`); resultado «la verificación del archivo confirmó la ausencia de la huella…».
- **P69, flujo 2**: «El sistema verifica el archivo; si la huella desaparece, cierra la incidencia…».

---

## 4. 🔴 Pruebas declaradas que no están hechas

En P69–P72, «pruebas funcionales de extremo a extremo con un repositorio de prueba que contenía vulnerabilidades sembradas» con estado «Cumple», y en P27–P28 la HU07 aparece como «Completado». Pero en P31 el propio documento dice «Pendiente menor: … evaluación formal con casos sembrados», la carpeta `test-repos/` está vacía y la tabla `validaciones` no tiene datos. Si el tribunal pide ver ese repositorio, no existe.

Dos caminos (el primero es el recomendado):
1. **Hacer las pruebas antes de sustentar.** Crear un repositorio público pequeño con fallos sembrados (Python: `eval`, SQL concatenado, `subprocess` con `shell=True`; React: `dangerouslySetInnerHTML`; HTML con `innerHTML` en un `<script>`), analizarlo, corregir uno y verificarlo. Guardar capturas y anotar los resultados reales en la tabla.
2. **Describir solo lo que se hizo**:
   - 22 pruebas unitarias automatizadas del servicio (`python -m unittest discover tests`), que pasan;
   - pruebas de la base en un Postgres de Docker (`database/pruebas/probar.sh`) para las migraciones 002, 003, 005, 006, 007, 008, 009 y 011, que pasan;
   - análisis reales registrados en Supabase (el documento técnico cuenta 22 análisis sobre 10 repositorios).

   Dejar la evaluación con casos sembrados como pendiente (coincide con la Recomendación 1) y cambiar la HU07 a «Completado parcialmente: pruebas unitarias y de base; evaluación con casos sembrados pendiente».

Además:
- **CP03 / P70**: la reutilización de explicaciones por huella **solo ocurre en las ramas de equipo** (`incidencias.explicaciones_previas` se llama solo con rama vigilada). Un análisis individual repetido vuelve a llamar a la IA. Cambiar a: «segundo análisis de la misma rama de equipo sin cambios: se reutilizaron las explicaciones…».
- **P72, «tiempos inferiores a 35 segundos»**: comprobarlo con datos reales antes de dejarlo (consulta abajo).
- **P27 y P69**: «pruebas unitarias (pytest)» → el proyecto usa **unittest** (`python -m unittest discover tests`).

Consulta para Supabase (SQL Editor, solo lectura) para sacar cifras reales:

```sql
select count(*) as analisis,
       count(*) filter (where estado = 'completado') as completados,
       round(avg(segundos) filter (where estado = 'completado'), 1) as segundos_promedio,
       max(segundos) as segundos_maximo,
       count(distinct repositorio_id) as repositorios
from analisis;
select severidad, count(*) from hallazgos group by severidad;
select round(100.0 * count(explicacion_ia) / count(*), 1) as pct_explicados from hallazgos;
```

---

## 5. 🟠 Base de datos: cifras desactualizadas

Datos reales: **19 tablas**, **8 tipos enumerados** y **12 migraciones (001 a 012)**. La tabla nueva es `solicitudes_equipo` y la columna nueva es `perfiles.cupo_equipos`.

- **P44**: «…compuesta por 19 tablas relacionales (database/schema.sql) y evolucionadas mediante las migraciones 001 a 012, 8 tipos enumerados (rol_usuario, estado_analisis, nivel, estado_hallazgo, autor_mensaje, rol_equipo, estado_incidencia, motivo_cierre)…»
- **P48, Tabla 24**: «18 tablas» → «19 tablas».
- **P45**: en perfiles añadir «…rol global (desarrollador o administrador) y cupo de equipos aprobado».
- **P46**: añadir «solicitudes_equipo: solicitudes de desarrolladores para ser líderes de equipo (nombre, tamaño, número de equipos, estado y quién la resolvió)».
- **P46**: «chat_equipo: … historial del asistente IA del equipo (administrador y líder)».
- **Figura 7**: regenerar el diagrama para incluir `solicitudes_equipo`. Se puede exportar desde Supabase → Database → Schema Visualizer.
- **P74, Recomendación 4**: las migraciones 011 y 012 ya están aplicadas en Supabase; queda pendiente la 010 (índices). Ajustar el texto.

---

## 6. 🟠 Asistente IA del equipo: lo usan el administrador y el líder

- **P20, RF04**: «…y un asistente por equipo (para el administrador y el líder del equipo) basado en métricas reales…». Añadir en CA: «sin un análisis terminado, el asistente muestra un aviso y no consume la IA».
- **P44, AsistenteEquipo**: «Provee el contexto para el asistente del equipo (administrador y líder)…».

---

## 7. 🟠 Detalles técnicos inexactos

- **P39, secuencia paso 3**: Bandit y Semgrep corren **en dos contenedores en paralelo**, uno por herramienta, no en uno solo: «…levanta dos contenedores efímeros en paralelo (uno con Bandit y otro con Semgrep), sin red y en solo lectura, que devuelven JSON y se destruyen al terminar.»
- **P39, paso 4**: «…si el análisis es de una rama de equipo, consulta si la huella ya tiene una explicación previa para reutilizarla…».
- **P43–P44, diagrama de clases**: los métodos reales son `asignar_huellas` (no `calcular_huella`). La atribución del commit la hacen `conciliar` (con `github_service.autores_entre`) y la verificación (con `github_service.autor_ultimo_commit`); no hay método `atribuir_commit`. Añadir el módulo **Verificacion (verificacion.py)**: `ejecutar`, `analizar_archivo`, `ruta_segura`. Corregir la **Figura 6**.
- **P23, RNF04**: «100% de las llamadas a LLM encapsuladas con REGLA_DATOS» no es exacto: el asistente del equipo usa su propia instrucción equivalente y la pregunta del usuario va fuera de `<datos>`. Proponer: «Todo el contenido proveniente del repositorio analizado y de la base se envía encapsulado en `<datos>` con la instrucción de tratarlo como información no confiable; lista de modelos de respaldo en LLM_MODEL.»
- **P73, conclusión 2**: «garantizaron que la IA actúe exclusivamente como intérprete» es demasiado fuerte para un tribunal. Proponer: «redujeron el riesgo de que la IA siga instrucciones del código analizado y la limitaron a interpretar los hallazgos detectados».
- **P11 y P12**: «verificación automática tras commits» → «verificación tras cada commit, a pedido del colaborador o en el análisis diario automático».
- **P11, propósito**: «desarrollar y evaluar»: si la evaluación con casos sembrados no se hace, cambiar a «desarrollar y validar funcionalmente».

---

## 8. 🟠 Fechas del seguimiento frente al historial real

P30–P31 fechan los controles entre el 2/10 y el 17/11, pero el historial de Git muestra:

| Fecha (commit) | Entrega real |
|---|---|
| 27/10 | Primer commit del proyecto |
| 29/10 | Login y registro con Supabase |
| 4/11 | Panel de administración y roles |
| 10/11 | Servicio de análisis con IA, Semgrep, Mis análisis y chat |
| 19/11 | Módulo colaborativo: equipos, incidencias, panel y recordatorios |
| 25/11 | Líderes de equipo, rendimiento y verificación focalizada |
| 25/11 | Legal, accesibilidad y reporte general |
| después | Sin observadores (migración 012) y ajustes (aún sin commit en la rama) |

Si el tutor o el tribunal miran el repositorio, verán estas fechas. Lo más honesto es que el Sprint 0 (diseño, esquema y Docker) termine hacia el 26/10 y que los controles de los sprints 1 a 3 usen estas fechas. Ejemplo: HU05, la verificación focalizada, es del 25/11, no del 6/11. La duración de 8 semanas se puede mantener si incluye el análisis y el diseño previos.

---

## 9. 🟡 Forma

- **Numeración**: el índice dice 4.1 Arquitectura, 4.2 Diseño dinámico, 4.3 BD, 5.1 Tecnologías…, pero en el cuerpo aparecen 4.2, 4.3, 4.4, 5.2…5.6. Actualizar los títulos y regenerar el índice (en Word: clic derecho en el índice → Actualizar campos → Actualizar toda la tabla).
- **Erratas**:
  - «Bandit/Semprep» (P17) → Semgrep;
  - «crear_incvitacion» → crear_invitacion;
  - «semaforo - ramas» → semaforo_ramas;
  - «pipeline - py» → pipeline.py;
  - «( -- m)» → (--rm);
  - «jutno» → junto;
  - «gobiernn» → gobiernan;
  - «en_correcion» → en_correccion;
  - «sugerido - a» → sugerido_a;
  - «vuln_scanner» → vuln-scanner;
  - «Ejecucio n de l miscroservico» → Ejecución del microservicio.
- **Texto que se ve corrupto** al extraer el PDF: P14 «SAST-Genius redujo los falsos positivos en noopqorst», P42 «Verificación automatizada: vw"xy"» y P43 «el motor de st nuvwxv → "y - "s». Revisar en el Word si es un símbolo mal pegado o si en verdad falta texto. P14 tiene la frase cortada.
- **Referencias**:
  - en el texto (P14) dice «Agrawal y Ahi (2025)», pero en la lista dice **2026**: unificar con la fecha real del artículo;
  - en P15, «Avishree, Saikat Dutta…» debe citarse como **Khare et al. (2023)** (APA: apellido del primer autor), igual que en la lista;
  - verificar que el DOI `10.1109/msec.2026.3675646` abre el artículo.
- **Objetivos**: el OE3 usa «Diseñar e implementar». La plantilla de la sustentación prohíbe «implementar». En las diapositivas usa por ejemplo «Diseñar y desarrollar».

---

## Lo que SÍ es coherente (no tocar)

- Stack y versiones: React 19.3, Vite 8.3, React Router 7, lucide-react 1.64, supabase-js 2.118, Bandit 1.8.6, Semgrep 1.185.0, python:3.12-slim.
- Aislamiento del contenedor: `--network none`, `--read-only`, `--cap-drop ALL`, 1 GB, 1 CPU, 256 procesos, 10 min, usuario sin privilegios.
- Los 10 endpoints de P63 (son exactamente los de `main.py`).
- RLS en todas las tablas, funciones SECURITY DEFINER, invitaciones con hash SHA-256 y vencimiento de 7 días.
- Huella independiente del número de línea; reutilización de explicaciones (en ramas de equipo); respaldo entre modelos de IA.
- El cambio de alcance (de solo Python/Bandit a JS/React con Semgrep) está documentado como cambio en el seguimiento (P30), y eso es correcto.
- Las 17 pantallas (P73) coinciden con `frontend/src/pages`.
- Las recomendaciones 1, 2 y 3 coinciden con los pendientes reales.
