-- Equipo 18 - Ejecutar en la instancia remota (Docker).
USE master;
GO
IF DB_ID(N'TallerExterno') IS NULL
    CREATE DATABASE TallerExterno;
GO
USE TallerExterno;
SET NOCOUNT ON;

IF OBJECT_ID(N'dbo.Proveedor', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.Proveedor (
        IdProveedor int IDENTITY(1,1) PRIMARY KEY,
        Nombre nvarchar(100) NOT NULL UNIQUE,
        Telefono varchar(20) NOT NULL,
        Especialidad nvarchar(100) NOT NULL,
        Activo bit NOT NULL DEFAULT 1
    );
END;

-- Sembrar por clave de negocio. Una carga parcial conserva sus registros y completa los faltantes.
INSERT INTO dbo.Proveedor (Nombre, Telefono, Especialidad)
SELECT semilla.Nombre, semilla.Telefono, semilla.Especialidad
FROM (VALUES
    (N'AutoPartes Nicaragua', '88881111', N'Motor'),
    (N'Frenos Central', '88882222', N'Frenos'),
    (N'ElectroAuto', '88883333', N'Electricidad'),
    (N'Repuestos del Pacifico', '88884444', N'Suspension'),
    (N'Importadora Automotriz', '88885555', N'Transmision')
) AS semilla(Nombre, Telefono, Especialidad)
WHERE NOT EXISTS (
    SELECT 1 FROM dbo.Proveedor AS p WITH (UPDLOCK, HOLDLOCK) WHERE p.Nombre = semilla.Nombre
);

SELECT @@SERVERNAME AS Servidor, DB_NAME() AS BaseDatos, COUNT_BIG(*) AS Proveedores FROM dbo.Proveedor;
GO
