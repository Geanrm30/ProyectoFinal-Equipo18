-- Equipo 18 - Gestion de Servicios Automotrices
-- Integrante B - Interoperabilidad
-- Autenticacion remota con minimo privilegio

USE master;
GO

IF SUSER_ID('login_enlace_taller') IS NULL
BEGIN
    DECLARE @Password NVARCHAR(128) =
        N'Ta!9_' + CONVERT(VARCHAR(36), NEWID());

    DECLARE @SQL NVARCHAR(MAX) =
        N'CREATE LOGIN login_enlace_taller WITH PASSWORD = '
        + QUOTENAME(@Password, '''')
        + N', CHECK_POLICY = ON,
             DEFAULT_DATABASE = TallerExterno;';

    EXEC (@SQL);

    SELECT @Password AS PasswordEnlace;
END;
GO

USE TallerExterno;
GO

-- Crear usuario asociado al login
IF DATABASE_PRINCIPAL_ID('usuario_enlace_taller') IS NULL
BEGIN
    CREATE USER usuario_enlace_taller
    FOR LOGIN login_enlace_taller
    WITH DEFAULT_SCHEMA = dbo;
END;
GO

-- Asignar permisos de solo lectura
GRANT SELECT ON dbo.Proveedor TO usuario_enlace_taller;

DENY INSERT, UPDATE, DELETE
ON dbo.Proveedor TO usuario_enlace_taller;
GO

-- Verificar autenticacion
SELECT
    dp.name AS Usuario,
    sp.name AS Login,
    dp.type_desc AS Tipo
FROM sys.database_principals dp
INNER JOIN sys.server_principals sp
    ON dp.sid = sp.sid
WHERE dp.name = 'usuario_enlace_taller';
GO

-- Comprobar acceso a proveedores
EXECUTE AS USER = 'usuario_enlace_taller';

SELECT USER_NAME() AS UsuarioActual;

SELECT * FROM dbo.Proveedor;

REVERT;
GO