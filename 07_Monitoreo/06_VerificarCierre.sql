-- Comprobar que la prueba no deja bloqueos ni transacciones abiertas.
USE TallerAutomotriz;
SET NOCOUNT ON;

IF UPPER(CONVERT(nvarchar(128), SERVERPROPERTY(N'ServerName'))) <> N'LEE\LEELEEVON'
    THROW 52100, N'Conecte la sesion a la instancia Lee\LeeLeeVon.', 1;

SELECT DB_NAME() AS BaseDatos, @@TRANCOUNT AS TransaccionesConexion,
       (SELECT COUNT_BIG(DISTINCT st.transaction_id)
        FROM sys.dm_tran_session_transactions AS st
        JOIN sys.dm_tran_database_transactions AS dt ON dt.transaction_id = st.transaction_id
        JOIN sys.dm_exec_sessions AS s ON s.session_id = st.session_id
        WHERE dt.database_id = DB_ID() AND st.is_user_transaction = 1 AND s.is_user_process = 1)
       AS TransaccionesUsuarioEnBase,
       (SELECT COUNT_BIG(*) FROM sys.dm_exec_requests
        WHERE database_id = DB_ID() AND blocking_session_id > 0) AS SolicitudesBloqueadas;

DBCC OPENTRAN (N'TallerAutomotriz') WITH TABLERESULTS, NO_INFOMSGS;

SELECT IdRepuesto, Codigo, Existencia AS ExistenciaTrasPrueba
FROM dbo.Repuesto WHERE IdRepuesto = 1;
GO
