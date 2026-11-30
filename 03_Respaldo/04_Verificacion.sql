-- Equipo 18 - Gestion de Servicios Automotrices
-- Integrante B - Respaldo y recuperacion
-- Verificacion final de la informacion recuperada

USE master;
GO

-- Comparar cantidad de registros
SELECT
    'Base original' AS BaseDatos,
    COUNT(*) AS Registros
FROM TallerAutomotriz.dbo.TecnicoEspecialidad

UNION ALL

SELECT
    'Base restaurada',
    COUNT(*)
FROM TallerAutomotriz_PruebaRecuperacion.dbo.TecnicoEspecialidad;
GO

-- Comparar el contenido de ambas tablas
IF EXISTS (
    SELECT IdTecnico, Especialidad
    FROM TallerAutomotriz.dbo.TecnicoEspecialidad
    EXCEPT
    SELECT IdTecnico, Especialidad
    FROM TallerAutomotriz_PruebaRecuperacion.dbo.TecnicoEspecialidad
)
OR EXISTS (
    SELECT IdTecnico, Especialidad
    FROM TallerAutomotriz_PruebaRecuperacion.dbo.TecnicoEspecialidad
    EXCEPT
    SELECT IdTecnico, Especialidad
    FROM TallerAutomotriz.dbo.TecnicoEspecialidad
)
BEGIN
    SELECT 'ERROR: existen diferencias' AS Resultado;
END
ELSE
BEGIN
    SELECT 'EXITOSO: informacion recuperada correctamente'
        AS Resultado;
END;
GO

-- Verificar integridad de la base restaurada
DBCC CHECKDB ('TallerAutomotriz_PruebaRecuperacion')
WITH NO_INFOMSGS, ALL_ERRORMSGS;
GOS