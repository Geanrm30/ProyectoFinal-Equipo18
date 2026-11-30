-- Sesion B. UPDATE contra la misma fila, timeout, reintento y ROLLBACK.
USE TallerAutomotriz;
SET NOCOUNT ON;
SET QUOTED_IDENTIFIER ON;

IF UPPER(CONVERT(nvarchar(128), SERVERPROPERTY(N'ServerName'))) <> N'LEE\LEELEEVON'
    THROW 52100, N'Conecte la sesion a la instancia Lee\LeeLeeVon.', 1;


IF @@TRANCOUNT <> 0
    THROW 52120, N'La sesion B ya tiene una transaccion abierta.', 1;

DECLARE @ContextoPrevio varbinary(128) = ISNULL(CONTEXT_INFO(), 0x00);
DECLARE @Marca varbinary(128) = CONVERT(varbinary(128), 'Equipo18.M07.B');
DECLARE @Error int, @Mensaje nvarchar(4000), @Filas int, @Temporal int, @Fin datetime2(3);
DECLARE @Inicio datetime2(3) = SYSDATETIME();
SET IMPLICIT_TRANSACTIONS OFF;
SET CONTEXT_INFO @Marca;

BEGIN TRY
    SET LOCK_TIMEOUT 4000;
    BEGIN TRANSACTION;
    BEGIN TRY
        UPDATE dbo.Repuesto WITH (ROWLOCK) SET Existencia = Existencia + 2 WHERE IdRepuesto = 1;
    END TRY
    BEGIN CATCH
        SELECT @Error = ERROR_NUMBER(), @Mensaje = ERROR_MESSAGE();
        IF @Error <> 1222 THROW;
    END CATCH;
    IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;

    IF @Error IS NULL
        THROW 52121, N'No se observo el timeout. Inicie primero la sesion A.', 1;

    SELECT @@SPID AS Bloqueada, @Error AS ErrorSQL, @Mensaje AS Mensaje,
           DATEDIFF_BIG(millisecond, @Inicio, SYSDATETIME()) AS EsperaMs;

    -- Mantener el segundo UPDATE en una transaccion independiente y revertirlo al terminar.
    SET LOCK_TIMEOUT 30000;
    BEGIN TRANSACTION;
    UPDATE /* E18M07_REINTENTO_UPDATE */ dbo.Repuesto WITH (ROWLOCK)
        SET Existencia = Existencia + 2 WHERE IdRepuesto = 1;
    SET @Filas = @@ROWCOUNT;
    SET @Fin = SYSDATETIME();
    IF @Filas <> 1 THROW 52122, N'El reintento de B no afecto exactamente una fila.', 1;

    SELECT @Temporal = Existencia FROM dbo.Repuesto WHERE IdRepuesto = 1;
    ROLLBACK /* E18M07_ROLLBACK_B */ TRANSACTION;

    SELECT @@SPID AS Bloqueada, @Filas AS FilasActualizadas, @Temporal AS DentroDeB,
           r.IdRepuesto, r.Codigo, r.Existencia AS TrasRollback, @Fin AS UpdateCompletado,
           @@TRANCOUNT AS TransaccionesDespues
    FROM dbo.Repuesto AS r WHERE r.IdRepuesto = 1;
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
