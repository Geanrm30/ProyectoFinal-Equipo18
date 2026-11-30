-- Ejecutar en una conexion exclusiva para la sesion A.
-- Retiene un bloqueo U sobre el repuesto 1 durante 18 s y libera con ROLLBACK.
USE TallerAutomotriz;
SET NOCOUNT ON;

IF UPPER(CONVERT(nvarchar(128), SERVERPROPERTY(N'ServerName'))) <> N'LEE\LEELEEVON'
    THROW 52100, N'Conecte la sesion a la instancia Lee\LeeLeeVon.', 1;

IF @@TRANCOUNT <> 0
    THROW 52110, N'La sesion A ya tiene una transaccion abierta.', 1;

DECLARE @ContextoPrevio varbinary(128) = ISNULL(CONTEXT_INFO(), 0x00);
DECLARE @Marca varbinary(128) = CONVERT(varbinary(128), 'Equipo18.M07.A');
DECLARE @Existencia int;
DECLARE @BloqueoDesde datetime2(3);
SET IMPLICIT_TRANSACTIONS OFF;
SET LOCK_TIMEOUT 4000;
SET CONTEXT_INFO @Marca;

BEGIN TRY
    BEGIN TRANSACTION;

    -- UPDLOCK y HOLDLOCK retienen el bloqueo hasta el fin de la transaccion.
    SELECT @Existencia = Existencia
    FROM dbo.Repuesto WITH (UPDLOCK, ROWLOCK, HOLDLOCK)
    WHERE IdRepuesto = 1;

    IF @Existencia IS NULL
        THROW 52111, N'No existe el repuesto elegido para la prueba.', 1;

    SET @BloqueoDesde = SYSDATETIME();
    SELECT @@SPID AS Bloqueadora, @@TRANCOUNT AS TransaccionesDurante, @BloqueoDesde AS BloqueoDesde,
           1 AS IdRepuesto, @Existencia AS Existencia;

    WAITFOR DELAY '00:00:18';
    ROLLBACK /* E18M07_ROLLBACK */ TRANSACTION;

    SELECT @@SPID AS Bloqueadora, N'ROLLBACK' AS Resolucion, SYSDATETIME() AS LiberadoEn,
           @@TRANCOUNT AS TransaccionesDespues;
END TRY
BEGIN CATCH
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
    SET CONTEXT_INFO @ContextoPrevio;
    SET LOCK_TIMEOUT -1;
    THROW;
END CATCH;

SET CONTEXT_INFO @ContextoPrevio;
SET LOCK_TIMEOUT -1;
GO
