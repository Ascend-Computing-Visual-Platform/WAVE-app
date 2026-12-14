# Auditoría de API móvil de HarmonyOS

[English](../../../mobile-api-audit.md) · [简体中文](../../zh-CN/docs/mobile-api-audit.md) · [繁體中文](../../zh-TW/docs/mobile-api-audit.md) · [日本語](../../ja/docs/mobile-api-audit.md) · [Français](../../fr/docs/mobile-api-audit.md) · **Español**

> Fecha de auditoría: 2026-08-01
> Rama de la app: `codex/migrate-harmony-console`; origen del contrato de backend: WAVE-cloud `codex/feat-harmony-mobile-mvp`
> Base: rutas FastAPI/OpenAPI, modelos Pydantic/SQLAlchemy, servicios y pruebas del backend, y cliente Web API. El cliente HarmonyOS utiliza estrictamente `/api/v1/*`.

## Resumen

WAVE-cloud ya soporta el plano de control de lectura para el MVP de Phone: inicio de sesión/usuario, espacios de trabajo, proyectos de nivel raíz, versiones, conjuntos de datos, modelos, actividad, resúmenes/detalles/resultados/checkpoints de Jobs, validación de TaskSpec, vista previa y puesta en cola de pipelines, catálogo/cotización de cómputo, libro mayor Mock e inferencia de una sola imagen con ONNX Runtime con alcance de propietario (`owner-scoped`).

Esta rama incorporó cuatro categorías de contratos de backend para cerrar los ciclos de seguridad móvil:

1. `pause`/`resume`/`retry`/`cancel` de Jobs con esquema fijo y cola acotada de registros solo para el propietario (`owner-only`);
2. Protección de repetición/conflicto/concurrencia mediante `Idempotency-Key` con alcance de usuario en `/pipelines/jobs`;
3. Recargas simuladas Mock y consultas de libro mayor del propietario deshabilitadas por defecto, en céntimos enteros, idempotentes y con `BillingLedger` único;
4. Validación de tipo MIME/archivo vacío/tamaño en cargas de inferencia, además de identificador de solicitud, versión del modelo, tipo de tarea y latencia total real.

Brechas clave pendientes:

- La autenticación emite únicamente un token de acceso; no existen refresh token, API de renovación ni revocación en el servidor;
- La creación de pipelines solo persiste un `TrainingJob` en estado `queued`; el entrenamiento real sigue requiriendo las capas de ejecución posteriores (Training Agent / ComputeSession / Provider);
- No existe un contrato reutilizable de creación/ejecución de trabajos de prueba (`test-job`), por lo que el cliente móvil no fabrica trabajos de prueba;
- La lista de proyectos devuelve por defecto solo proyectos de nivel raíz, sin una API ligera agregada que devuelva a la vez todos los proyectos legibles;
- Los precios/inventario de SKU, la disponibilidad de proveedores (`readiness`), las vistas previas de carga útil, las comprobaciones previas (`preflight`) o las simulaciones no constituyen prueba de que se hayan creado recursos reales en la nube;
- El servidor soporta Socket.IO, pero no existe un cliente Socket.IO en ArkTS verificado en la cadena de herramientas local de API 24; el MVP utiliza sondeo REST en primer plano cada 5 segundos;
- La eliminación de cuenta ofrece ahora contratos solo para el propietario para solicitar, consultar y revocar; las solicitudes pasan a revisión manual y nunca simulan la eliminación de almacenamiento de objetos o copias de seguridad.

## Límites de ejecución y veracidad

| Capacidad | Estado actual del código | Postura de la interfaz Phone |
|---|---|---|
| Training Agent local | Puede autenticarse, reclamar y ejecutar algunos trabajos de entrenamiento | Espera a la capa de ejecución tras `queued`; el estado en BD no prueba que el entrenamiento haya finalizado |
| AutoDL | Cuenta con canalización histórica de aceptación en vivo | Se puede enviar cuando existe configuración en vivo; la interfaz no afirma por sí sola que haya ocurrido una ejecución real |
| Huawei ModelArts | Cuenta con canalización real de creación/estado/detención/artefactos | El asistente solo selecciona contratos y pone Jobs en cola; el teléfono nunca omite al servidor para llamar directamente al proveedor |
| Aliyun PAI | Solo adaptador; aún sin aceptación con cuenta real | Nunca afirmar un ciclo cerrado real |
| Cuenta de plataforma Mock | Plano de control simulado | Muestra siempre: «Solo saldo de prueba de la plataforma; no representa pagos reales ni fondos retirables.» |
| `/deploy/inference` | Inferencia real de una sola imagen en CPU con ONNX Runtime con alcance de propietario | Salida de detección renderizada por completo; clasificación/segmentación/seguimiento solo reservan campos estructurados |
| FunctionGraph / despliegue parcial en la nube | Solo vista previa / contrato | Nunca se muestra como un servicio real publicado |

La evidencia de código reside principalmente en `backend/app/tasks/training_agent_worker.py`, `backend/app/routers/jobs.py`, `backend/app/routers/compute.py`, `backend/app/services/compute_providers/`, `backend/app/routers/deploy.py` y las pruebas relacionadas.

## API realmente utilizadas por el MVP de Phone

Todos los endpoints excepto el inicio de sesión requieren un Bearer JWT. Toda la autorización se aplica en el servidor mediante comprobaciones de propietario/espacio de trabajo/proyecto/conjunto de datos; el filtrado del lado del cliente nunca es una frontera de autorización.

| Escenario | Método y ruta | Respuesta / restricciones |
|---|---|---|
| Inicio de sesión | `POST /auth/login` | `form-urlencoded`; devuelve token de acceso + usuario; sin refresh token |
| Recuperar usuario | `GET /auth/me` | Usa el token existente; vuelve al inicio de sesión ante 401 |
| Enviar solicitud de eliminación | `POST /auth/me/deletion-requests` | Usuario actual, confirmación secundaria fija; devuelve ID de solicitud y estado `pending`/`processing`; no elimina inmediatamente |
| Consultar solicitud de eliminación | `GET /auth/me/deletion-requests/latest` | Devuelve solo la última solicitud del usuario actual; el cliente muestra el estado |
| Espacios de trabajo | `GET /workspaces/` | Espacios de trabajo, roles y conteos de recursos del usuario actual |
| Proyectos de nivel raíz | `GET /workspaces/{slug}/projects` | Permiso de lectura por proyecto; excluye proyectos dentro de carpetas anidadas |
| Versiones del proyecto | `GET /workspaces/{slug}/projects/{projectSlug}/versions` | Utilizado en detalles del proyecto y en `version_id` del TaskSpec de entrenamiento |
| Conjuntos de datos | `GET /datasets` | Filtrado por permisos del servicio de conjuntos de datos; usado para resumen del proyecto y destinos de recolección de imágenes |
| Explorar imágenes del conjunto de datos | `GET /datasets/{id}/browse?page_size=24` | Devuelve `preview_url` actual y paginación; el servidor valida permiso de lectura |
| Carga de imagen individual | `POST /datasets/{id}/images` | JPEG multiparte; el servidor valida permiso de escritura y crea una tarea de anotación pendiente |
| Modelos del proyecto | `GET /models?project_id={id}` | Los detalles de entrenamiento muestran los modelos; la cámara selecciona únicamente `.onnx` |
| Actividad reciente | `GET /activity/?limit=10` | Resumen de actividad de Job/Copilot |
| Lista de Jobs / por proyecto | `GET /jobs`, `GET /jobs?project_id={id}` | Solo propietario; el cliente filtra la visualización por proyecto/estado |
| Disponibilidad del Training Agent | `GET /jobs/agent/status` | Devuelve únicamente configured/online/runner/last seen; nunca devuelve el secreto del Agent |
| Detalles del Job | `GET /jobs/{id}` | Incluye created/updated/start/finish, progreso, métricas/historial y campos disponibles de proveedor/dispositivo/costo/fallo |
| Registros recientes del Job | `GET /jobs/{id}/logs?limit=30` | Cola acotada solo para propietario; el Agent persiste las últimas 100 entradas |
| Resultado del Job | `GET /jobs/{id}/result` | Métricas finales, artefactos, modelos de salida y preparación para despliegue |
| Checkpoints | `GET /jobs/{id}/checkpoints` | Metadatos de checkpoints en OBS o locales |
| Control fijo de Job | `POST /jobs/{id}/control` | `action` restringido a `pause`/`resume`/`retry`/`cancel`; transiciones inválidas devuelven 409; `control_plane_only=true` |
| Detención de Job en la nube | `POST /jobs/{id}/stop` | Solo para nube + ID de Job remoto; el resultado real depende de la notificación del proveedor |
| Plantillas de tareas | `GET /task-templates` | Única fuente soportada de combinaciones tarea/modelo/formato de conjunto de datos en el asistente |
| Validación de TaskSpec | `POST /task-specs/validate` | Validación estricta con Pydantic y advertencias; no ejecuta entrenamiento |
| Vista previa de pipeline | `POST /pipelines/preview` | Devuelve solo plan/pasos del plano de control; no crea recursos |
| Job en cola idempotente | `POST /pipelines/jobs` + `Idempotency-Key` | Crea `TrainingJob` en estado `queued`; misma clave + mismos parámetros repite la respuesta, misma clave + parámetros distintos devuelve 409 |
| SKU | `GET /compute/skus` | Incluye `mock_price`, notas, `available_count`; la procedencia debe mostrarse en la UI |
| Disponibilidad de proveedores en la nube | `GET /compute/providers/status` | Devuelve modo simulation/live y nombres de configuración presentes/faltantes por proveedor; nunca devuelve valores secretos |
| Cuenta Mock | `GET /compute/account` | `balance`/`frozen`/`available` en céntimos, `mock=true` |
| Cotización de entrenamiento | `POST /compute/quote` | Estimación de referencia de solo lectura y verificación de cuenta; no crea un `ComputeSession` |
| Recarga Mock | `POST /compute/account/mock-grant` | Céntimos enteros, acotado, propietario + clave de idempotencia, ID de libro mayor, deshabilitado por defecto |
| Libro mayor Mock | `GET /compute/account/ledger?limit=30` | Solo propietario; devuelve ID de libro mayor, saldo anterior/posterior, marca de tiempo e indicador Mock |
| Inferencia real de imagen individual | `POST /deploy/inference?model_id=...` | JPEG multiparte; verificación de propietario; ONNX Runtime real; máximo 20 MB |

## Ajustes de compatibilidad en el backend

| Cambio | Estrategia de seguridad / compatibilidad | Puntos de prueba |
|---|---|---|
| `created_at`, `metric_history` y `recent_logs` de Job | Solo campos aditivos en respuestas/JSON acotado; no se eliminan campos heredados | Compatibilidad de lista/detalle heredados, últimas 100 métricas/registros |
| `POST /jobs/{id}/control` | Verificación de propietario por JWT, tabla fija de acciones/transiciones en el servidor, 409 en estado inválido | Auth/propietario, pause/resume/retry/cancel, transiciones inválidas |
| `GET /jobs/{id}/logs` | Verificación de propietario por JWT, límite acotado, solo cola final (`tail`) | Denegación entre usuarios, límite/cola |
| Idempotencia de pipelines | Valida clave segura, asigna usuario + clave a un ID de Job determinista, vincula huella al TaskSpec y captura conflictos de unicidad concurrentes | Repetición del mismo Job, 409 por conflicto de parámetros, 422 por clave inválida |
| Recarga / libro mayor Mock | Indicador `false` por defecto, usuario JWT actual, céntimos enteros acotados, ID de libro mayor determinista, manejo de unicidad/concurrencia en BD | Éxito/repetición/conflicto de monto distinto/auth/interruptor |
| `/deploy/inference` | Conserva `predictions`/`image`/`runtime`/`latency`/`output_shape`/`model_id` heredados, solo campos aditivos; nunca fabrica latencias de pre/posprocesamiento | Propietario, campos heredados, MIME, archivo vacío, límite de tamaño |
| Solicitudes de eliminación de cuenta | Solo propietario, confirmación fija, reutilización idempotente de solicitudes pendientes; eliminación inmediata deshabilitada por defecto | Auth, confirmación, crear/consultar/reutilizar/revocar, compuerta peligrosa de DELETE |

Consulte `docs/mobile-testing.md` para ver los resultados de regresión de la rama actual; las cifras históricas de referencia no deben sustituir la verificación de la rama de publicación actual.

## Hallazgos de auditoría de Socket.IO

- Punto de entrada ASGI: `app.main:asgi_app`, ruta `/socket.io`.
- Autenticación de conexión: `{ token: accessToken }`; se une a la sala `user:{userId}` al tener éxito.
- La carga útil de `job_subscribe`/`job_unsubscribe` es `{ job_id }`, con verificación de propietario en el servidor.
- Los eventos de tareas del servidor incluyen `job:metrics`, `job:log` y `activity:updated`.

Un cliente WebSocket simple no puede reemplazar directamente a Socket.IO. El MVP actual mantiene sondeo REST, lo detiene en segundo plano y resincroniza de inmediato al volver a primer plano.
