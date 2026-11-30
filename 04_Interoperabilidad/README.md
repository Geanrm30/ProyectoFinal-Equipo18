# Interoperabilidad de TallerAutomotriz

## Instancias y Docker

| Conexión | Servidor | Autenticación | Scripts |
| --- | --- | --- | --- |
| Remota | `tcp:127.0.0.1,14332` | Cuenta administrativa SQL para instalar. `login_enlace_taller` se reserva para el enlace. | `01_BaseRemota.sql`, `02_Autenticacion.sql` |
| Principal | `Lee\LeeLeeVon` | Windows integrada, con el login local que se autorizará en el mapeo. | `03_LinkedServer.sql`, `04_Sinonimo.sql`, `05_PruebasConectividad.sql` |

Con Docker Desktop en modo de contenedores Linux, comprobá `docker ps -a --filter name=taller-remoto`. Si existe, reutilizá el contenedor y su volumen con `docker start taller-remoto`. En un entorno vacío, crealo desde PowerShell.

```powershell
$admin = Read-Host 'Contraseña administrativa nueva para Docker' -AsSecureString
$env:MSSQL_SA_PASSWORD = [Net.NetworkCredential]::new('', $admin).Password
try {
    docker volume create taller-remoto-data
    docker run -d --name taller-remoto --restart unless-stopped --publish 127.0.0.1:14332:1433 --mount type=volume,source=taller-remoto-data,target=/var/opt/mssql --env ACCEPT_EULA=Y --env MSSQL_PID=Developer --env MSSQL_SA_PASSWORD mcr.microsoft.com/mssql/server:2025-latest
    if ($LASTEXITCODE -ne 0) { throw 'Docker no pudo iniciar el contenedor.' }
} finally {
    Remove-Item Env:MSSQL_SA_PASSWORD
}
Test-NetConnection 127.0.0.1 -Port 14332
```

El puerto publicado es de loopback. Para SSMS, usá `127.0.0.1,14332` y cifrado obligatorio con confianza en el certificado del servidor de laboratorio. `03_LinkedServer.sql` usa `MSOLEDBSQL`, `Encrypt=Mandatory` y `TrustServerCertificate=Yes`. El mapeo autoriza un solo login local, con `login_enlace_taller` y acceso remoto de lectura.

## Alta con claves parametrizadas

El cliente pasa la clave al contexto de la conexión abierta. El mismo valor se usa para el alta remota y para crear el mapeo local. La receta también sirve para pasar los parámetros de alta de seguridad en 02.

```powershell
function Invoke-SqlArchivo {
    param(
        [System.Data.SqlClient.SqlConnection] $Conexion,
        [string] $Archivo,
        [hashtable] $Claves = @{}
    )
    foreach ($nombre in $Claves.Keys) {
        $cmd = $Conexion.CreateCommand()
        try {
            $cmd.CommandText = 'EXEC sys.sp_set_session_context @key=@k, @value=@v;'
            $cmd.Parameters.Add('@k', [System.Data.SqlDbType]::NVarChar, 128).Value = $nombre
            $cmd.Parameters.Add('@v', [System.Data.SqlDbType]::NVarChar, 128).Value =
                [Net.NetworkCredential]::new('', $Claves[$nombre]).Password
            $null = $cmd.ExecuteNonQuery()
        } finally { $cmd.Dispose() }
    }
    $texto = Get-Content -Raw -LiteralPath $Archivo
    foreach ($lote in [regex]::Split($texto, '(?im)^[ \t]*GO[ \t]*\r?$')) {
        if ([string]::IsNullOrWhiteSpace($lote)) { continue }
        $cmd = $Conexion.CreateCommand()
        try { $cmd.CommandText = $lote; $null = $cmd.ExecuteNonQuery() } finally { $cmd.Dispose() }
    }
}

$enlace = Read-Host 'Contraseña de login_enlace_taller' -AsSecureString
$admin = Read-Host 'Contraseña administrativa de la instancia Docker' -AsSecureString
$admin.MakeReadOnly()
$remota = [System.Data.SqlClient.SqlConnection]::new('Server=tcp:127.0.0.1,14332;Database=master;Encrypt=True;TrustServerCertificate=True;Pooling=False')
$remota.Credential = [System.Data.SqlClient.SqlCredential]::new('sa', $admin)
$local = [System.Data.SqlClient.SqlConnection]::new('Server=Lee\LeeLeeVon;Database=master;Integrated Security=True;Encrypt=True;TrustServerCertificate=True;Pooling=False')
try {
    $remota.Open()
    Invoke-SqlArchivo $remota '04_Interoperabilidad/01_BaseRemota.sql'
    Invoke-SqlArchivo $remota '04_Interoperabilidad/02_Autenticacion.sql' @{'TallerRemoto.Password' = $enlace}
    $local.Open()
    Invoke-SqlArchivo $local '04_Interoperabilidad/03_LinkedServer.sql' @{'TallerRemoto.Password' = $enlace}
    Invoke-SqlArchivo $local '04_Interoperabilidad/04_Sinonimo.sql'
} finally {
    $local.Dispose()
    $remota.Dispose()
    $admin.Dispose()
    $enlace.Dispose()
}
```

Ejecutá la receta desde la raíz del repositorio en un alta nueva o al volver a asociar un login remoto con clave conocida. En una instalación vigente, `02_Autenticacion.sql` y `03_LinkedServer.sql` pueden repetirse sin claves cuando los principales y el mapeo ya son válidos. Para rotar una clave, coordiná el cambio del login remoto y la actualización del mapeo local con el mismo secreto. El script 02 corrige un SID SQL de instancia incorrecto y rechaza colisiones o un tipo de principal incompatible para que se pueda revisar antes de modificarlo.

## Validación y uso del sinónimo

En SSMS, ejecutá `05_PruebasConectividad.sql` en la conexión principal. Comprueba la identidad remota, los permisos de lectura y la igualdad de conteos de las dos rutas. En la reauditoría, un laboratorio remoto pasó de **1 a 5** proveedores, conservó la fila inicial y devolvió **5** tras la reejecución. Un usuario SQL con SID incorrecto se remapeó al login esperado. La instancia principal devolvió **5** filas por cada ruta.

`dbo.ProveedoresExternos` deja un nombre local estable en las consultas de `TallerAutomotriz`. Si cambia el servidor, catálogo, esquema o tabla, el administrador ajusta el Linked Server según corresponda y vuelve a crear el sinónimo con el destino nuevo. Las consultas que lo usan conservan el mismo nombre. El mapeo del login y los permisos de la tabla remota se siguen comprobando al acceder.

[Contenedores SQL Server en Docker](https://learn.microsoft.com/en-us/sql/linux/quickstart-install-connect-docker?view=sql-server-ver17) · [Linked Server y cifrado en SQL Server 2025](https://learn.microsoft.com/en-us/sql/relational-databases/system-stored-procedures/sp-addlinkedserver-transact-sql?view=sql-server-ver17)
