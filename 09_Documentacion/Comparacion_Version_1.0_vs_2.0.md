# Comparación Versión 1.0 vs. Versión 2.0

- **Versión 1.0 – Base de datos funcional** (tag `v1.0`): `TallerAutomotriz` creada y poblada.
- **Versión 2.0 – Base de datos administrada y optimizada**: la misma base con las mejoras de administración.

## Resumen por área

| Área | Versión 1.0 | Versión 2.0 |
|---|---|---|
| Seguridad | Estado inicial, sin roles propios | 2 logins, 2 usuarios, 2 roles, mínimo privilegio |
| Integridad de negocio | Reglas solo con restricciones | Procedimientos con validaciones y triggers de regla y auditoría |
| Respaldo | Respaldo de referencia de la versión inicial | Estrategia con `CHECKSUM`, simulación de pérdida y restauración verificada |
| Interoperabilidad | Solo datos locales | Linked server, autenticación dedicada y sinónimo |
| Automatización | Procesos manuales | Job programado de tres pasos con aviso por Database Mail |
| Monitoreo | Reactivo | Basado en evidencia: línea base, DMV y Extended Events |
| Concurrencia | Sin analizar | Bloqueo identificado: sesión, causa y tipo de espera |
| Rendimiento | Consulta original | Consulta con índice cubridor |
| Documentación | Reto de diseño | Catálogo del sistema, diccionario de objetos y comparación |

## Seguridad

- En la 1.0 no hay logins ni roles de aplicación.
- En la 2.0, `rol_consulta` solo lee y `rol_operacion` actúa mediante procedimientos. Ambos tienen
  denegados `INSERT`, `UPDATE` y `DELETE` directos sobre `OrdenTrabajo`.
- Demostración de operación permitida contra denegada: el `INSERT` o `UPDATE` directo devuelve el error
  `229`; `sp_RegistrarOrden` crea la orden en estado `Recibida`; `sp_CambiarEstadoOrden` rechaza
  saltos de estado con el error `50024`.

## Objetos programables

| Objeto | Tipo | Propósito |
|---|---|---|
| `fn_EstadoStock` | Función | Clasifica existencias |
| `vw_HistorialVehiculo` | Vista | Historial de reparaciones por vehículo |
| `sp_HistorialVehiculo` | Procedimiento | Consulta parametrizada por placa |
| `sp_CambiarEstadoOrden` | Procedimiento | Modificación con validación del flujo de estados |
| `sp_RegistrarOrden` | Procedimiento | Alta de órdenes siempre en estado `Recibida` |
| `trg_OrdenRepuesto_Stock` | Trigger | Descuenta stock y rechaza si es insuficiente (error 50030) |
| `trg_OrdenTrabajo_Auditoria` | Trigger | Registra los cambios en `AuditoriaOrden` |

## Optimización

Consulta de servicios de una orden, sobre un escenario de volumen realista en una base desechable
(`TallerAutomotriz_Opt`, con 200,000 registros en `OrdenTrabajo` y 400,000 en `OrdenServicio`).

| Medida | Antes | Después |
|---|---:|---:|
| Lecturas lógicas | 1,944 | 33 |
| Tiempo transcurrido (ms) | 34.19 | 4.52 |
| Tiempo de CPU (ms) | 33.44 | 1.37 |
| Operador de acceso | Clustered Index Scan + Hash Match | Index Seek + Nested Loops |

La intervención fue el índice `IX_OrdenServicio_Orden (IdOrden)` con las columnas incluidas
`IdServicio, IdTecnico, Precio, Horas`. El resultado es el mismo (20 filas) y las lecturas bajaron 98.3 %.

## Automatización y monitoreo

- Job `TallerAutomotriz_MantenimientoNocturno`: respaldo verificado, mantenimiento de índices y reporte
  de stock mínimo. Corre todos los días a las 03:00 y avisa por Database Mail si falla.
- Fallo controlado: error `52053` en el paso 3, identificado en el historial por paso, hora y mensaje, y
  luego corregido con una ejecución exitosa.
- Concurrencia: una sesión mantiene un `UPDATE` con la transacción abierta y otra queda bloqueada en
  `LCK_M_X`. Extended Events registra el error `1222` al agotarse la espera.

## Por qué un sinónimo para los objetos remotos

`dbo.ProveedoresExternos` es un nombre local para `TALLER_REMOTO.TallerExterno.dbo.Proveedor`. Las
consultas no repiten el nombre de cuatro partes; si el servidor o la base remota cambian, se recrea el
sinónimo y el código no se toca. También concentra en un solo punto la referencia que debe auditarse.
