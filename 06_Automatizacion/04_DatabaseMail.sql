-- Equipo 18 - Gestion de Servicios Automotrices
-- Perfil privado para Database Mail, operador y notificacion nativa si falla el job.
-- Mailpit acepta SMTP anonimo en loopback. Ejecute antes de iniciar/reiniciar el Agent.

USE msdb;
SET NOCOUNT ON;

IF UPPER(CONVERT(nvarchar(128), SERVERPROPERTY(N'ServerName'))) <> N'LEE\LEELEEVON'
    THROW 52000, N'Conecte SSMS a Lee\LeeLeeVon antes de ejecutar este script.', 1;

DECLARE @JobId uniqueidentifier = (
    SELECT job_id FROM dbo.sysjobs WHERE name = N'TallerAutomotriz_MantenimientoNocturno'
);
IF @JobId IS NULL
    THROW 52040, N'Ejecute 02_JobMantenimiento.sql primero.', 1;

IF NOT EXISTS (SELECT 1 FROM sys.databases WHERE name = N'msdb' AND is_broker_enabled = 1)
    THROW 52041, N'Database Mail requiere Service Broker activo en msdb.', 1;

DECLARE @Perfil sysname = N'TallerAutomotrizMail';
DECLARE @Cuenta sysname = N'TallerAutomotriz_Mailpit';
DECLARE @Operador sysname = N'TallerAutomotriz_Operador';
DECLARE @Remitente nvarchar(128) = N'sqlserver@taller.example';
DECLARE @Destinatario nvarchar(128) = N'administrador@taller.example';
DECLARE @PerfilAgent table (Nombre sysname, Valor nvarchar(128) NULL);

INSERT INTO @PerfilAgent
EXEC master.dbo.xp_instance_regread N'HKEY_LOCAL_MACHINE',
    N'SOFTWARE\Microsoft\MSSQLServer\SQLServerAgent', N'DatabaseMailProfile';

IF EXISTS (SELECT 1 FROM @PerfilAgent WHERE NULLIF(Valor, N'') <> @Perfil)
    THROW 52042, N'El Agent ya usa otro perfil. Revise sus notificaciones antes de sustituirlo.', 1;

IF EXISTS (SELECT 1 FROM sys.configurations WHERE name = N'Database Mail XPs' AND value_in_use = 0)
BEGIN
    DECLARE @MostrarAvanzadas int = (
        SELECT CONVERT(int, value_in_use) FROM sys.configurations WHERE name = N'show advanced options'
    );
    IF @MostrarAvanzadas = 0
    BEGIN
        EXEC sys.sp_configure N'show advanced options', 1;
        RECONFIGURE;
    END;

    EXEC sys.sp_configure N'Database Mail XPs', 1;
    RECONFIGURE;

    IF @MostrarAvanzadas = 0
    BEGIN
        EXEC sys.sp_configure N'show advanced options', 0;
        RECONFIGURE;
    END;
END;

DECLARE @CuentaId int = (SELECT account_id FROM dbo.sysmail_account WHERE name = @Cuenta);
IF @CuentaId IS NULL
    EXEC dbo.sysmail_add_account_sp @account_name = @Cuenta, @description = N'SMTP local de Mailpit',
        @email_address = @Remitente, @display_name = N'SQL Server Agent - Taller Automotriz',
        @mailserver_name = N'127.0.0.1', @port = 1025, @enable_ssl = 0,
        @use_default_credentials = 0, @account_id = @CuentaId OUTPUT;

IF NOT EXISTS (
    SELECT 1 FROM dbo.sysmail_account AS a JOIN dbo.sysmail_server AS s ON s.account_id = a.account_id
    WHERE a.account_id = @CuentaId AND a.email_address = @Remitente AND s.servername = N'127.0.0.1'
      AND s.port = 1025 AND s.enable_ssl = 0 AND s.use_default_credentials = 0 AND s.username IS NULL
)
    THROW 52043, N'La cuenta de correo existente no coincide con el SMTP anonimo de Mailpit.', 1;

DECLARE @PerfilId int = (SELECT profile_id FROM dbo.sysmail_profile WHERE name = @Perfil);
IF @PerfilId IS NULL
    EXEC dbo.sysmail_add_profile_sp @profile_name = @Perfil,
        @description = N'Notificaciones locales del mantenimiento nocturno del Taller',
        @profile_id = @PerfilId OUTPUT;

IF EXISTS (SELECT 1 FROM dbo.sysmail_profileaccount WHERE profile_id = @PerfilId AND account_id <> @CuentaId)
    THROW 52044, N'El perfil contiene otras cuentas SMTP. Revise su configuracion antes de usarlo.', 1;

IF NOT EXISTS (SELECT 1 FROM dbo.sysmail_profileaccount WHERE profile_id = @PerfilId AND account_id = @CuentaId)
    EXEC dbo.sysmail_add_profileaccount_sp @profile_id = @PerfilId, @account_id = @CuentaId, @sequence_number = 1;

-- La cuenta del Agent tiene sysadmin y opera como dbo en msdb.
IF NOT EXISTS (
    SELECT 1 FROM dbo.sysmail_principalprofile AS p
    JOIN sys.database_principals AS u ON u.sid = p.principal_sid
    WHERE p.profile_id = @PerfilId AND u.name = N'dbo'
)
    EXEC dbo.sysmail_add_principalprofile_sp @profile_id = @PerfilId, @principal_name = N'dbo', @is_default = 0;

IF NOT EXISTS (SELECT 1 FROM dbo.sysoperators WHERE name = @Operador)
    EXEC dbo.sp_add_operator @name = @Operador, @enabled = 1, @email_address = @Destinatario;
ELSE
    EXEC dbo.sp_update_operator @name = @Operador, @enabled = 1, @email_address = @Destinatario;

EXEC dbo.sysmail_start_sp;
EXEC dbo.sp_set_sqlagent_properties @use_databasemail = 1, @databasemail_profile = @Perfil;
EXEC dbo.sp_update_job @job_id = @JobId, @notify_level_email = 2, @notify_email_operator_name = @Operador;

SELECT j.name AS Job, j.notify_level_email AS NotificarAlFallar, o.name AS Operador,
       o.email_address AS Destinatario, @Perfil AS Perfil, @Remitente AS Remitente
FROM dbo.sysjobs AS j
JOIN dbo.sysoperators AS o ON o.id = j.notify_email_operator_id
WHERE j.job_id = @JobId;
GO
