# Arquitectura del MVP móvil de HarmonyOS

[English](../../../mobile-architecture.md) · [简体中文](../../zh-CN/docs/mobile-architecture.md) · [繁體中文](../../zh-TW/docs/mobile-architecture.md) · [日本語](../../ja/docs/mobile-architecture.md) · [Français](../../fr/docs/mobile-architecture.md) · **Español**

> Plataforma objetivo: HarmonyOS Phone
> Cadena de herramientas: DevEco Studio 6.1, HarmonyOS 6.1.1 / API 24, OHPM 6.1.2.285, Hvigor 6.24.4
> Proyecto: repositorio independiente `Ascend-Computing-Visual-Platform/WAVE-app`

## Alcance del producto

La primera versión es una consola móvil y cliente de inferencia en la nube con cámara para WAVE-cloud, que abarca:

- Inicio de sesión con cuenta real de WAVE, recuperación del token de acceso en Asset Store y regreso al inicio de sesión ante 401;
- Cuatro pestañas inferiores: Inicio, Proyectos, Tareas y Yo;
- Resúmenes de espacios de trabajo, proyectos de nivel raíz, conjuntos de datos, versiones de proyecto, modelos, actividad, Jobs y cuentas Mock;
- Selector de imágenes del sistema, redimensionamiento JPEG acotado, cargas a conjuntos de datos con permiso de escritura y exploración de imágenes recientes;
- Filtrado y detalles de Jobs: progreso, métricas actuales/históricas, gráfica de pérdida (`loss`), registros recientes, marcas de tiempo, límites de proveedor/dispositivo/costo, información de fallos, resultados, artefactos y checkpoints;
- Asistente de entrenamiento de 6 pasos para pantalla pequeña: restricciones reales de plantillas del servidor, validate, quote, preview y creación idempotente de Jobs en estado `queued`;
- Recargas Mock deshabilitadas por defecto, en céntimos enteros, idempotentes y auditables;
- Vista previa trasera con Camera Kit, captura de fotogramas JPEG comprimidos, contrapresión de una sola solicitud en vuelo, limitación por congestión, inferencia con ONNX Runtime con alcance de propietario y superposición de cuadros delimitadores;
- Resúmenes acotados sin conexión, deshabilitación de acciones de escritura sin conexión, resincronización al reconectar, recursos para modo oscuro y manejo de áreas seguras.

Fuera del alcance del MVP: carpetas recursivas de proyectos, cargas masivas de datos/modelos, Workflow Canvas, anotación, pagos reales, transmisión de video, inferencia sin conexión en el dispositivo y visualizaciones completas de clasificación/segmentación/seguimiento. La recolección de imágenes individuales para conjuntos de datos sí está incluida en el MVP. Dado que el backend carece de un contrato auditable para crear trabajos de prueba (`test-job`), «Iniciar prueba» está deshabilitado explícitamente.

## Arquitectura de información

```text
Navigation
├── Inicio de sesión: dirección del servidor dev, usuario/contraseña, recuperación de sesión
└── Pestañas autenticadas
    ├── Inicio: espacio de trabajo, resumen de estado, accesos rápidos a entrenamiento/cámara/recolección de imágenes, Jobs que requieren atención, actividad
    ├── Proyectos: lista → detalle del proyecto → versiones/conjuntos de datos/modelos/Jobs/recolección de imágenes
    │                       ├── Asistente de entrenamiento de 6 pasos
    │                       └── Inferencia en la nube con cámara
    ├── Tareas: filtros por proyecto/estado → detalle/control/resultados/registros del Job
    └── Yo: cuenta, espacio de trabajo, libro mayor Mock/SKU/cotización/movimientos, red/privacidad/compilación, cerrar sesión
```

`Navigation`/`NavPathStack` gestiona los destinos de detalle y flujos de trabajo, mientras que `Tabs` ancla los cuatro puntos de entrada principales.

## Capas

```mermaid
flowchart TD
  UI["ArkUI Index / InferencePanel / DatasetCollectorPanel"]
  Domain["Servicios Auth / Console / JobCreation / Inference / DatasetCollection"]
  HTTP["ApiClient tipado: Bearer, envoltura, tiempo de espera, cancelación, política HTTPS"]
  Cache["SummaryCache: resúmenes depurados en Preferences"]
  Vault["TokenVault: Asset Store"]
  Camera["CameraFrameController + FrameCompressor"]
  Mapper["Transformación pura OverlayMapper"]
  API["WAVE-cloud /api/v1"]

  UI --> Domain --> HTTP --> API
  UI --> Cache
  UI --> Vault
  UI --> Camera --> Domain
  Domain --> Mapper --> UI
```

- `config/`: valores predeterminados centralizados de la API de desarrollo; las páginas nunca codifican de forma fija URLs concretas de servicios.
- `entryability/`: `UIAbility` bajo el modelo Stage.
- `pages/`: Navigation raíz, inicio de sesión, cuatro pestañas y destinos de proyecto/Job/asistente de entrenamiento.
- `components/`: módulos verticales para inferencia en la nube con cámara y recolección de imágenes de conjuntos de datos.
- `models/`: interfaces ArkTS explícitas; cero uso de `any`/`unknown` en el código fuente.
- `services/`: orquestación de API de negocio; las páginas nunca instancian `HttpRequest`.
- `security/`: ciclo de vida del token de acceso en Asset Store.
- `state/`: sesión en memoria y caché de resúmenes depurados.
- `camera/`: permisos en tiempo de ejecución, Preview/PhotoOutput trasero, recompresión JPEG acotada y liberación de recursos.
- `inference/`: funciones puras para el mapeo de recorte/escala/rotación/espejo/contain/cover de cuadros delimitadores de detección.

Este proyecto no contiene ninguna implementación en Android, Kotlin, Java ni Compose.

## Red, sesiones y modo sin conexión

- El inicio de sesión utiliza `form-urlencoded`, las llamadas de negocio inyectan tokens Bearer de forma centralizada y las cargas de inferencia/conjuntos de datos usan JPEG multiparte de Network Kit.
- `ApiClient` gestiona de manera uniforme los códigos de estado HTTP, las envolturas `ok/error/detail`, 401/403, 402, 404, 409, 422, tiempos de espera de conexión/lectura y cancelaciones.
- Cada solicitud de Network Kit define tiempos de espera de conexión/lectura; ocultar o destruir una página invoca `cancelAll`. Las compilaciones que no sean DEBUG permiten únicamente HTTPS.
- El servidor no emite refresh tokens. Un 401 real limpia Asset Store y el estado de sesión en memoria y regresa al inicio de sesión; el cliente nunca simula una renovación.
- Las contraseñas se borran tras iniciar sesión; los tokens de acceso residen únicamente en Asset Store y en memoria. Los mensajes de error nunca exponen tokens, contraseñas, credenciales de proveedores ni fotogramas sin procesar.
- Tras una sincronización exitosa, `SummaryCache` guarda resúmenes depurados de usuario/espacio de trabajo/proyecto/Job. Cuando el backend no es accesible, se muestran las marcas de tiempo de la caché, se deshabilitan las acciones de escritura y el reintento manual restablece la conectividad.
- Los Jobs se sincronizan de inmediato en primer plano y utilizan sondeo cada 5 segundos con una sola solicitud activa; el sondeo se detiene en segundo plano. Los WebSockets simples nunca se presentan falsamente como Socket.IO.

## Límites de entrenamiento y facturación

El asistente de 6 pasos utiliza únicamente combinaciones de plantilla de tarea/modelo/formato de conjunto de datos devueltas por el servidor para elegir un proyecto real, un conjunto de datos, una versión de proyecto y un modelo soportado; los checkpoints opcionales solo listan nombres de archivo presentes en la lista blanca del backend. A continuación, el usuario configura `epochs`/`batch`/`imgsz`/`optimizer`/`lr`/`workers` y selecciona un contrato de GPU Agent local, Docker local o ModelArts.

`/task-specs/validate`, `/compute/quote` y `/pipelines/preview` son todas llamadas reales de solo lectura del plano de control. Al confirmar, se invoca `/pipelines/jobs` con una `Idempotency-Key` estable con alcance de usuario: repetir la solicitud devuelve el mismo Job, mientras que parámetros en conflicto devuelven 409. El estado devuelto es `queued`; el teléfono nunca crea automáticamente un `ComputeSession` ni afirma que el entrenamiento haya comenzado.

La recarga Mock acepta únicamente céntimos enteros acotados, verifica al usuario actual, admite detección idempotente de repeticiones/conflictos, genera un identificador de libro mayor determinista y está protegida por un interruptor del servidor deshabilitado por defecto. La interfaz muestra siempre: «Solo saldo de prueba de la plataforma; no representa pagos reales ni fondos retirables.»

## Inferencia en la nube con cámara

```text
El usuario selecciona el proyecto / modelo ONNX dentro del proyecto
  → Aviso de uso y concesión en tiempo de ejecución del permiso CAMERA
  → Vista previa trasera + PhotoOutput JPEG
  → Redimensionamiento con Image Kit (lado máximo ≤ 640) / recodificación calidad 72
  → Planificador 5/2/1/0.5 FPS, carga única en vuelo, limitación por congestión RTT
  → JWT POST /api/v1/deploy/inference
  → ONNX Runtime CPU con alcance de propietario (owner-scoped)
  → Respuesta estructurada de solicitud/modelo/tarea/imagen/predicción/latencia
  → Mapeo de coordenadas de bbox de detección y superposición en ArkUI
```

El cliente muestra el RTT del cliente, la latencia total del servidor, la latencia de ONNX, los FPS efectivos, los conteos de fotogramas cargados/omitidos, los bytes JPEG y las dimensiones. Se omiten nuevos fotogramas mientras haya una solicitud anterior en vuelo. Detener la inferencia, ocultar la página, destruir la Surface o sufrir una interrupción de cámara del sistema detiene la planificación, cancela las solicitudes de red y libera los recursos de sesión/salida/entrada. Los fotogramas sin procesar nunca se guardan en disco.

`OverlayMapper` es una función pura sin dependencias de UI ni de Cámara que gestiona recorte centrado, cover/contain, rotaciones 0/90/180/270, espejo horizontal y acotación (`clamping`). La cámara trasera usa actualmente rotación 0 y espejo desactivado; la orientación del sensor en dispositivos físicos y el comportamiento de Surface aún requieren verificación en vivo.

## Permisos y privacidad

Solo se declaran `ohos.permission.INTERNET`, `ohos.permission.GET_NETWORK_INFO` y `ohos.permission.CAMERA`. La pantalla de cámara explica primero el uso de la carga y espera a que el usuario active la autorización del sistema; si se deniega, ofrece reintentar y una guía hacia los ajustes del sistema sin bloquear otras pantallas.

El cliente móvil nunca accede directamente a bases de datos, credenciales OBS AK/SK, tokens de proveedores, claves API de servicios en línea ni claves privadas de firma. Las acciones remotas de alto riesgo, como la detención remota, siguen restringidas por la autorización del servidor, esquemas fijos y confirmación secundaria en el cliente.
