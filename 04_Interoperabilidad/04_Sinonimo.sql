-- Equipo 18 - Gestion de Servicios Automotrices
-- Ejecutar en la instancia principal despues de configurar TALLER_REMOTO.

USE TallerAutomotriz;
SET NOCOUNT ON;

IF NOT EXISTS (SELECT 1 FROM sys.servers WHERE name = N'TALLER_REMOTO' AND is_linked = 1)
    THROW 51040, N'Configure TALLER_REMOTO con 03_LinkedServer.sql antes de crear el sinonimo.', 1;

DECLARE @NombreBase nvarchar(1035) = (
    SELECT base_object_name
    FROM sys.synonyms
    WHERE schema_id = SCHEMA_ID(N'dbo') AND name = N'ProveedoresExternos'
);

IF @NombreBase IS NULL
BEGIN
    IF OBJECT_ID(N'dbo.ProveedoresExternos') IS NOT NULL
        THROW 51041, N'dbo.ProveedoresExternos ya existe como otro tipo de objeto.', 1;

    CREATE SYNONYM dbo.ProveedoresExternos
        FOR [TALLER_REMOTO].[TallerExterno].[dbo].[Proveedor];
END;
ELSE IF ISNULL(PARSENAME(@NombreBase, 4), N'') <> N'TALLER_REMOTO'
     OR ISNULL(PARSENAME(@NombreBase, 3), N'') <> N'TallerExterno'
     OR ISNULL(PARSENAME(@NombreBase, 2), N'') <> N'dbo'
     OR ISNULL(PARSENAME(@NombreBase, 1), N'') <> N'Proveedor'
    THROW 51042, N'dbo.ProveedoresExternos existe y apunta a un objeto distinto.', 1;

SELECT name AS Sinonimo, base_object_name AS ObjetoRemoto
FROM sys.synonyms
WHERE schema_id = SCHEMA_ID(N'dbo') AND name = N'ProveedoresExternos';
GO
