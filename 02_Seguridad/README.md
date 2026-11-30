# Seguridad de TallerAutomotriz

Ejecutá `01_Logins.sql`, `02_Usuarios.sql`, `03_RolesPermisos.sql` y `04_PruebasSeguridad.sql` en `Lee\LeeLeeVon` después de crear y cargar `TallerAutomotriz`. Usá una sesión de administración sin una transacción abierta.

En un alta nueva, suministrá las claves mediante los parámetros de sesión `Equipo18.ClaveConsulta` y `Equipo18.ClaveOperacion`. Podés usar `Invoke-SqlArchivo` del README de interoperabilidad con la conexión integrada a la instancia principal y dos valores de `Read-Host -AsSecureString`. El script consume y limpia el contexto, crea únicamente los logins ausentes y muestra su metadata. Para una reejecución con ambos logins creados no se necesitan claves.

La prueba comprueba una lectura y un `UPDATE` permitidos. Exige el código SQL `229` en el `UPDATE` de consulta y el `DELETE` de operación. El `UPDATE` permitido usa `ROLLBACK` y cada comprobación inesperada interrumpe el lote. La captura `02_PruebasPermisos_MensajesCompletos.png` muestra las cuatro operaciones, los mensajes completos y `@@TRANCOUNT = 0`.

Control negativo validado en una copia temporal: otorgar UPDATE al usuario de consulta hizo que la prueba devolviera 52212. La copia se retiró al terminar.
