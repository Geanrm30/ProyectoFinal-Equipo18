-- Equipo 18 - Ejecutar en la instancia remota. La clave inicial llega como parametro de sesion.
USE master;
SET NOCOUNT ON;
SET XACT_ABORT ON;

IF DB_ID(N'TallerExterno') IS NULL
    THROW 52400, N'Primero ejecute 01_BaseRemota.sql en el servidor remoto.', 1;

DECLARE @Clave nvarchar(4000) = TRY_CONVERT(nvarchar(4000), SESSION_CONTEXT(N'TallerRemoto.Password'));
EXEC sys.sp_set_session_context @key = N'TallerRemoto.Password', @value = NULL;

IF SUSER_ID(N'login_enlace_taller') IS NULL
BEGIN
    IF @Clave IS NULL OR LEN(@Clave) = 0 OR DATALENGTH(@Clave) > 256
        THROW 52401, N'Suministre TallerRemoto.Password para crear el login remoto.', 1;

    DECLARE @Sql nvarchar(max) = N'CREATE LOGIN [login_enlace_taller] WITH PASSWORD = '
        + QUOTENAME(@Clave, N'''') + N', CHECK_POLICY = ON, DEFAULT_DATABASE = [TallerExterno];';
    EXEC sys.sp_executesql @Sql;
    SET @Sql = NULL;
END;
SET @Clave = NULL;

IF NOT EXISTS (SELECT 1 FROM sys.sql_logins WHERE name = N'login_enlace_taller' AND is_disabled = 0)
    THROW 52402, N'El login remoto debe ser una cuenta SQL habilitada.', 1;

USE TallerExterno;
DECLARE @UsuarioId int = DATABASE_PRINCIPAL_ID(N'usuario_enlace_taller');
DECLARE @SidLogin varbinary(85) = SUSER_SID(N'login_enlace_taller');
IF EXISTS (SELECT 1 FROM sys.database_principals WHERE sid = @SidLogin AND principal_id <> ISNULL(@UsuarioId, 0))
    THROW 52403, N'El login remoto ya corresponde a otro usuario. Revise el principal antes de remapear.', 1;

IF @UsuarioId IS NULL
    CREATE USER [usuario_enlace_taller] FOR LOGIN [login_enlace_taller] WITH DEFAULT_SCHEMA = dbo;
ELSE
BEGIN
    IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE principal_id = @UsuarioId AND type = 'S' AND authentication_type_desc = N'INSTANCE')
        THROW 52404, N'El usuario existente no es SQL asociado a instancia. Revise permisos y procedencia antes de migrarlo.', 1;

    IF EXISTS (
        SELECT 1 FROM sys.database_principals
        WHERE principal_id = @UsuarioId
          AND (sid <> @SidLogin OR ISNULL(default_schema_name, N'') <> N'dbo')
    )
        ALTER USER [usuario_enlace_taller] WITH LOGIN = [login_enlace_taller], DEFAULT_SCHEMA = dbo;
END;

IF NOT EXISTS (SELECT 1 FROM sys.database_principals WHERE name = N'usuario_enlace_taller' AND sid = @SidLogin)
    THROW 52406, N'La identidad remota no coincide con el SID esperado.', 1;

GRANT SELECT ON dbo.Proveedor TO [usuario_enlace_taller];
DENY INSERT, UPDATE, DELETE ON dbo.Proveedor TO [usuario_enlace_taller];

DECLARE @Lectura int, @Insertar int, @Actualizar int, @Eliminar int;
EXECUTE AS USER = N'usuario_enlace_taller';
SELECT @Lectura = HAS_PERMS_BY_NAME(N'dbo.Proveedor', N'OBJECT', N'SELECT'),
       @Insertar = HAS_PERMS_BY_NAME(N'dbo.Proveedor', N'OBJECT', N'INSERT'),
       @Actualizar = HAS_PERMS_BY_NAME(N'dbo.Proveedor', N'OBJECT', N'UPDATE'),
       @Eliminar = HAS_PERMS_BY_NAME(N'dbo.Proveedor', N'OBJECT', N'DELETE');
REVERT;

IF ISNULL(@Lectura, -1) <> 1 OR ISNULL(@Insertar, -1) <> 0
   OR ISNULL(@Actualizar, -1) <> 0 OR ISNULL(@Eliminar, -1) <> 0
    THROW 52405, N'Los permisos efectivos del usuario remoto no son de solo lectura.', 1;

SELECT dp.name AS Usuario, SUSER_SNAME(dp.sid) AS Login, dp.authentication_type_desc AS Autenticacion,
       @Lectura AS PuedeLeer, @Insertar AS PuedeInsertar, @Actualizar AS PuedeActualizar, @Eliminar AS PuedeEliminar
FROM sys.database_principals AS dp WHERE dp.name = N'usuario_enlace_taller';
GO
