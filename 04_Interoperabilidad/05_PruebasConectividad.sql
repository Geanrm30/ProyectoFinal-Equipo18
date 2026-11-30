-- Equipo 18 - Gestion de Servicios Automotrices
-- Ejecutar en la instancia principal con el login autorizado en 03_LinkedServer.sql.
-- La cantidad esperada corresponde al catalogo de prueba de 01_BaseRemota.sql.

USE TallerAutomotriz;
SET NOCOUNT ON;

EXEC master.dbo.sp_testlinkedserver @servername = N'TALLER_REMOTO';

-- Corroborar la identidad y los permisos efectivos en la sesion remota.
DECLARE @AccesoRemoto table (
    BaseDatos sysname,
    LoginRemoto sysname,
    UsuarioRemoto sysname,
    PuedeLeer int,
    PuedeInsertar int,
    PuedeActualizar int,
    PuedeEliminar int
);

INSERT INTO @AccesoRemoto
SELECT BaseDatos, LoginRemoto, UsuarioRemoto, PuedeLeer, PuedeInsertar, PuedeActualizar, PuedeEliminar
FROM OPENQUERY([TALLER_REMOTO], '
    SELECT DB_NAME() AS BaseDatos,
           SUSER_SNAME() AS LoginRemoto,
           USER_NAME() AS UsuarioRemoto,
           HAS_PERMS_BY_NAME(N''dbo.Proveedor'', N''OBJECT'', N''SELECT'') AS PuedeLeer,
           HAS_PERMS_BY_NAME(N''dbo.Proveedor'', N''OBJECT'', N''INSERT'') AS PuedeInsertar,
           HAS_PERMS_BY_NAME(N''dbo.Proveedor'', N''OBJECT'', N''UPDATE'') AS PuedeActualizar,
           HAS_PERMS_BY_NAME(N''dbo.Proveedor'', N''OBJECT'', N''DELETE'') AS PuedeEliminar;
');

IF NOT EXISTS (
    SELECT 1
    FROM @AccesoRemoto
    WHERE BaseDatos = N'TallerExterno'
      AND LoginRemoto = N'login_enlace_taller'
      AND UsuarioRemoto = N'usuario_enlace_taller'
      AND PuedeLeer = 1
      AND PuedeInsertar = 0
      AND PuedeActualizar = 0
      AND PuedeEliminar = 0
)
    THROW 51050, N'La identidad remota o los permisos de dbo.Proveedor no coinciden con el acceso de solo lectura.', 1;

SELECT BaseDatos, LoginRemoto, UsuarioRemoto, PuedeLeer, PuedeInsertar, PuedeActualizar, PuedeEliminar
FROM @AccesoRemoto;

-- Verificar ambas rutas desde TallerAutomotriz.
DECLARE @CantidadEsperada bigint = 5;
DECLARE @CantidadDirecta bigint = (SELECT COUNT_BIG(*) FROM [TALLER_REMOTO].[TallerExterno].[dbo].[Proveedor]);
DECLARE @CantidadSinonimo bigint = (SELECT COUNT_BIG(*) FROM dbo.ProveedoresExternos);

IF @CantidadDirecta <> @CantidadEsperada OR @CantidadSinonimo <> @CantidadEsperada
    THROW 51051, N'La consulta directa o el sinonimo devolvieron una cantidad de proveedores distinta de la esperada.', 1;

SELECT DB_NAME() AS BaseLocal,
       N'Conectado' AS EstadoEnlace,
       @CantidadDirecta AS ProveedoresConsultaDirecta,
       @CantidadSinonimo AS ProveedoresSinonimo;

SELECT N'Consulta directa' AS Ruta, IdProveedor, Nombre, Telefono, Especialidad, Activo
FROM [TALLER_REMOTO].[TallerExterno].[dbo].[Proveedor]
ORDER BY IdProveedor;

SELECT N'Sinonimo' AS Ruta, IdProveedor, Nombre, Telefono, Especialidad, Activo
FROM dbo.ProveedoresExternos
ORDER BY IdProveedor;
GO
