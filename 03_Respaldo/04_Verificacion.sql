-- Equipo 18 - Comparar el objeto recuperado y validar la integridad de la copia.
USE master;
SET NOCOUNT ON;

IF UPPER(CONVERT(nvarchar(128), SERVERPROPERTY(N'ServerName'))) <> N'LEE\LEELEEVON'
    THROW 52300, N'Conecte la sesion a Lee\LeeLeeVon antes de ejecutar el ejercicio.', 1;
IF @@TRANCOUNT <> 0
    THROW 52301, N'Ejecute el ejercicio sin transacciones abiertas.', 1;

IF NOT EXISTS (
    SELECT 1 FROM sys.databases WHERE name = N'TallerAutomotriz_PruebaRecuperacion' AND state_desc = N'ONLINE'
)
    THROW 52305, N'La copia de recuperacion debe estar ONLINE.', 1;

IF EXISTS (
    SELECT 1
    FROM sys.master_files AS copia JOIN sys.master_files AS original ON original.physical_name = copia.physical_name
    WHERE copia.database_id = DB_ID(N'TallerAutomotriz_PruebaRecuperacion')
      AND original.database_id = DB_ID(N'TallerAutomotriz')
)
    THROW 52306, N'La copia y la base original comparten rutas. Se cancelo el ejercicio.', 1;

DECLARE @Original bigint = (SELECT COUNT_BIG(*) FROM TallerAutomotriz.dbo.TecnicoEspecialidad);
DECLARE @Restaurada bigint = (SELECT COUNT_BIG(*) FROM TallerAutomotriz_PruebaRecuperacion.dbo.TecnicoEspecialidad);
IF @Original <> @Restaurada
   OR EXISTS (
        SELECT IdTecnico, Especialidad FROM TallerAutomotriz.dbo.TecnicoEspecialidad
        EXCEPT
        SELECT IdTecnico, Especialidad FROM TallerAutomotriz_PruebaRecuperacion.dbo.TecnicoEspecialidad
   )
   OR EXISTS (
        SELECT IdTecnico, Especialidad FROM TallerAutomotriz_PruebaRecuperacion.dbo.TecnicoEspecialidad
        EXCEPT
        SELECT IdTecnico, Especialidad FROM TallerAutomotriz.dbo.TecnicoEspecialidad
   )
    THROW 52311, N'TecnicoEspecialidad tiene diferencias entre la base original y la copia.', 1;

DBCC CHECKDB (N'TallerAutomotriz_PruebaRecuperacion') WITH NO_INFOMSGS, ALL_ERRORMSGS;
SELECT @Original AS FilasOriginal, @Restaurada AS FilasRestauradas, N'Contenido identico' AS Resultado;
GO
