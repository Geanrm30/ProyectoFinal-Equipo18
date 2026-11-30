-- Equipo 18 - Gestion de Servicios Automotrices
-- Integrante B - Interoperabilidad
-- Configuracion de la base de datos remota

USE master;
GO

IF DB_ID('TallerExterno') IS NULL
    CREATE DATABASE TallerExterno;
GO

USE TallerExterno;
GO

-- Catalogo externo de proveedores
IF OBJECT_ID('dbo.Proveedor', 'U') IS NULL
BEGIN
    CREATE TABLE dbo.Proveedor (
        IdProveedor INT IDENTITY(1,1) PRIMARY KEY,
        Nombre NVARCHAR(100) NOT NULL UNIQUE,
        Telefono VARCHAR(20) NOT NULL,
        Especialidad NVARCHAR(100) NOT NULL,
        Activo BIT NOT NULL DEFAULT 1
    );
END;
GO

-- Datos de prueba
IF NOT EXISTS (SELECT 1 FROM dbo.Proveedor)
BEGIN
    INSERT INTO dbo.Proveedor
        (Nombre, Telefono, Especialidad)
    VALUES
        ('AutoPartes Nicaragua', '88881111', 'Motor'),
        ('Frenos Central', '88882222', 'Frenos'),
        ('ElectroAuto', '88883333', 'Electricidad'),
        ('Repuestos del Pacifico', '88884444', 'Suspension'),
        ('Importadora Automotriz', '88885555', 'Transmision');
END;
GO

-- Verificar datos y servidor
SELECT
    @@SERVERNAME AS Servidor,
    DB_NAME() AS BaseDatos;

SELECT * FROM dbo.Proveedor;
GO