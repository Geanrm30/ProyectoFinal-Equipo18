/* =====================================================================
   Equipo 18 - Gestión de Servicios Automotrices
   Optimización - Script 01: escenario de prueba con volumen realista

   Por qué un escenario aparte:
   La base TallerAutomotriz tiene ~2,900 registros (requisito de la
   Versión 1.0). Con tan pocas filas cualquier consulta es instantánea y no
   se puede medir una mejora. Para tener EVIDENCIA, se construye una base de
   pruebas (TallerAutomotriz_Opt) con las tablas implicadas y volumen mayor:
     OrdenTrabajo   200,000 filas (20,000 vehículos, ~10 órdenes cada uno)
     OrdenServicio  400,000 filas (2 servicios por orden)

   El escenario reproduce el estado de la Versión 1.0: OrdenServicio solo
   tiene su llave primaria; su llave foránea hacia la orden (IdOrden) NO
   tiene índice. OrdenTrabajo sí conserva IX_Orden_Vehiculo, igual que la
   base real.

   Esta base es desechable: el script la elimina y la vuelve a crear.
   ===================================================================== */

USE master;
GO

IF DB_ID(N'TallerAutomotriz_Opt') IS NOT NULL
BEGIN
    ALTER DATABASE TallerAutomotriz_Opt SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE TallerAutomotriz_Opt;
END;
GO

CREATE DATABASE TallerAutomotriz_Opt;
GO

ALTER DATABASE TallerAutomotriz_Opt SET RECOVERY SIMPLE;
GO

USE TallerAutomotriz_Opt;
GO

/* ---------------------------------------------------------------------
   Tablas (misma estructura de columnas e índices que la Versión 1.0)
   --------------------------------------------------------------------- */
CREATE TABLE dbo.OrdenTrabajo (
    IdOrden      INT           NOT NULL,
    IdVehiculo   INT           NOT NULL,
    FechaIngreso DATETIME2(0)  NOT NULL,
    Estado       VARCHAR(20)   NOT NULL,
    Total        DECIMAL(12,2) NOT NULL,
    CONSTRAINT PK_OrdenTrabajo PRIMARY KEY (IdOrden)
);
GO

CREATE NONCLUSTERED INDEX IX_Orden_Vehiculo
    ON dbo.OrdenTrabajo (IdVehiculo)
    INCLUDE (Estado, FechaIngreso, Total);
GO

CREATE TABLE dbo.OrdenServicio (
    IdOrdenServicio INT           NOT NULL,
    IdOrden         INT           NOT NULL,
    IdServicio      INT           NOT NULL,
    IdTecnico       INT           NOT NULL,
    Precio          DECIMAL(10,2) NOT NULL,
    Horas           DECIMAL(5,2)  NOT NULL,
    CONSTRAINT PK_OrdenServicio PRIMARY KEY (IdOrdenServicio)
);
GO

-- Aquí se guardan las mediciones de ANTES y DESPUÉS
CREATE TABLE dbo.MedicionOptimizacion (
    IdMedicion      INT IDENTITY(1,1) NOT NULL,
    Etapa           VARCHAR(10)   NOT NULL,
    DuracionMs      DECIMAL(12,2) NULL,
    CpuMs           DECIMAL(12,2) NULL,
    LecturasLogicas BIGINT        NULL,
    LecturasFisicas BIGINT        NULL,
    Filas           BIGINT        NULL,
    Fecha           DATETIME2(0)  NOT NULL DEFAULT (SYSDATETIME()),
    CONSTRAINT PK_MedicionOptimizacion PRIMARY KEY (IdMedicion),
    CONSTRAINT CK_Medicion_Etapa CHECK (Etapa IN ('ANTES', 'DESPUES'))
);
GO

/* ---------------------------------------------------------------------
   Carga de volumen (generada por script)
   --------------------------------------------------------------------- */
;WITH N AS (
    SELECT TOP (200000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
    FROM sys.all_objects a CROSS JOIN sys.all_objects b
)
INSERT INTO dbo.OrdenTrabajo (IdOrden, IdVehiculo, FechaIngreso, Estado, Total)
SELECT n,
       (n % 20000) + 1,
       DATEADD(MINUTE, -(n % 525600), CAST(SYSDATETIME() AS DATETIME2(0))),
       CHOOSE(n % 5 + 1, 'Entregada', 'Entregada', 'Finalizada', 'EnReparacion', 'Cancelada'),
       CAST(10 + (n * 7) % 900 AS DECIMAL(12,2))
FROM N;
GO

;WITH N AS (
    SELECT TOP (400000) ROW_NUMBER() OVER (ORDER BY (SELECT NULL)) AS n
    FROM sys.all_objects a CROSS JOIN sys.all_objects b
)
INSERT INTO dbo.OrdenServicio (IdOrdenServicio, IdOrden, IdServicio, IdTecnico, Precio, Horas)
SELECT n,
       (n % 200000) + 1,
       (n % 25) + 1,
       (n % 11) + 1,
       CAST(10 + (n * 3) % 400 AS DECIMAL(10,2)),
       CAST(0.5 + (n % 8) * 0.5 AS DECIMAL(5,2))
FROM N;
GO

-- Estadísticas completas para que el optimizador decida con datos reales
UPDATE STATISTICS dbo.OrdenTrabajo  WITH FULLSCAN;
UPDATE STATISTICS dbo.OrdenServicio WITH FULLSCAN;
GO

/* ---------------------------------------------------------------------
   Verificación del escenario
   --------------------------------------------------------------------- */
SELECT 'OrdenTrabajo'  AS Tabla, COUNT(*) AS Filas FROM dbo.OrdenTrabajo
UNION ALL
SELECT 'OrdenServicio', COUNT(*) FROM dbo.OrdenServicio;

-- Índices de OrdenServicio: debe aparecer SOLO la llave primaria
SELECT i.name AS Indice, i.type_desc AS Tipo, i.is_primary_key AS EsPK
FROM sys.indexes i
WHERE i.object_id = OBJECT_ID(N'dbo.OrdenServicio')
  AND i.name IS NOT NULL;
GO

PRINT 'Script 01 (optimización): escenario TallerAutomotriz_Opt listo.';
GO
