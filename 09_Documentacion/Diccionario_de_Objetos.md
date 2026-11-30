# Diccionario de objetos - TallerAutomotriz

Equipo 18 - Gestión de Servicios Automotrices. Base de datos `TallerAutomotriz` (SQL Server).

Este documento describe cada objeto de la base de datos. Los scripts de creación están en `01_Database` y `05_ObjetosProgramables`. El script `09_Documentacion/01_Catalogo_Sistema.sql` obtiene la misma información directamente del catálogo del sistema, y sus capturas están en `09_Documentacion/evidencias`.

## 1. Resumen

| Tipo | Cantidad | Objetos |
|---|---|---|
| Tablas del modelo | 10 | Cliente, Vehiculo, Tecnico, TecnicoEspecialidad, Cita, OrdenTrabajo, Servicio, OrdenServicio, Repuesto, OrdenRepuesto |
| Tabla de soporte | 1 | AuditoriaOrden (la llena el trigger de auditoría) |
| Vista | 1 | vw_HistorialVehiculo |
| Función | 1 | fn_EstadoStock |
| Procedimientos | 2 | sp_HistorialVehiculo, sp_CambiarEstadoOrden |
| Triggers | 2 | trg_OrdenRepuesto_Stock, trg_OrdenTrabajo_Auditoria |

## 2. Relaciones entre tablas

| Tabla hija | Llave foránea | Tabla padre | Cardinalidad |
|---|---|---|---|
| Vehiculo | IdCliente | Cliente | Un cliente tiene muchos vehículos |
| TecnicoEspecialidad | IdTecnico | Tecnico | Un técnico tiene muchas especialidades |
| Cita | IdVehiculo | Vehiculo | Un vehículo tiene muchas citas |
| OrdenTrabajo | IdVehiculo | Vehiculo | Un vehículo tiene muchas órdenes |
| OrdenTrabajo | IdCita | Cita | Una cita genera como máximo una orden (opcional) |
| OrdenServicio | IdOrden | OrdenTrabajo | Una orden tiene muchos servicios |
| OrdenServicio | IdServicio | Servicio | Un servicio aparece en muchas órdenes |
| OrdenServicio | IdTecnico | Tecnico | Un técnico realiza muchos servicios |
| OrdenRepuesto | IdOrden | OrdenTrabajo | Una orden consume muchos repuestos |
| OrdenRepuesto | IdRepuesto | Repuesto | Un repuesto se consume en muchas órdenes |

`OrdenServicio` y `OrdenRepuesto` resuelven las relaciones muchos a muchos entre órdenes, servicios y repuestos. `AuditoriaOrden` no tiene llave foránea hacia `OrdenTrabajo` a propósito: la auditoría debe conservar el rastro aunque una orden llegara a eliminarse.

## 3. Tablas

### Cliente
Personas dueñas de los vehículos.

| Columna | Tipo | Nulo | Restricciones | Descripción |
|---|---|---|---|---|
| IdCliente | INT IDENTITY | No | PK | Identificador del cliente |
| Nombre | NVARCHAR(60) | No | | Nombres |
| Apellido | NVARCHAR(60) | No | | Apellidos |
| Cedula | VARCHAR(16) | No | UNIQUE | Cédula; no se repite |
| Telefono | VARCHAR(20) | No | | Teléfono de contacto |
| Email | NVARCHAR(100) | Sí | | Correo, opcional |
| FechaRegistro | DATE | No | DEFAULT fecha actual | Fecha de alta |

### Vehiculo
Vehículos de los clientes.

| Columna | Tipo | Nulo | Restricciones | Descripción |
|---|---|---|---|---|
| IdVehiculo | INT IDENTITY | No | PK | Identificador del vehículo |
| IdCliente | INT | No | FK a Cliente | Dueño |
| Placa | VARCHAR(10) | No | UNIQUE | Placa |
| VIN | VARCHAR(17) | No | UNIQUE | Número de chasis |
| Marca | NVARCHAR(40) | No | | Marca |
| Modelo | NVARCHAR(40) | No | | Modelo |
| Anio | SMALLINT | No | CHECK entre 1980 y 2100 | Año |
| Kilometraje | INT | No | DEFAULT 0, CHECK >= 0 | Kilometraje actual |

### Tecnico
Personal que realiza los servicios.

| Columna | Tipo | Nulo | Restricciones | Descripción |
|---|---|---|---|---|
| IdTecnico | INT IDENTITY | No | PK | Identificador del técnico |
| Nombre | NVARCHAR(100) | No | | Nombre completo |
| Cedula | VARCHAR(16) | No | UNIQUE | Cédula |
| Activo | BIT | No | DEFAULT 1 | 1 si está activo |

### TecnicoEspecialidad
Especialidades de cada técnico.

| Columna | Tipo | Nulo | Restricciones | Descripción |
|---|---|---|---|---|
| IdTecnico | INT | No | PK compuesta, FK a Tecnico | Técnico |
| Especialidad | VARCHAR(30) | No | PK compuesta, CHECK de lista | Motor, Frenos, Suspension, Electricidad, Transmision, AireAcondicionado, Diagnostico |

### Cita
Citas programadas por vehículo.

| Columna | Tipo | Nulo | Restricciones | Descripción |
|---|---|---|---|---|
| IdCita | INT IDENTITY | No | PK | Identificador de la cita |
| IdVehiculo | INT | No | FK a Vehiculo | Vehículo citado |
| FechaHora | DATETIME2(0) | No | | Fecha y hora |
| Motivo | NVARCHAR(200) | No | | Motivo de la visita |
| Estado | VARCHAR(15) | No | DEFAULT 'Programada', CHECK | Programada, Atendida o Cancelada |

### OrdenTrabajo
Orden de trabajo de un vehículo; puede nacer de una cita.

| Columna | Tipo | Nulo | Restricciones | Descripción |
|---|---|---|---|---|
| IdOrden | INT IDENTITY | No | PK | Identificador de la orden |
| IdCita | INT | Sí | FK a Cita, índice único filtrado | Cita de origen, opcional |
| IdVehiculo | INT | No | FK a Vehiculo | Vehículo atendido |
| FechaIngreso | DATETIME2(0) | No | DEFAULT fecha y hora actual | Ingreso al taller |
| FechaSalida | DATETIME2(0) | Sí | CHECK >= FechaIngreso | Salida; se llena al finalizar |
| Estado | VARCHAR(20) | No | DEFAULT 'Recibida', CHECK | Recibida, EnDiagnostico, EnReparacion, EsperandoRepuesto, Finalizada, Entregada, Cancelada |
| Total | DECIMAL(12,2) | No | DEFAULT 0, CHECK >= 0 | Total de la orden |

### Servicio
Catálogo de servicios.

| Columna | Tipo | Nulo | Restricciones | Descripción |
|---|---|---|---|---|
| IdServicio | INT IDENTITY | No | PK | Identificador del servicio |
| Nombre | NVARCHAR(80) | No | UNIQUE | Nombre del servicio |
| Tipo | VARCHAR(12) | No | CHECK | Preventivo o Correctivo |
| PrecioBase | DECIMAL(10,2) | No | CHECK >= 0 | Precio de referencia |

### OrdenServicio
Servicios realizados en una orden y el técnico que los hizo.

| Columna | Tipo | Nulo | Restricciones | Descripción |
|---|---|---|---|---|
| IdOrdenServicio | INT IDENTITY | No | PK | Identificador de la línea |
| IdOrden | INT | No | FK a OrdenTrabajo | Orden |
| IdServicio | INT | No | FK a Servicio | Servicio realizado |
| IdTecnico | INT | No | FK a Tecnico | Técnico responsable |
| Precio | DECIMAL(10,2) | No | CHECK >= 0 | Precio cobrado |
| Horas | DECIMAL(5,2) | No | DEFAULT 1, CHECK > 0 | Horas trabajadas |

### Repuesto
Inventario de repuestos.

| Columna | Tipo | Nulo | Restricciones | Descripción |
|---|---|---|---|---|
| IdRepuesto | INT IDENTITY | No | PK | Identificador del repuesto |
| Codigo | VARCHAR(20) | No | UNIQUE | Código |
| Nombre | NVARCHAR(80) | No | | Nombre |
| Existencia | INT | No | CHECK >= 0 | Unidades disponibles |
| StockMinimo | INT | No | DEFAULT 5, CHECK >= 0 | Umbral de reposición |
| PrecioUnitario | DECIMAL(10,2) | No | CHECK >= 0 | Precio de venta |

### OrdenRepuesto
Repuestos consumidos por una orden.

| Columna | Tipo | Nulo | Restricciones | Descripción |
|---|---|---|---|---|
| IdOrden | INT | No | PK compuesta, FK a OrdenTrabajo | Orden |
| IdRepuesto | INT | No | PK compuesta, FK a Repuesto | Repuesto |
| Cantidad | INT | No | CHECK > 0 | Unidades usadas |
| PrecioUnitario | DECIMAL(10,2) | No | CHECK >= 0 | Precio al momento de usarlo |

### AuditoriaOrden (soporte)
Historial de cambios sobre `OrdenTrabajo`. La llena `trg_OrdenTrabajo_Auditoria`; nadie la escribe a mano.

| Columna | Tipo | Nulo | Restricciones | Descripción |
|---|---|---|---|---|
| IdAuditoria | INT IDENTITY | No | PK | Identificador del registro |
| IdOrden | INT | No | | Orden afectada |
| Accion | VARCHAR(10) | No | CHECK | INSERT, UPDATE o DELETE |
| EstadoAnterior | VARCHAR(20) | Sí | | Estado antes del cambio |
| EstadoNuevo | VARCHAR(20) | Sí | | Estado después del cambio |
| TotalAnterior | DECIMAL(12,2) | Sí | | Total antes del cambio |
| TotalNuevo | DECIMAL(12,2) | Sí | | Total después del cambio |
| Usuario | SYSNAME | No | DEFAULT SUSER_SNAME() | Quien hizo el cambio |
| Fecha | DATETIME2(0) | No | DEFAULT fecha y hora actual | Cuándo ocurrió |

## 4. Índices adicionales

Además de las llaves primarias y las restricciones únicas.

| Índice | Tabla | Columnas | Para qué sirve |
|---|---|---|---|
| IX_Cliente_Apellido_Nombre | Cliente | Apellido, Nombre | Búsqueda de clientes por nombre |
| IX_Orden_Estado_FechaIngreso | OrdenTrabajo | Estado, FechaIngreso | Consultas por estado y fecha |
| IX_Orden_Vehiculo | OrdenTrabajo | IdVehiculo; incluye Estado, FechaIngreso, Total | Historial de un vehículo |
| UX_Orden_Cita | OrdenTrabajo | IdCita, único filtrado donde IdCita no es nulo | Una cita genera como máximo una orden |
| IX_Cita_FechaHora | Cita | FechaHora | Citas por fecha |
| IX_AuditoriaOrden_Orden_Fecha | AuditoriaOrden | IdOrden, Fecha | Consultar el rastro de una orden |
| IX_OrdenServicio_Orden (versión 2.0) | OrdenServicio | IdOrden; incluye IdServicio, IdTecnico, Precio, Horas | Evita recorrer toda la tabla al buscar por orden; baja las lecturas lógicas de 1,944 a 33 en la prueba con volumen |

La búsqueda por placa ya está cubierta por `UQ_Vehiculo_Placa`.

## 5. Vista

### vw_HistorialVehiculo
Historial de servicios por vehículo: une vehículo, cliente, órdenes, servicios y técnico (con LEFT JOIN, para no perder órdenes sin servicios). Es la fuente de `sp_HistorialVehiculo`. Se creó con `SCHEMABINDING`.

## 6. Función

### fn_EstadoStock(@Existencia INT, @StockMinimo INT) RETURNS VARCHAR(10)
Clasifica el inventario de un repuesto:

| Condición | Resultado |
|---|---|
| Existencia <= 0 | Agotado |
| Existencia < StockMinimo | Bajo |
| Otro caso | Optimo |
| Algún parámetro es NULL | NULL |

## 7. Procedimientos almacenados

### sp_HistorialVehiculo(@Placa VARCHAR(10), @Desde DATE = NULL, @Hasta DATE = NULL)
Devuelve el historial de un vehículo, con filtro opcional por rango de fechas.

| Error | Causa |
|---|---|
| 50010 | No se indicó la placa |
| 50011 | La fecha inicial es mayor que la final |
| 50012 | La placa no está registrada |

### sp_CambiarEstadoOrden(@IdOrden INT, @NuevoEstado VARCHAR(20))
Cambia el estado de una orden validando que la transición sea permitida. Al pasar a Finalizada llena `FechaSalida`. Si ya hay una transacción abierta, usa un punto de guardado para no deshacer el trabajo externo.

| Error | Causa |
|---|---|
| 50020 | Identificador de orden no válido |
| 50021 | El estado indicado no existe |
| 50022 | La orden no existe |
| 50023 | La orden ya está en ese estado |
| 50024 | Transición de estado no permitida |

## 8. Triggers

### trg_OrdenRepuesto_Stock (en OrdenRepuesto, AFTER INSERT, UPDATE, DELETE)
Mantiene `Repuesto.Existencia` al insertar, modificar o eliminar consumos. Calcula el cambio neto por repuesto en conjunto (sin cursores) y, si la existencia quedaría negativa, deshace la operación con el error 50030.

### trg_OrdenTrabajo_Auditoria (en OrdenTrabajo, AFTER INSERT, UPDATE, DELETE)
Registra en `AuditoriaOrden` el estado y el total anterior y nuevo, el usuario y la fecha de cada cambio. Procesa todas las filas afectadas en una sola instrucción.

## 9. Convenciones

- Tablas en singular y en PascalCase; llaves primarias `Id<Tabla>`.
- Restricciones con prefijo: `PK_`, `FK_`, `UQ_`, `CK_`, `DF_`; índices con `IX_` y `UX_`.
- Procedimientos `sp_`, funciones `fn_`, vistas `vw_`, triggers `trg_`.
- Errores personalizados con `THROW`: 50010-50012, 50020-50024 y 50030.
