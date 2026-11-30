/* =====================================================================
   Equipo 18 - Gestión de Servicios Automotrices
   Optimización - Script 03: intervención

   Diagnóstico: OrdenServicio.IdOrden es una llave foránea sin índice. Cada
   vez que se busca por orden (historial por vehículo, detalle de una orden)
   el motor recorre toda la tabla.

   Intervención: crear un índice no agrupado sobre IdOrden que además
   INCLUYE las columnas que consulta el historial, para que sea "cubridor"
   y no requiera volver a la tabla (sin Key Lookup).
   ===================================================================== */

USE TallerAutomotriz_Opt;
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

-- Verificación del índice creado
SELECT i.name AS Indice, i.type_desc AS Tipo,
       STUFF((SELECT ', ' + c.name
              FROM sys.index_columns ic
              JOIN sys.columns c ON c.object_id = ic.object_id AND c.column_id = ic.column_id
              WHERE ic.object_id = i.object_id AND ic.index_id = i.index_id
                AND ic.is_included_column = 0
              ORDER BY ic.key_ordinal
              FOR XML PATH('')), 1, 2, '') AS Clave
FROM sys.indexes i
WHERE i.object_id = OBJECT_ID(N'dbo.OrdenServicio') AND i.name IS NOT NULL;
GO

PRINT 'Script 03 (optimización): índice IX_OrdenServicio_Orden creado.';
GO
