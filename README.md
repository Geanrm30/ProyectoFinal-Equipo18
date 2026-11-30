# Proyecto Final – Administración y Gestión de Bases de Datos

**Equipo 18 – Gestión de Servicios Automotrices**
Universidad Americana (UAM) – SQL Server

## Integrantes

| Integrante | Áreas principales |
|---|---|
| Integrante A: Geanfranco Rodriguez Mendieta | Base de datos, objetos programables, optimización, documentación |
| Integrante B: Anthony Sying Gonzalez Chow | Seguridad, respaldo, interoperabilidad, automatización, monitoreo |

## Descripción del negocio

Empresa dedicada al mantenimiento preventivo y correctivo de vehículos. Administra clientes,
vehículos, técnicos, citas, órdenes de trabajo, servicios realizados y repuestos utilizados,
y conserva el historial completo de reparaciones.

## Versiones

| Versión | Estado | Contenido |
|---|---|---|
| **1.0** (tag `v1.0`) | Base de datos funcional | 10 tablas del modelo, PK, FK, NOT NULL, CHECK, UNIQUE, índices y 2,867 registros de prueba. |
| **2.0** | Base de datos administrada y optimizada | Seguridad, respaldo, interoperabilidad, objetos programables, automatización, monitoreo, concurrencia, Extended Events y optimización. |

La comparación detallada está en [`09_Documentacion/Comparacion_Version_1.0_vs_2.0.md`](09_Documentacion/Comparacion_Version_1.0_vs_2.0.md)
y los cambios en [`CHANGELOG.md`](CHANGELOG.md).

Además de las 10 tablas del modelo, la base incluye la tabla de soporte `AuditoriaOrden`,
que recibe el historial que genera el trigger de auditoría.

## Estructura del repositorio

```
ProyectoFinal/
├── 01_Database/               Creación y carga de la base de datos (versión 1.0)
├── 02_Seguridad/              Logins, usuarios, roles y permisos de mínimo privilegio
├── 03_Respaldo/               Respaldo, simulación de pérdida y restauración
├── 04_Interoperabilidad/      Linked server, autenticación, conectividad y sinónimo
├── 05_ObjetosProgramables/    Función, vista, procedimientos y triggers
├── 06_Automatizacion/         SQL Server Agent: Job, Steps, Schedule y Database Mail
├── 07_Monitoreo/              Línea base, concurrencia y Extended Events
├── 08_Optimizacion/           Caso de optimización (antes / después)
├── 09_Documentacion/          Reto de diseño, catálogo del sistema, diccionario y comparación 1.0 vs 2.0
├── README.md
└── CHANGELOG.md
```

Cada carpeta tiene sus scripts numerados en orden de ejecución y una subcarpeta `evidencias/` con las
capturas de SSMS. Las carpetas `02_Seguridad`, `03_Respaldo`, `04_Interoperabilidad`, `06_Automatizacion`
y `07_Monitoreo` incluyen un README con los pasos y los resultados de las pruebas.

## Requisitos

- SQL Server con SSMS y SQL Server Agent en ejecución.
- Docker Desktop (modo contenedores Linux) para dos servicios de laboratorio: la instancia remota de
  interoperabilidad y Mailpit, el servidor SMTP que recibe los avisos de Database Mail.

## Cómo reproducir el proyecto

Ejecutar los scripts en SSMS en este orden. Los detalles y las pruebas de cada área están en el README
de su carpeta.

1. `01_Database/01_CrearBaseDatos.sql` y `02_CargaDatos.sql`: versión 1.0.
2. `05_ObjetosProgramables/01` a `09`: tabla de auditoría, función, vista, procedimientos y triggers.
   Los permisos de seguridad dependen de estos objetos, por eso van antes.
3. `02_Seguridad/01` a `04`: logins, usuarios, roles, permisos y pruebas. Las claves de los logins se
   suministran por parámetros de sesión, no están en los scripts.
4. `03_Respaldo/01` a `04`: respaldo, pérdida controlada, restauración y verificación sobre una copia.
5. `04_Interoperabilidad/01` a `05`: instancia remota en Docker, autenticación, linked server,
   sinónimo y pruebas de conectividad.
6. `06_Automatizacion/01` a `06`: Job de mantenimiento, programación, Database Mail y pruebas.
7. `07_Monitoreo/01` a `08`: línea base, bloqueos entre dos sesiones y Extended Events. La línea base
   se mide antes de aplicar la optimización.
8. `08_Optimizacion/01` a `05`: medición antes, índice, medición después y aplicación en la base real.
9. `09_Documentacion/01_Catalogo_Sistema.sql`: consultas al catálogo del sistema.

## Resumen de la solución

- **Seguridad:** `login_consulta` y `login_operacion`, con roles diferenciados. `rol_operacion` no escribe
  directamente en `OrdenTrabajo`: registra órdenes con `sp_RegistrarOrden` y cambia estados con
  `sp_CambiarEstadoOrden`, que validan el flujo operativo.
- **Respaldo:** respaldo completo con `CHECKSUM`, simulación de pérdida en una copia y restauración
  verificada por contenido.
- **Interoperabilidad:** linked server `TALLER_REMOTO` con autenticación dedicada y el sinónimo
  `dbo.ProveedoresExternos`. El sinónimo permite que el código de la base use un nombre local; si cambia
  el servidor o la base remota, solo se recrea el sinónimo y no se modifican las consultas.
- **Objetos programables:** `fn_EstadoStock`, `vw_HistorialVehiculo`, `sp_HistorialVehiculo`,
  `sp_CambiarEstadoOrden`, `sp_RegistrarOrden`, `trg_OrdenRepuesto_Stock` y `trg_OrdenTrabajo_Auditoria`,
  probados con una y con varias filas.
- **Automatización:** Job `TallerAutomotriz_MantenimientoNocturno` de tres pasos (respaldo verificado,
  mantenimiento de índices y reporte de stock mínimo), programado a las 03:00, con aviso por Database Mail.
- **Monitoreo y concurrencia:** línea base, bloqueo UPDATE contra UPDATE identificado con DMV y sesión
  de Extended Events.
- **Optimización:** índice `IX_OrdenServicio_Orden`; las lecturas lógicas bajaron de 1,944 a 33.
