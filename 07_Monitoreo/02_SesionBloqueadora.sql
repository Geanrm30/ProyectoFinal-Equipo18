-- Sesion A. UPDATE sobre la fila 1, retencion del lock y ROLLBACK.
USE TallerAutomotriz;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;

IF UPPER(CONVERT(nvarchar(128), SERVERPROPERTY(N'ServerName'))) <> N'LEE\LEELEEVON'
    THROW 52100, N'Conecte la sesion a la instancia Lee\LeeLeeVon.', 1;


IF @@TRANCOUNT <> 0
    THROW 52110, N'La sesion A ya tiene una transaccion abierta.', 1;

DECLARE @ContextoPrevio varbinary(128) = ISNULL(CONTEXT_INFO(), 0x00);
DECLARE @Marca varbinary(128) = CONVERT(varbinary(128), 'Equipo18.M07.A');
DECLARE @Original int, @Temporal int;
SET IMPLICIT_TRANSACTIONS OFF;
SET LOCK_TIMEOUT 4000;
SET CONTEXT_INFO @Marca;

BEGIN TRY
    BEGIN TRANSACTION;
    SELECT @Original = Existencia FROM dbo.Repuesto WITH (UPDLOCK, ROWLOCK) WHERE IdRepuesto = 1;
    UPDATE dbo.Repuesto WITH (ROWLOCK) SET Existencia = Existencia + 1 WHERE IdRepuesto = 1;
    IF @@ROWCOUNT <> 1 THROW 52111, N'El UPDATE de A no afecto exactamente una fila.', 1;
    SELECT @Temporal = Existencia FROM dbo.Repuesto WHERE IdRepuesto = 1;

    SELECT @@SPID AS Bloqueadora, @@TRANCOUNT AS TransaccionesDurante, SYSDATETIME() AS BloqueoDesde,
           1 AS IdRepuesto, @Original AS Original, @Temporal AS DentroDeA;

    WAITFOR DELAY '00:00:18';
    ROLLBACK /* E18M07_ROLLBACK_A */ TRANSACTION;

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
