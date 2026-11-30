# Seguridad de TallerAutomotriz

## Orden de instalación

1. En `Lee\LeeLeeVon`, creá y cargá `TallerAutomotriz`. Ejecutá `01_Logins.sql` y `02_Usuarios.sql` en una sesión de administración sin transacciones abiertas.
2. Instalá los scripts `01_TablaAuditoria.sql`, `03_vw_HistorialVehiculo.sql`, `04_sp_HistorialVehiculo.sql`, `05_sp_CambiarEstadoOrden.sql` y `07_trg_OrdenTrabajo_Auditoria.sql` de `05_ObjetosProgramables`, en ese orden. La vista usa las tablas de vehículos, clientes, órdenes y servicios, y el trigger necesita `dbo.AuditoriaOrden`.
3. Instalá `09_sp_RegistrarOrden.sql` de Gean. El procedimiento usa `dbo.Vehiculo`, `dbo.Cita`, `dbo.OrdenTrabajo` y el índice único filtrado `UX_Orden_Cita` sobre `IdCita`. La versión validada se obtuvo en `dev-b` con estos comandos.

   ```powershell
   git fetch --no-tags origin 306420542e0a98b601420fe16db99a8d7f0f0b2e
   git show 306420542e0a98b601420fe16db99a8d7f0f0b2e:05_ObjetosProgramables/09_sp_RegistrarOrden.sql
   ```

   Ejecutá el SQL de `git show` tal como está. Antes de crear los módulos, establecé `SET QUOTED_IDENTIFIER ON` y `SET ANSI_NULLS ON` en la misma conexión y separá esas instrucciones en un lote con `GO`. Con `sqlcmd` usá `-I`. `QUOTED_IDENTIFIER` queda registrado al crear los procedimientos y el índice filtrado lo requiere para las escrituras.
4. Ejecutá `03_RolesPermisos.sql`. Comprueba primero que los objetos y el trigger estén disponibles, y aplica los cambios de permisos en una transacción. Verificá la salida de membresías y permisos.
5. Seleccioná `TallerAutomotriz` en SSMS y ejecutá `04_PruebasSeguridad.sql` como administrador. Para un alta real, usá el mismo script conectado a una base aislada llamada `TallerAutomotriz_PruebaSeguridad`. Restaurá una copia completa con `MOVE` para cada archivo y sin reemplazar la base original. Si el respaldo precede a la integración, instalá allí los mismos objetos y permisos cambiando únicamente el `USE` en una copia de los lotes de despliegue.

Para un alta nueva de logins, suministrá las claves mediante los parámetros de sesión `Equipo18.ClaveConsulta` y `Equipo18.ClaveOperacion`. Podés usar `Invoke-SqlArchivo` del README de interoperabilidad con la conexión integrada a la instancia principal y dos valores de `Read-Host -AsSecureString`. El script consume y limpia el contexto y crea los logins ausentes. Si ambos ya existen, podés repetirlo sin claves.

## Acceso verificado

| Operación | `rol_consulta` | `rol_operacion` |
| --- | --- | --- |
| `INSERT`, `UPDATE` y `DELETE` directos sobre `dbo.OrdenTrabajo` | Denegados | Denegados |
| `EXECUTE dbo.sp_RegistrarOrden` | Denegado | Permitido |
| `EXECUTE dbo.sp_CambiarEstadoOrden` | Denegado | Permitido |
| `EXECUTE dbo.sp_HistorialVehiculo` y `SELECT dbo.vw_HistorialVehiculo` | Permitidos | Permitidos |

Los procedimientos y las tablas que usan comparten propietario `dbo`. Los permisos se conceden en los puntos de entrada. Se verificaron ambos logins y también que no tengan permiso de `UPDATE` en ninguna columna de `OrdenTrabajo`.

## Resultados del 29 de noviembre de 2026

- En la principal, las operaciones directas (incluidos el alta como `Entregada` y el cambio directo a ese estado) devolvieron `229` para ambos usuarios. Las sentencias directas están formuladas para afectar cero filas si reaparece un permiso por error. El usuario de consulta recibió también `229` al llamar a los procedimientos de escritura. Los dos usuarios obtuvieron cinco filas de historial mediante la vista y el procedimiento.
- El usuario operativo obtuvo `50040` con un identificador de vehículo inválido, `50021` para un estado inexistente y `50024` al intentar saltar de `EnDiagnostico` a `Entregada`.
- En la copia, el procedimiento creó una orden `Recibida`, con total cero y sin salida, y pasó la cita de `Programada` a `Atendida`. El cambio a `EnDiagnostico` quedó auditado junto al alta, ambos bajo `login_operacion`. El `ROLLBACK` eliminó la orden y los eventos de prueba y restauró la cita a `Programada`. La prueba consume valores de `IDENTITY` únicamente en la copia.
- Se compararon las 2.867 filas de las diez tablas originales con la copia de recuperación, en ambas direcciones, y no hubo diferencias. La identidad de `OrdenTrabajo` siguió en 350. La principal y la copia aislada de pruebas terminaron con cero transacciones de usuario y cero solicitudes bloqueadas.

## Evidencias de SSMS

- [03_PermisosDirectosYValidaciones_Principal.png](evidencias/03_PermisosDirectosYValidaciones_Principal.png) muestra los permisos ejercidos, los mensajes completos y los códigos de error.
- [04_AltaCambioAuditoriaYRollback_Copia.png](evidencias/04_AltaCambioAuditoriaYRollback_Copia.png) muestra el alta, el cambio, los dos eventos y las comprobaciones posteriores al `ROLLBACK`.
- [05_PermisosEfectivosYTransacciones.png](evidencias/05_PermisosEfectivosYTransacciones.png) muestra los permisos efectivos de los dos logins, la identidad original y el estado de las transacciones en ambas bases.

Las capturas `01` y `02` documentan el modelo de permisos anterior a esta integración.
