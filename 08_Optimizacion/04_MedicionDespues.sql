/* =====================================================================
   Equipo 18 - Gestión de Servicios Automotrices
   Optimización - Script 04: medición DESPUÉS y comparación

   Se ejecuta EXACTAMENTE la misma consulta, con el mismo parámetro y en las
   mismas condiciones (caché en frío) que en el script 02.

   Activar "Incluir plan de ejecución real" (Ctrl+M) y tomar capturas de la
   pestaña Resultados (plan) y de la pestaña Mensajes (STATISTICS IO y TIME).
   ===================================================================== */

USE TallerAutomotriz_Opt;
GO

CHECKPOINT;
DBCC DROPCLEANBUFFERS;
ALTER DATABASE SCOPED CONFIGURATION CLEAR PROCEDURE_CACHE;
GO

SET STATISTICS IO ON;
SET STATISTICS TIME ON;

DECLARE @IdVehiculo INT = 777;

/*OPT_Q1*/
SELECT o.IdOrden, o.FechaIngreso, o.Estado,
       os.IdServicio, os.IdTecnico, os.Precio, os.Horas
FROM dbo.OrdenTrabajo o
JOIN dbo.OrdenServicio os ON os.IdOrden = o.IdOrden
WHERE o.IdVehiculo = @IdVehiculo
ORDER BY o.FechaIngreso DESC, o.IdOrden;

SET STATISTICS IO OFF;
SET STATISTICS TIME OFF;
GO

INSERT INTO dbo.MedicionOptimizacion
    (Etapa, DuracionMs, CpuMs, LecturasLogicas, LecturasFisicas, Filas)
SELECT TOP (1)
    'DESPUES',
    qs.last_elapsed_time / 1000.0,
    qs.last_worker_time  / 1000.0,
    qs.last_logical_reads,
    qs.last_physical_reads,
    qs.last_rows
FROM sys.dm_exec_query_stats qs
CROSS APPLY sys.dm_exec_sql_text(qs.sql_handle) st
WHERE st.text LIKE N'%/*OPT_Q1*/%'
  AND st.text NOT LIKE N'%dm_exec_query_stats%'
ORDER BY qs.last_execution_time DESC;
GO

/* ---------------------------------------------------------------------
   COMPARACIÓN ANTES vs. DESPUÉS (evidencia para la defensa)
   --------------------------------------------------------------------- */
SELECT IdMedicion, Etapa, DuracionMs, CpuMs,
       LecturasLogicas, LecturasFisicas, Filas, Fecha
FROM dbo.MedicionOptimizacion
ORDER BY IdMedicion;

SELECT
    a.LecturasLogicas AS LecturasAntes,
    d.LecturasLogicas AS LecturasDespues,
    CAST(100.0 * (a.LecturasLogicas - d.LecturasLogicas)
         / NULLIF(a.LecturasLogicas, 0) AS DECIMAL(5,1)) AS PctMenosLecturas,
    a.DuracionMs AS MsAntes,
    d.DuracionMs AS MsDespues,
    a.CpuMs      AS CpuAntes,
    d.CpuMs      AS CpuDespues,
    a.Filas      AS FilasAntes,
    d.Filas      AS FilasDespues      -- deben ser iguales: el resultado no cambió
FROM (SELECT TOP (1) * FROM dbo.MedicionOptimizacion
      WHERE Etapa = 'ANTES'   ORDER BY IdMedicion DESC) a
CROSS JOIN
     (SELECT TOP (1) * FROM dbo.MedicionOptimizacion
      WHERE Etapa = 'DESPUES' ORDER BY IdMedicion DESC) d;
GO

/* ---------------------------------------------------------------------
   QUÉ ANOTAR:
   - El plan ahora usa Index Seek sobre IX_OrdenServicio_Orden (Nested Loops)
     en lugar del recorrido completo de la tabla.
   - Lecturas lógicas, CPU y tiempo bajan; las filas devueltas son las mismas.
   --------------------------------------------------------------------- */
