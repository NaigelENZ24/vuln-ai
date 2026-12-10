# Guía para la defensa ante el tribunal: Centinela

Preguntas probables con su respuesta y **dónde está cada cosa en el código** para mostrarlo si te lo piden. Las rutas son relativas a la carpeta del proyecto (`vuln-ai/`) y los números de línea son los de la rama `ajustes-presentacion`. Si editas un archivo, las líneas pueden moverse: busca por el nombre de la función con `Ctrl+Shift+F` en VS Code.

---

## 0. Datos clave para memorizar

| Dato | Valor | Dónde se ve |
|---|---|---|
| Modelo de IA en uso | **Google Gemini**: `gemini-3.5-flash`, con respaldo en `gemini-3.5-flash-lite` y `gemini-3.1-flash-lite` | `analyzer-service/.env` (LLM_PROVIDER, LLM_MODEL) y columna `analisis.modelo_llm` |
| Otro proveedor soportado | Anthropic Claude (cambiando `LLM_PROVIDER=anthropic`) | `analyzer-service/app/llm_service.py:62` |
| Analizadores | **Bandit 1.8.6** (Python/Django) y **Semgrep 1.185.0** (JS, TS, React, Django y HTML) | `sandbox/Dockerfile.scanner` |
| Análisis reales registrados | 25 (24 completados y 1 con error), tiempo mediano de 126 s, entre 12 s y 417 s | tabla `analisis` en Supabase |
| Hallazgos registrados | más de 1000 (la consulta llega al tope de 1000 filas de Supabase): 159 altos, 356 medios y 485 bajos en esa muestra | tabla `hallazgos` |
| Repositorio de demo | `test-repos/centinela-demo`: 13 vulnerabilidades sembradas, unos 17 s de escaneo | carpeta del proyecto |
| Hallazgos explicados por la IA | los 60 más graves de cada análisis | `llm_service.py:7` |
| Contexto del chat | 40 hallazgos en detalle más un índice de hasta 500 | `llm_service.py:154-155` |
| Límite del asistente del equipo | 20 preguntas por equipo al día | `main.py:21` |
| Límite del plan gratuito de Gemini | unas 20 peticiones al día por modelo | consola de Google AI Studio |
| Contenedor de escaneo | sin red, solo lectura, 1 GB, 1 CPU, 256 procesos, 10 min | `scanner.py:9-14` |
| Tablas / migraciones | 19 tablas, 8 tipos enumerados, 12 migraciones | `database/` |
| Pruebas | 22 pruebas del servicio (unittest) y pruebas de la base en PostgreSQL aislado | `analyzer-service/tests/`, `database/pruebas/` |

---

## ⭐ Las 4 preguntas más importantes (y lo que te preguntarán después)

### ⭐ 1. «¿Dónde y en qué archivo está la conexión con el modelo de IA?»

**Respuesta:**
> «Está en `analyzer-service/app/llm_service.py`. La función `generar` (línea 49) es la única puerta de entrada al modelo, y `_gemini` (línea 94) hace la llamada a Google Gemini con su SDK oficial. El proveedor, la lista de modelos y la clave se leen del archivo `.env` en `config.py` (líneas 17–19). Usamos `gemini-3.5-flash` con respaldo en dos modelos *flash-lite*: si uno falla, pasa al siguiente. Las instrucciones están en el mismo archivo: `SISTEMA_INTERPRETACION` (línea 15) y `REGLA_DATOS` (línea 10), que obliga a tratar el código como datos, no como órdenes.»

**Lo que te pueden preguntar después:**
- **«¿Dónde se llama a esa función durante un análisis?»** → En `pipeline.py:98`: `llm_service.interpretar(hallazgos)`, después del escaneo.
- **«¿Qué datos exactamente se le envían?»** → `llm_service.py:110` (`_ficha`): regla, descripción, CWE, archivo, línea, severidad, confianza y hasta 800 caracteres del código. Solo de los 60 hallazgos más graves.
- **«¿Cómo se asegura de que responda en el formato correcto?»** → Se le envía un esquema JSON obligatorio (`ESQUEMA_INTERPRETACION`, `llm_service.py:22`) y el sistema descarta las respuestas sobre hallazgos que no se le enviaron (`llm_service.py:137`).
- **«¿Y si se cae Gemini o se agota la cuota?»** → Reintenta 3 veces (`llm_service.py:85-91`), luego pasa al siguiente modelo (`generar`, línea 49) y, si todos fallan, los hallazgos se guardan igual sin explicación (`pipeline.py:96-101`).
- **«¿Se puede usar otro modelo?»** → Sí: con `LLM_PROVIDER=anthropic` usa Claude (`_anthropic`, `llm_service.py:62`). Solo cambia la configuración, no el código.
- **«¿Dónde está la clave de la IA?»** → En `analyzer-service/.env` (`LLM_API_KEY`), que no se sube a GitHub. El navegador nunca la ve.
- **«¿Dónde se usa para el chat?»** → `responder_chat` (`llm_service.py:162`), llamada desde `POST /chat` en `main.py:326`.

### ⭐ 2. «¿Qué reglas usan Semgrep y Bandit?»

**Respuesta:**
> «Bandit usa sus propias reglas para Python, identificadas por códigos como B307, uso de `eval`, o B608, inyección SQL: son 75 en la versión 1.8.6. Semgrep usa los paquetes oficiales `p/javascript` (74 reglas), `p/django` (28) y `p/react` (4), que se descargan al construir la imagen Docker (`sandbox/Dockerfile.scanner`, línea 4). Además usa **4 reglas propias** de Centinela en `sandbox/reglas-centinela.yml`: HTML insertado en la página con datos del usuario (XSS), `SECRET_KEY` de Django escrita en el código, `DEBUG` activado y `ALLOWED_HOSTS` abierto. Se ejecutan en `scanner.py`: `ejecutar_bandit` en la línea 92 y `ejecutar_semgrep` en la 97.»

**Lo que te pueden preguntar después:**
- **«¿Por qué dos analizadores?»** → Bandit solo entiende Python; Semgrep cubre JavaScript, TypeScript, React y también Django. Juntos revisan el backend y el frontend de un proyecto.
- **«¿Por qué crearon reglas propias?»** → Para cubrir huecos de los paquetes oficiales: por ejemplo, `innerHTML` con datos dinámicos en JavaScript puro, o configuraciones inseguras de `settings.py` en Django.
- **«Muéstreme una regla propia.»** → Abre `sandbox/reglas-centinela.yml`: cada regla tiene un `id`, los lenguajes, la severidad, el mensaje en español, el CWE y el patrón de código que busca.
- **«¿Cómo se analiza el JavaScript dentro de un HTML?»** → `scanner.py:48` (`extraer_scripts`) copia el contenido de cada `<script>` a un archivo `.js`, respetando los números de línea, para que Semgrep lo revise. El hallazgo apunta al `.html` original.
- **«¿Cómo sabe la severidad?»** → La da cada regla: Bandit con HIGH/MEDIUM/LOW y Semgrep con ERROR/WARNING/INFO, que se traducen a alta, media o baja (`scanner.py:15-16`). La prioridad combina severidad y confianza (`scanner.py:115`).
- **«¿Por qué las reglas se descargan al construir y no al analizar?»** → Porque al analizar el contenedor no tiene internet (`--network none`). Las reglas tienen que estar ya dentro de la imagen.
- **«¿Qué pasa si Bandit y Semgrep detectan lo mismo?»** → Se guardan los dos hallazgos, porque son reglas distintas, y la IA tiene la instrucción de mencionarlos como uno solo en el resumen (`llm_service.py:15`).

### ⭐ 3. «¿Cómo conectaron el envío de correos con Brevo?»

**Respuesta:**
> «Está en `analyzer-service/app/correo.py`. La función `enviar` (línea 136) hace una petición HTTP a la API de Brevo (`api.brevo.com/v3/smtp/email`) con la clave `BREVO_API_KEY` y el remitente verificado `CORREO_REMITENTE`, ambos del `.env` (`config.py`, líneas 23–24). En el mismo archivo están las plantillas: invitación, aviso de solicitud de líder, recordatorio y escalamiento. Las reglas de envío, como el máximo de un correo al día por persona, están en `recordatorios.py`.»

**Lo que te pueden preguntar después:**
- **«¿Por qué Brevo y no Gmail?»** → Brevo es un servicio de correo transaccional con plan gratuito y una API sencilla. Gmail limita los envíos automáticos y exige configurar contraseñas de aplicación. Así no usamos ninguna cuenta personal.
- **«¿Qué correos envía el sistema?»** → Invitaciones a un equipo (`correo.py:18`), aviso al admin de una solicitud de líder (`correo.py:44`), recordatorios al colaborador (`correo.py:107`) y escalamiento al líder de lo vencido (`correo.py:123`).
- **«¿Cuándo se envían los recordatorios?»** → Automáticamente cada día, a la hora que configura el equipo (`programador.py:48`), o a pedido con «Enviar ahora». Nunca más de uno al día por persona (`recordatorios.py:50`).
- **«¿Los correos llevan código del repositorio?»** → No, nunca: solo el título, la ubicación y el plazo. Además, todo texto que viene del usuario se escapa con `html.escape`.
- **«¿Qué pasa si no está configurado Brevo?»** → La aplicación funciona igual: las invitaciones se comparten copiando el enlace y las solicitudes se guardan sin aviso por correo (`correo.configurado()`, `correo.py:14`).
- **«¿Dónde se registra lo que se envió?»** → En la tabla `notificaciones`, que se ve en la configuración del equipo, en el «Registro de envíos».

### ⭐ 4. «¿Qué es la huella de la que hablan?»

**Respuesta:**
> «Es el identificador único de cada vulnerabilidad. Se calcula en `analyzer-service/app/incidencias.py`, en la función `asignar_huellas` (línea 18), como un **SHA-256 de la regla, el archivo y el código vulnerable, sin el número de línea**. Así, si el código se mueve, el sistema sabe que es la misma vulnerabilidad y no la duplica. Si la huella desaparece tras un commit, la vulnerabilidad se considera corregida. Eso es lo que comprueba "Ya la corregí, verificar" (`verificacion.py`).»

**Lo que te pueden preguntar después:**
- **«¿Por qué sin el número de línea?»** → Porque al editar el código las líneas se desplazan. Con la línea, cada cambio crearía una vulnerabilidad «nueva» duplicada.
- **«¿Qué pasa si la misma línea vulnerable aparece dos veces en un archivo?»** → La huella incluye también el número de aparición (1, 2…), así que cada una es una incidencia distinta (`incidencias.py:25-26`).
- **«¿Para qué más se usa la huella?»** → Para seguir cada incidencia entre análisis (crearla, actualizarla, reabrirla o resolverla, en `conciliar`, `incidencias.py:98`) y para **reutilizar la explicación de la IA** de una vulnerabilidad ya conocida sin volver a llamar al modelo (`incidencias.py:40`).
- **«¿Por qué SHA-256?»** → Genera un identificador fijo y corto a partir de un texto de cualquier tamaño; dos vulnerabilidades distintas no producen la misma huella en la práctica.
- **«¿Tiene alguna limitación?»** → Sí: un cambio solo de formato en la línea vulnerable (por ejemplo, renombrar una variable) cambia la huella. La incidencia se cerraría y el siguiente análisis la detectaría como nueva. La vulnerabilidad no se pierde, pero las métricas de «corregidas» quedan algo infladas. Mejorarlo comparando también el código cercano queda como trabajo futuro.
- **«Muéstreme dónde se compara al verificar.»** → En `verificacion.py`, función `ejecutar` (línea 51): busca si alguna huella nueva es igual a `inc["huella"]`. Si no está, la marca resuelta.
- **«¿Hay pruebas de esto?»** → Sí: `test_huella_no_depende_de_la_linea` en `analyzer-service/tests/test_basico.py`.

---

## 1. Preguntas sobre el modelo de IA y la «confianza»

### 1.1 «¿Cuál es el porcentaje de confianza de su modelo?»
**No entrenamos ningún modelo, así que no hay un porcentaje de confianza propio.** Respuesta sugerida:

> «Centinela no entrena ni ajusta un modelo de IA, y la IA no es la que detecta las vulnerabilidades, así que no reportamos un porcentaje de confianza del modelo. La detección la hacen Bandit y Semgrep, que son herramientas basadas en reglas. Cada hallazgo trae una **confianza** que asigna el propio analizador: alta, media o baja, según qué tan seguro está la regla de que el patrón es realmente un problema. Nosotros la guardamos y la combinamos con la severidad para calcular la prioridad. La IA usa un modelo ya entrenado, Gemini, solo para **explicar** esos hallazgos.»

Si te muestran interés en «qué tan bien funciona», añade:
> «La exactitud de la detección es la de Bandit y Semgrep. En nuestro repositorio sembrado detectó las 13 vulnerabilidades que colocamos. Una evaluación estadística con más repositorios, con precisión y falsos positivos, queda como recomendación; el sistema ya tiene una tabla `validaciones` preparada para registrarla.»

**Dónde mostrarlo:**
- Confianza de Bandit → `analyzer-service/app/scanner.py:121` (`a_hallazgo`): lee `issue_confidence` y lo traduce con `NIVELES` (línea 15).
- Confianza de Semgrep → `scanner.py:142` (`a_hallazgo_semgrep`): lee `metadata.confidence`; si la regla no la trae, usa «medio».
- Cómo se combina → `scanner.py:115` (`prioridad`).

### 1.2 «¿Qué modelo usaron y por qué?»
> «Google Gemini 3.5 Flash, con dos modelos de respaldo más livianos. Lo elegimos por su plan gratuito y su velocidad, y porque permite exigir la respuesta en un formato JSON fijo. El sistema también funciona con Claude de Anthropic: basta cambiar una variable de configuración.»

**Dónde:**
- `analyzer-service/app/config.py:17-19` lee `LLM_PROVIDER` y `LLM_MODEL`.
- `llm_service.py:46` arma la lista de modelos.
- `llm_service.py:49` (`generar`): prueba cada modelo en orden y, si uno falla, pasa al siguiente.
- `llm_service.py:85` (`_cliente_gemini`): reintenta hasta 3 veces si Google responde 429, 500 o 503.
- `llm_service.py:94` (`_gemini`): la llamada a Gemini. En la línea 101 se pide razonamiento corto (`thinking_level: low`) para que responda en pocos segundos.
- Base de datos: la columna `analisis.modelo_llm` guarda qué modelo respondió en cada análisis.

### 1.3 «¿Qué temperatura o parámetros usaron?»
> «No modificamos la temperatura: usamos los valores por defecto del proveedor. El control lo hacemos con instrucciones de sistema fijas y obligando a responder con un esquema JSON, que limita lo que el modelo puede devolver.»

**Dónde:** el esquema está en `llm_service.py:22` (`ESQUEMA_INTERPRETACION`) y se envía en `_gemini` (línea 104 en adelante: `response_mime_type` y `response_json_schema`).

### 1.4 «¿Entrenaron o hicieron fine-tuning?»
> «No. Usamos el modelo tal cual por su API. Lo que diseñamos fue el **prompt**: las instrucciones de sistema, el formato de los datos y el esquema de respuesta.»

**Dónde están los prompts:**
- `SISTEMA_INTERPRETACION`: `llm_service.py:15`, explica y prioriza los hallazgos.
- `SISTEMA_CHAT`: `llm_service.py:146`, el chat del análisis.
- `SISTEMA_EQUIPO`: `llm_service.py:184`, el asistente del equipo.
- `REGLA_DATOS`: `llm_service.py:10`, la instrucción de tratar el código como datos no confiables.

### 1.5 «¿Cómo evitan que la IA invente o que la engañen con el código?»
> «Tres medidas. La IA solo recibe hallazgos que ya detectaron los analizadores, numerados, y el sistema descarta cualquier respuesta sobre un número que no le enviamos. La respuesta debe seguir un esquema fijo, y la prioridad solo puede ser alta, media o baja. Y el código va dentro de etiquetas `<datos>` con la instrucción de no obedecer nada de lo que diga.»

**Dónde:** `llm_service.py:124` (`interpretar`). En la línea 137, `if i not in elegidos: continue` ignora los hallazgos que no se enviaron; en la línea 141 solo se acepta una prioridad válida.

---

## 2. Mapa del código: dónde está cada cosa

### 2.1 Conexión con GitHub
| Qué | Dónde | Cómo funciona |
|---|---|---|
| Validar la URL | `analyzer-service/app/github_service.py:19` (`parsear_url`), expresión regular en la línea 10 | Solo acepta `https://github.com/usuario/repo` |
| Comprobar que el repo existe, es público y tiene Python/JS/TS | `github_service.py:36` (`obtener_repo`) y `:26` (`_lenguajes`) | Consulta la API REST de GitHub (`api.github.com/repos/...`) |
| Lenguajes aceptados | `github_service.py:16` | Python, JavaScript y TypeScript |
| Validar una rama | `github_service.py:73` (`validar_rama`) | Devuelve el SHA del último commit |
| Descargar el código | `analyzer-service/app/pipeline.py:68-73` | `git clone --depth 1 --single-branch` a una carpeta temporal |
| Quién corrigió (entre dos commits) | `github_service.py:88` (`autores_entre`) | API «compare» de GitHub |
| Autor del último cambio de un archivo | `github_service.py:100` | Sirve para sugerir al responsable y para la verificación |
| Descargar un solo archivo (verificación) | `github_service.py:117` (`descargar_archivo`) | `raw.githubusercontent.com`, máximo 5 MB |
| Token (opcional) | `config.py:21`, `GITHUB_TOKEN` | Sube el límite de 60 consultas por hora |

### 2.2 Bandit y Semgrep (detección)
| Qué | Dónde |
|---|---|
| Imagen Docker con las herramientas y reglas | `sandbox/Dockerfile.scanner` |
| Reglas propias de Semgrep | `sandbox/reglas-centinela.yml` (HTML dinámico en el DOM y `SECRET_KEY` de Django) |
| Aislamiento del contenedor | `analyzer-service/app/scanner.py:9-14` (`AISLAMIENTO`): `--network none`, `--read-only`, `--cap-drop ALL`, límites |
| Ejecutar un contenedor | `scanner.py:34` (`_docker`): monta el código en solo lectura |
| Ejecutar Bandit | `scanner.py:92` (`ejecutar_bandit`) |
| Ejecutar Semgrep | `scanner.py:97` (`ejecutar_semgrep`) |
| JS dentro de `<script>` en HTML | `scanner.py:48` (`extraer_scripts`) |
| Bandit y Semgrep en paralelo | `pipeline.py:76-85` (`ThreadPoolExecutor`) |
| Convertir el resultado de Bandit | `scanner.py:121` (`a_hallazgo`) |
| Convertir el resultado de Semgrep | `scanner.py:142` (`a_hallazgo_semgrep`) |
| Versiones guardadas por análisis | `scanner.py:105` (`versiones`) → columna `analisis.version_bandit` |

### 2.3 🔥 Cómo sabe la severidad y cómo clasifica
**Severidad: la decide el analizador, no la IA.**
- Bandit entrega `issue_severity` = HIGH, MEDIUM o LOW, que se traduce a alto, medio o bajo (`scanner.py:15`, `NIVELES`).
- Semgrep entrega `severity` = ERROR, WARNING o INFO, que se traduce a alto, medio o bajo (`scanner.py:16`, `NIVELES_SEMGREP`).

**Confianza:** también viene del analizador (alta, media o baja; ver 1.1).

**Prioridad inicial:** la calcula el sistema en `scanner.py:115` (`prioridad`):
- puntos: alto = 2, medio = 1, bajo = 0 (`scanner.py:17`);
- prioridad = puntos de severidad + puntos de confianza;
- **≥ 3 → alta, 2 → media, menos de 2 → baja.**
- Ejemplo: severidad alta (2) + confianza media (1) = 3, así que la prioridad es alta.

**Ajuste de la IA:** la IA puede subir o bajar la prioridad según el impacto real; solo se aceptan alto, medio o bajo (`llm_service.py:141`). La severidad original del analizador no cambia.

**Categoría:**
- en Bandit, según el prefijo de la regla, de B1 a B7 (`scanner.py:19`, `CATEGORIAS`). Por ejemplo, B6xx es «Inyección»;
- en Semgrep, según el campo `vulnerability_class` de la regla.

**CWE:** viene del analizador (`issue_cwe` en Bandit, `metadata.cwe` en Semgrep).

**Qué hallazgos explica la IA:** los ordena por severidad y luego por confianza y toma los 60 primeros (`llm_service.py:126-128`).

**Riesgo global del análisis:** es la severidad más grave encontrada (`frontend/src/utils/analisisUI.js:16`, `riesgoGlobal`).

**Traducción a la interfaz:** la base guarda alto, medio o bajo y la pantalla muestra Alta, Media o Baja (`frontend/src/utils/severidad.js`).

### 2.4 Conexión con la IA
| Qué | Dónde |
|---|---|
| Configuración (proveedor, modelos, clave) | `analyzer-service/app/config.py:17-19` y `.env` |
| Punto único de llamada | `llm_service.py:49` (`generar`) |
| Gemini | `llm_service.py:85` (cliente) y `:94` (llamada) |
| Claude | `llm_service.py:62` (`_anthropic`) |
| Explicar el análisis | `llm_service.py:124` (`interpretar`), llamado desde `pipeline.py:98` |
| Datos que recibe la IA por hallazgo | `llm_service.py:110` (`_ficha`): regla, descripción, CWE, archivo, línea, severidad, confianza y hasta 800 caracteres de código |
| Chat del análisis | `llm_service.py:162` (`responder_chat`) ← `main.py:326` (`POST /chat`) |
| Asistente del equipo | `llm_service.py:191` (`responder_equipo`) ← `main.py:286` (`POST /equipos/{id}/asistente`); las cifras las calcula `asistente.py:14` (`construir_contexto`) |
| Reutilizar explicaciones por huella | `incidencias.py:40` (`explicaciones_previas`), en `pipeline.py:89` |

### 2.5 Envío de correos
**No usamos Gmail: usamos la API de Brevo (plan gratuito).** El remitente es un correo verificado en Brevo.

| Qué | Dónde |
|---|---|
| Clave y remitente | `config.py:23-24` (`BREVO_API_KEY`, `CORREO_REMITENTE`) |
| Envío | `analyzer-service/app/correo.py:136` (`enviar`): `POST https://api.brevo.com/v3/smtp/email` |
| Plantilla de invitación | `correo.py:18`, usada en `main.py:258` (`POST /invitaciones/enviar`) |
| Aviso al admin de una solicitud de líder | `correo.py:44`, usado en `main.py:125` (`POST /solicitudes`) |
| Recordatorio al colaborador | `correo.py:107` |
| Escalamiento al líder | `correo.py:123` |
| Reglas de recordatorios (máximo 1 al día por persona) | `analyzer-service/app/recordatorios.py:50` (`ejecutar`) |
| Envío automático diario | `analyzer-service/app/programador.py:48` (`_recordatorios`) y `:69` (`iniciar`) |
| Registro de envíos | tabla `notificaciones` |

Seguridad: los correos **nunca** llevan código del repositorio, y todo texto del usuario se escapa con `html.escape`.

### 2.6 Usuarios, sesión y permisos
| Qué | Dónde |
|---|---|
| Cliente de Supabase en el navegador (clave pública) | `frontend/src/services/supabaseClient.js:3` |
| Sesión, perfil y rol en la interfaz | `frontend/src/context/AuthContext.jsx` (`esAdmin`, `esLider`) |
| El frontend envía el token al servicio | `frontend/src/services/analyzerApi.js:5` (`llamar`), línea 12 |
| El servicio valida el token | `analyzer-service/app/auth.py:6` (`usuario_actual`) |
| ¿Es admin? / ¿gestiona el equipo? | `main.py:111` (`_es_admin`), `main.py:116` (`_gestiona`) |
| Crear el perfil al registrarse | `database/schema.sql:106` (`crear_perfil`) y trigger en la `:119` |
| Rol de admin en la base | `schema.sql:124` (`es_administrador`) |
| Seguridad por filas (RLS) | `schema.sql:144-195` y las migraciones 002 a 012 |
| Líder: gestiona solo su equipo | `database/migracion_011_lideres_equipo.sql:44` (`gestiona_equipo`) |
| Crear equipo hasta el cupo | `migracion_011_lideres_equipo.sql:146` (`crear_equipo`) |
| Aprobar solicitud de líder | `migracion_011_lideres_equipo.sql:331` (`aprobar_solicitud`) |
| Rutas protegidas en el frontend | `frontend/src/components/RutaProtegida.jsx`, `RutaAdmin.jsx`, `RutaGestor.jsx`, `RutaMiembro.jsx` |

### 2.7 Recorrido completo de un análisis
1. El usuario pega la URL → `frontend/src/pages/Analisis.jsx` llama a `iniciarAnalisis` (`frontend/src/services/analyzerApi.js`).
2. `POST /analyses` → `analyzer-service/app/main.py:81` (`crear_analisis`): valida el token, consulta GitHub, crea el análisis en estado `pendiente` y lo lanza en segundo plano.
3. `analyzer-service/app/pipeline.py:55` (`ejecutar`): turno de uno en uno con un lock. Luego `pipeline.py:61` (`_ejecutar`): clona el repositorio, ejecuta Bandit y Semgrep en paralelo, calcula las huellas, llama a la IA y guarda los hallazgos.
4. La pantalla consulta el estado cada 3 segundos (`Analisis.jsx:19`, `INTERVALO_MS = 3000`) hasta que termina.
5. Al terminar muestra el riesgo, el resumen, los hallazgos y el chat.

### 2.8 Módulo de equipos
| Qué | Dónde |
|---|---|
| Huella de cada vulnerabilidad | `analyzer-service/app/incidencias.py:18` (`asignar_huellas`): SHA-256 de regla, archivo, código y número de aparición, **sin número de línea** |
| Crear, reabrir y resolver incidencias tras cada análisis | `incidencias.py:98` (`conciliar`) |
| Sugerir responsable según GitHub | `incidencias.py:72` (`_sugerencias`) |
| Plazos por severidad | `incidencias.py:61` (`_plazos`). Por defecto: alta 7 días, media 30 y baja 90 (configurable) |
| Cambios de estado (tomar, corregir, verificar, no es vulnerabilidad) | `database/migracion_005_ramas_colaborador.sql:57` (`cambiar_estado`) |
| Límite de incidencias en corrección | columna `equipos.limite_en_correccion` (por defecto 3) |
| «Ya la corregí, verificar» | `main.py:231` → `analyzer-service/app/verificacion.py:51` (`ejecutar`): descarga solo el archivo, ejecuta solo el analizador de esa regla y compara la huella |
| Resolver «no es una vulnerabilidad» (líder o admin) | `migracion_011_lideres_equipo.sql:250` (`resolver_descarte`) |
| Puntaje del equipo | `database/migracion_006_panel_recordatorios.sql:54` (`_metricas`) |
| Semáforo de ramas | `migracion_006_panel_recordatorios.sql:112` (`semaforo_ramas`) |
| Análisis diario a las 06:00 si hay commits nuevos | `analyzer-service/app/programador.py:27` (`_analisis_diario`) |

**Fórmula del puntaje del equipo** (`_metricas`):
> **puntaje = 100 − (10 × altas abiertas + 4 × medias abiertas + 1 × bajas abiertas + 5 × vencidas)**, con un mínimo de 0.
> Pesa más lo grave y lo vencido. Con 0 incidencias abiertas el puntaje es 100.

### 2.9 Panel del administrador y reporte
| Qué | Dónde |
|---|---|
| Panel general | `frontend/src/pages/AdminDashboard.jsx` |
| Detalle de un análisis (hallazgos paginados) | `frontend/src/pages/AdminAnalisisDetalle.jsx` |
| Solicitudes de líder | `frontend/src/pages/AdminSolicitudes.jsx` |
| Reporte PDF | `frontend/src/pages/AdminReporte.jsx:77`: usa `window.print()` → «Guardar como PDF», sin librerías |

### 2.10 Pruebas
| Qué | Dónde | Cómo se ejecuta |
|---|---|---|
| 22 pruebas del servicio | `analyzer-service/tests/test_basico.py` | `cd analyzer-service; .venv\Scripts\python -m unittest discover tests` |
| Pruebas de permisos de la base | `database/pruebas/*.sql` | `bash database/pruebas/probar.sh` (PostgreSQL en Docker) |
| Repositorio con vulnerabilidades sembradas | `test-repos/centinela-demo/` | se analiza desde la aplicación |

---

## 2.11 🔥 Docker: preguntas y dónde está

### Dónde está todo lo de Docker
| Qué | Dónde |
|---|---|
| Receta de la imagen `vuln-scanner` | `sandbox/Dockerfile.scanner` (8 líneas) |
| Base de la imagen | `Dockerfile.scanner:1`: `FROM python:3.12-slim` |
| Instalación de Bandit 1.8.6 y Semgrep 1.185.0 (versiones fijas) | `Dockerfile.scanner:2` |
| Descarga de las reglas de Semgrep **al construir** (javascript, react, django) | `Dockerfile.scanner:3-4` |
| Reglas propias de Centinela copiadas a la imagen | `Dockerfile.scanner:5` |
| Usuario sin privilegios `scanner` (no root) | `Dockerfile.scanner:6-7` |
| Nombre de la imagen que usa el servicio | `analyzer-service/app/scanner.py:7`: `IMAGEN = "vuln-scanner"` |
| Opciones de aislamiento | `scanner.py:9-14` (`AISLAMIENTO`) |
| Comando `docker run` que se ejecuta | `scanner.py:34-42` (`_docker`) |
| Bandit dentro del contenedor | `scanner.py:92` (`ejecutar_bandit`) |
| Semgrep dentro del contenedor | `scanner.py:97` (`ejecutar_semgrep`) |
| Dos contenedores en paralelo por análisis | `pipeline.py:76-85` |
| Contenedor de la verificación de un solo archivo | `verificacion.py:26` (`analizar_archivo`) |
| Error cuando Docker falla | `scanner.py:85` (`_leer_json`) y `pipeline.py:124-134` |

### Qué hace cada opción de aislamiento (`scanner.py:9-14`)
| Opción | Para qué |
|---|---|
| `--rm` | El contenedor se borra al terminar: cada análisis empieza limpio |
| `--network none` | Sin internet: aunque el código fuera malicioso, no puede enviar datos fuera |
| `--read-only` | El sistema de archivos del contenedor no se puede modificar |
| `--tmpfs /tmp` | Única carpeta escribible, en memoria, y se borra al terminar |
| `--mount ...,readonly` (línea 38) | El código clonado entra en **solo lectura**: el análisis no puede alterarlo |
| `--memory 1g` | Máximo 1 GB de RAM |
| `--cpus 1` | Máximo 1 núcleo de CPU |
| `--pids-limit 256` | Máximo 256 procesos (evita una «bomba» de procesos) |
| `--cap-drop ALL` | Quita todos los permisos especiales del sistema |
| `--security-opt no-new-privileges` | Ningún proceso puede ganar más permisos dentro del contenedor |
| `timeout=600` (línea 41) | Si tarda más de 10 minutos, el servicio lo corta |

### Preguntas y respuestas

**🔥 ¿Por qué usan Docker?**
> «Porque analizamos código de terceros que no conocemos. Docker nos da un entorno aislado y desechable: el código se analiza sin internet, en solo lectura, sin permisos y con límites de memoria, CPU y tiempo. Si un repositorio intentara algo malicioso, no podría dañar el servidor ni enviar información fuera. Además garantiza que todos usen exactamente las mismas versiones de Bandit, Semgrep y sus reglas.»

**🔥 ¿Por qué Docker tiene que estar encendido?**
> «Porque cada análisis lanza contenedores en ese momento: uno con Bandit y otro con Semgrep. Docker es el motor que los crea. Si está apagado, el servicio no puede escanear y el análisis termina con error. El resto de la aplicación (inicio de sesión, ver análisis anteriores, equipos, chat) sí funciona sin Docker, porque no escanea nada.»

**¿Qué pasa exactamente si Docker está apagado?**
> «El comando `docker run` falla. El servicio no recibe un resultado válido y lanza el error "Bandit no devolvió un resultado válido" (`scanner.py:85`). El análisis queda en estado **error** con ese mensaje (`pipeline.py:124-134`); no se pierde nada y basta con volver a lanzarlo. En la verificación de una incidencia, esta vuelve a "en corrección" con la nota "No se pudo verificar".»

**¿Por qué no ejecutar Bandit y Semgrep directamente en el servidor, sin Docker?**
> «Por seguridad y por orden. Sin Docker, el análisis correría con todos los permisos del servidor y con acceso a internet y a nuestras claves. Con Docker, queda encerrado. Además, Semgrep y Bandit tienen muchas dependencias; dentro de la imagen no chocan con las del servicio.»

**¿El código del repositorio se ejecuta dentro de Docker?**
> «No. Bandit y Semgrep solo **leen** el código. El contenedor es una capa extra por si algún archivo intentara explotar un fallo del propio analizador.»

**¿Cuántos contenedores se crean?**
> «Dos por análisis, uno con Bandit y otro con Semgrep, en paralelo (`pipeline.py:76-85`). Uno por verificación de una incidencia. Todos se borran al terminar (`--rm`). Los análisis se procesan de uno en uno (`pipeline.py:55`), así que en el peor caso hay pocos contenedores a la vez.»

**¿Docker necesita internet?**
> «Solo para **construir** la imagen, porque descarga Bandit, Semgrep y las reglas (`Dockerfile.scanner:2-4`). Al **analizar**, el contenedor corre sin red: por eso las reglas se descargan antes y quedan dentro de la imagen.»

**¿Cómo se construye la imagen?**
> Una vez, desde la carpeta del proyecto:
> ```powershell
> docker build -f sandbox/Dockerfile.scanner -t vuln-scanner sandbox
> ```
> Para comprobar que existe: `docker images vuln-scanner`.

**¿Por qué Docker y no una máquina virtual?**
> «Una máquina virtual tarda minutos en arrancar y usa mucha memoria. Un contenedor arranca en uno o dos segundos y se destruye al terminar, lo que encaja con un análisis por petición.»

**¿Por qué el usuario `scanner` y no root?**
> «Si alguien lograra ejecutar algo dentro del contenedor, lo haría sin privilegios. Es una capa más de defensa (`Dockerfile.scanner:6-7`).»

**¿Qué es Docker Desktop y por qué en Windows?**
> «Es la versión de Docker para Windows. Ejecuta los contenedores Linux sobre WSL2. Por eso hay que abrirlo antes de usar Centinela; en un servidor Linux de producción bastaría el servicio de Docker, sin Desktop.»

**¿Qué pasa si un análisis se cuelga o usa demasiada memoria?**
> «Docker lo limita a 1 GB y 1 CPU, y el servicio lo corta a los 10 minutos. El análisis queda en error con el mensaje "El análisis tardó demasiado y se canceló" (`pipeline.py:128-129`), y el servidor sigue funcionando.»

**¿Docker es 100 % seguro?**
> «Ningún aislamiento es absoluto, pero combinamos varias capas: sin red, solo lectura, sin permisos, usuario sin privilegios, límites de recursos y contenedor desechable. Para comprometer el servidor haría falta, además, un fallo en el propio Docker.»

---

## 3. Escenarios «muéstreme el código»

**«Muéstreme cómo usan Docker.»**
→ `sandbox/Dockerfile.scanner`: «Esta es la imagen: Python, Bandit y Semgrep con versiones fijas, las reglas descargadas al construir y un usuario sin privilegios». Luego `scanner.py:9` (`AISLAMIENTO`) y `scanner.py:34` (`_docker`): «Y aquí se lanza cada contenedor, sin red, en solo lectura y con límites».


Ten abiertos en VS Code, antes de empezar: `scanner.py`, `llm_service.py`, `pipeline.py`, `main.py`, `incidencias.py` y `verificacion.py`. Para saltar a una función, usa `Ctrl+P` y escribe `@` con el nombre, o `Ctrl+Shift+O` dentro del archivo.

**«Muéstreme dónde ejecutan Bandit.»**
→ `scanner.py:92` (`ejecutar_bandit`). Explica: «Ejecuta `bandit -r /code -f json` dentro del contenedor». Luego baja a `_docker` (línea 34) y a `AISLAMIENTO` (línea 9): «aquí se ve que corre sin red y en solo lectura».

**«Muéstreme cómo se conecta con la IA.»**
→ `llm_service.py:49` (`generar`): «Es el único punto de entrada; recorre los modelos configurados». Luego `_gemini` (línea 94): «Aquí se envían las instrucciones de sistema, los mensajes y el esquema JSON».

**«¿Dónde está el prompt?»**
→ `llm_service.py:15` (`SISTEMA_INTERPRETACION`) y `:10` (`REGLA_DATOS`).

**«¿Cómo decide la severidad?»**
→ `scanner.py:15-16` (tablas de traducción) y `:115` (`prioridad`). Explica la fórmula de puntos de la sección 2.3.

**«¿Cómo saben que una vulnerabilidad fue corregida?»**
→ `incidencias.py:18` (`asignar_huellas`) y `verificacion.py:51` (`ejecutar`). Señala la línea donde se compara `h["huella"] == inc["huella"]`.

**«¿Dónde está la seguridad de la base?»**
→ `database/schema.sql:144` (activa RLS) y las políticas `create policy` de la 154 en adelante. Por ejemplo, la política `analisis_select` permite ver un análisis solo a su dueño o al admin.

**«¿Cómo envían los correos?»**
→ `correo.py:136` (`enviar`): una petición HTTP a la API de Brevo. Luego `recordatorios.py:50` para las reglas.

**«¿Cómo validan quién llama al servicio?»**
→ `auth.py:6` (`usuario_actual`): toma el token de la cabecera `Authorization` y lo valida con Supabase. Todas las rutas lo usan con `Depends(usuario_actual)` (`main.py`).

**«¿Dónde se clona el repositorio?»**
→ `pipeline.py:68-73`: `git clone --depth 1`, con `--` antes de la URL para evitar inyección de argumentos.

**«¿Qué pasa si falla la IA?»**
→ `pipeline.py:96-101`: el `try/except` guarda los hallazgos aunque la IA falle.

**«Muéstreme el endpoint del chat.»**
→ `main.py:326` (`chat`): comprueba que el análisis es del usuario, limita a 30 preguntas por conversación y llama a `responder_chat`.

---

## 4. Más preguntas por tema

### Problema, alcance y aporte
- **¿Qué problema resuelve?** Los reportes de los analizadores son técnicos y difíciles de entender. Centinela los explica en español, los prioriza, permite preguntar y da seguimiento en equipo.
- **¿Qué aporta si Bandit y Semgrep ya existen?** Convierte una lista técnica de alertas en un proceso: entender, priorizar, asignar, corregir y verificar.
- **¿Diferencia con SonarQube, Snyk o GitHub Advanced Security?** Ellos detectan muy bien, pero sus reportes son técnicos, en inglés y varios son de pago. Centinela explica en español, permite conversar y gestiona el equipo, sin costo.
- **¿Por qué solo repositorios públicos?** Para no manejar credenciales de terceros. Los repositorios privados quedan como recomendación, con inicio de sesión mediante GitHub.
- **¿Por qué añadieron JavaScript y Semgrep si el plan era solo Python?** Fue un cambio de alcance registrado en el seguimiento: los proyectos reales mezclan Python y JavaScript.

### Seguridad
- **¿Ejecutan el código analizado?** No, solo se lee. Aun así, se lee en un contenedor sin red y en solo lectura.
- **¿Qué pasa si suben un repositorio malicioso?** No puede salir a internet ni escribir en el servidor; los recursos y el tiempo están limitados.
- **¿Cómo impiden que alguien vea datos ajenos?** Con RLS en la base. Lo verifican las pruebas de `database/pruebas`.
- **¿Puede alguien hacerse administrador?** No: el rol solo se asigna por SQL.
- **¿Dónde están las claves?** En `.env`, que no se sube a Git. El navegador solo tiene la clave pública.
- **¿Hicieron una auditoría de seguridad?** Sí. Por ejemplo, se corrigió que un usuario pudiera ligar un repositorio a un equipo ajeno (`repos_insert` en la migración 011).

### IA
- **¿Por qué la IA no detecta?** Porque puede inventar o pasar por alto vulnerabilidades. Khare et al. (2023) midieron solo un 62,8 % de exactitud.
- **¿Qué se envía a la IA?** Hasta 60 hallazgos con un máximo de 800 caracteres de código cada uno, solo de repositorios públicos.
- **¿Cuánto cuesta?** Nada en el plan gratuito, con un límite de unas 20 peticiones al día por modelo; por eso hay respaldo entre modelos y reutilización de explicaciones.
- **¿Responde en otros idiomas?** Las instrucciones piden responder en español.
- **¿La IA guarda los datos?** Usamos la API: los datos viajan cifrados por HTTPS. La política de retención depende del proveedor. Solo se envían fragmentos de código público.

### Arquitectura y rendimiento
- **¿Por qué microservicio y no todo en el frontend?** Porque clonar, ejecutar Docker, usar la IA y enviar correos requiere claves y recursos que no pueden estar en el navegador.
- **¿Cuánto tarda un análisis?** Desde unos 12 segundos en repositorios pequeños hasta unos 7 minutos en los grandes (mediana de 126 s en los análisis reales).
- **¿Escala?** Hoy procesa un análisis a la vez. Para escalar haría falta una cola persistente y varios servidores; está en las recomendaciones.
- **¿Qué pasa si se reinicia el servicio?** Los análisis en curso quedan marcados como error al arrancar (`main.py`, `ciclo_de_vida`); el usuario los vuelve a lanzar.

### Equipos
- **¿Qué es una incidencia?** Una vulnerabilidad que persiste entre análisis de una rama de equipo y que tiene responsable, plazo y estado.
- **¿Cómo se identifica?** Por su huella SHA-256, sin el número de línea.
- **¿Qué limitaciones tiene la huella?** Un cambio solo de formato en la línea cambia la huella: se cierra la vieja y aparece una nueva. La vulnerabilidad no se pierde.
- **¿Puede un colaborador cerrar una vulnerabilidad sin corregirla?** No. Solo la cierra la verificación (si la huella desaparece) o el líder o el admin al aceptar que no es una vulnerabilidad.
- **¿Qué roles hay?** Dos tipos de usuario (desarrollador y administrador) y, en los equipos, líder y colaborador.

### Metodología y documentación
- **¿Cómo aplicaron Scrum siendo dos?** Con roles compartidos, revisión con el tutor por sprint y 4 sprints de 2 semanas.
- **¿Dónde está el backlog?** Tabla 19; los sprints en la Tabla 20; la trazabilidad en la Tabla 23.
- **¿Cómo controlaron los cambios de la base?** Con migraciones numeradas de la 001 a la 012, cada una con sus pruebas.

---

## 5. Preguntas trampa

| Pregunta | Respuesta |
|---|---|
| «¿Cuál es la precisión de su modelo?» | No entrenamos un modelo y la IA no detecta. La detección es de Bandit y Semgrep. Ver 1.1. |
| «¿Qué dataset usaron?» | Ninguno para entrenar. Probamos con repositorios públicos reales (25 análisis) y con un repositorio con 13 vulnerabilidades sembradas. |
| «¿Y si la IA explica mal?» | La IA orienta, no decide. Siempre se muestran la regla, el archivo, la línea y el código original. |
| «¿Por qué no corrige automáticamente?» | Decisión de seguridad: un cambio automático puede romper el proyecto. El desarrollador mantiene el control. |
| «¿Funciona sin internet?» | No. Necesita GitHub, Supabase y la IA. Solo el escaneo corre aislado, sin red. |
| «Apague Docker: ¿qué pasa?» | El análisis queda en estado error con un mensaje claro y no se pierde nada; el resto de la aplicación sigue funcionando. Se vuelve a lanzar con Docker encendido. |
| «¿No es exagerado usar Docker para leer código?» | Analizamos código de desconocidos. Aislarlo cuesta uno o dos segundos por análisis y evita que un repositorio malicioso llegue a nuestras claves o al servidor. |
| «¿Qué pasa si se agota Gemini?» | Pasa al siguiente modelo; si todos fallan, los hallazgos se guardan igual sin explicación. |
| «¿Su sistema tiene vulnerabilidades?» | Le hicimos una auditoría y corregimos lo encontrado. Ningún sistema es 100 % seguro; por eso el análisis está aislado y los permisos los controla la base. |
| «¿Esto lo hizo la IA?» | Usamos asistentes de IA como apoyo, como cualquier herramienta de desarrollo, pero el diseño, las decisiones y la integración son nuestros y podemos explicar cada parte. |

**Regla de oro:** si no sabes algo, no inventes. Di «en esta versión no lo abordamos; queda como trabajo futuro».

---

## 6. Antes de la sustentación

- [ ] **Encender Docker Desktop** y comprobar que la imagen existe: `docker images vuln-scanner`.
- [ ] Abrir en VS Code los archivos de la sección 3 (y `sandbox/Dockerfile.scanner`) y probar los atajos.
- [ ] Analizar `centinela-demo` con antelación y tener el resultado listo.
- [ ] Revisar en Supabase las cifras de la sección 0, por si cambiaron.
- [ ] Ensayar las preguntas 🔥 en voz alta, cada una en menos de 30 segundos.
- [ ] Repartir los temas: uno responde IA, seguridad y equipos; el otro, arquitectura, metodología y pruebas.
