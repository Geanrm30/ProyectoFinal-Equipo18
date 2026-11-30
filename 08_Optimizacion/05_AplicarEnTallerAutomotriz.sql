/* =====================================================================
   Equipo 18 - Gestión de Servicios Automotrices
   Optimización - Script 05: aplicar la mejora en la base real (Versión 2.0)

   La evidencia se obtuvo en TallerAutomotriz_Opt (volumen realista).
   Ahora la misma intervención se aplica en TallerAutomotriz, que forma
   parte de la Versión 2.0.

   Con ~700 filas en OrdenServicio la diferencia de tiempo es mínima; el
   beneficio real aparece cuando la tabla crece (ver script 04).
   ===================================================================== */

USE TallerAutomotriz;
GO

IF NOT EXISTS (SELECT 1 FROM sys.indexes
               WHERE name = N'IX_OrdenServicio_Orden'
                 AND object_id = OBJECT_ID(N'dbo.OrdenServicio'))
BEGIN
    CREATE NONCLUSTERED INDEX IX_OrdenServicio_Orden
        ON dbo.OrdenServicio (IdOrden)
        INCLUDE (IdServicio, IdTecnico, Precio, Horas);
END;
GO

UPDATE STATISTICS dbo.OrdenServicio WITH FULLSCAN;
GO

-- Verificación: el índice existe y el procedimiento de historial lo aprovecha
SELECT name AS Indice, type_desc AS Tipo
FROM sys.indexes
WHERE object_id = OBJECT_ID(N'dbo.OrdenServicio') AND name IS NOT NULL;

DECLARE @Placa VARCHAR(10) = (SELECT Placa FROM dbo.Vehiculo WHERE IdVehiculo = 1);

SET STATISTICS IO ON;
EXEC dbo.sp_HistorialVehiculo @Placa = @Placa;
SET STATISTICS IO OFF;
GO

PRINT 'Script 05 (optimización): mejora aplicada en TallerAutomotriz (v2.0).';
GO
