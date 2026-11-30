# CHANGELOG

Todos los cambios relevantes del proyecto se registran aquí.

## [Sin publicar] – Hacia la Versión 2.0 (base administrada y optimizada)

### Agregado
- **Objetos programables** (`05_ObjetosProgramables`): función `fn_EstadoStock`, vista
  `vw_HistorialVehiculo`, procedimientos `sp_HistorialVehiculo` (consulta parametrizada) y
  `sp_CambiarEstadoOrden` (modificación con validaciones), triggers `trg_OrdenRepuesto_Stock`
  (regla de negocio) y `trg_OrdenTrabajo_Auditoria` (auditoría), tabla de soporte `AuditoriaOrden`.
  Pruebas con una y varias filas y evidencias en `evidencias/`.
- **Seguridad** (`02_Seguridad`): logins, usuarios, roles y permisos de mínimo privilegio, con
  pruebas de operación permitida y denegada.
- **Respaldo y recuperación** (`03_Respaldo`): respaldo completo verificado, simulación de pérdida
  de datos y restauración sobre una copia de prueba.
- **Optimización** (`08_Optimizacion`): caso de índice `IX_OrdenServicio_Orden` con medición
  antes y después en un escenario de volumen realista.

### Pendiente
- Interoperabilidad, automatización (Job y Database Mail), monitoreo, concurrencia y Extended Events.
- Documentación del catálogo del sistema y diccionario de datos.
- Comparación formal Versión 1.0 vs. Versión 2.0.

## [1.0] – Base de datos funcional
- Análisis de requerimientos y diseño (`09_Documentacion/Reto_de_Diseno.md`).
- Creación de la base de datos `TallerAutomotriz` con 10 tablas, PK, FK, NOT NULL, CHECK y UNIQUE.
- Índices adicionales para consultas por cliente, estado, fecha y vehículo.
- Carga de datos de prueba generados por script (`02_CargaDatos.sql`, 2,867 registros).
- Respaldo de referencia `TallerAutomotriz_v1.0.bak`.
