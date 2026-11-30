-- Equipo 18 - Gestion de Servicios Automotrices
-- Ejecutar en la instancia principal con el login local autorizado para el enlace.
-- Para el alta o la rotacion, un cliente debe establecer TallerRemoto.Password
-- con sys.sp_set_session_context y enlazar la clave como parametro en esta misma sesion.
-- Ejemplo parametrizado: EXEC sys.sp_set_session_context @key=N'TallerRemoto.Password', @value=@Clave;
-- Los reintentos con un mapeo vigente pueden ejecutarse sin enviar la clave.

USE master;
SET NOCOUNT ON;

IF DB_ID(N'TallerAutomotriz') IS NULL
    THROW 51030, N'Ejecute este script en la instancia principal de TallerAutomotriz.', 1;

IF @@TRANCOUNT <> 0 OR SUSER_SNAME() <> ORIGINAL_LOGIN()
    THROW 51031, N'Ejecute sin transaccion abierta ni suplantacion de login.', 1;

DECLARE @Servidor sysname = N'TALLER_REMOTO';
DECLARE @Origen nvarchar(4000) = N'127.0.0.1,14332';
DECLARE @Catalogo sysname = N'TallerExterno';
-- TLS obligatorio. Se permite el certificado autofirmado del contenedor local.
DECLARE @Cifrado nvarchar(4000) = N'Encrypt=Mandatory;TrustServerCertificate=Yes';
DECLARE @LoginLocal sysname = ORIGINAL_LOGIN();
DECLARE @LoginRemoto sysname = N'login_enlace_taller';
DECLARE @IdLoginLocal int = SUSER_ID(@LoginLocal);
DECLARE @IdServidor int = (SELECT server_id FROM sys.servers WHERE name = @Servidor);
DECLARE @Clave nvarchar(4000) = CONVERT(nvarchar(4000), SESSION_CONTEXT(N'TallerRemoto.Password'));

IF @Clave IS NOT NULL
    EXEC sys.sp_set_session_context @key = N'TallerRemoto.Password', @value = NULL;

IF @IdLoginLocal IS NULL
    THROW 51032, N'El login que ejecuta el script debe existir en la instancia principal.', 1;

IF @Clave IS NOT NULL AND (LEN(@Clave) = 0 OR DATALENGTH(@Clave) > 256)
    THROW 51033, N'La clave del enlace debe tener entre 1 y 128 caracteres.', 1;

IF @IdServidor IS NOT NULL AND NOT EXISTS (
    SELECT 1
    FROM sys.servers
    WHERE server_id = @IdServidor
      AND is_linked = 1
      AND provider = N'MSOLEDBSQL'
      AND data_source = @Origen
      AND catalog = @Catalogo
      AND provider_string = @Cifrado
)
    THROW 51034, N'TALLER_REMOTO existe con otra configuracion. Revise sus propiedades antes de modificarlo.', 1;

IF EXISTS (
    SELECT 1
    FROM sys.linked_logins
    WHERE server_id = @IdServidor
      AND local_principal_id NOT IN (0, @IdLoginLocal)
)
    THROW 51035, N'TALLER_REMOTO tiene mapeos para otros logins locales. Revise los accesos antes de continuar.', 1;

IF @Clave IS NULL AND NOT EXISTS (
    SELECT 1
    FROM sys.linked_logins
    WHERE server_id = @IdServidor
      AND local_principal_id = @IdLoginLocal
      AND uses_self_credential = 0
      AND remote_name = @LoginRemoto
)
    THROW 51036, N'Proporcione TallerRemoto.Password en el contexto de esta sesion para configurar el mapeo.', 1;

IF @IdServidor IS NULL
BEGIN
    EXEC master.dbo.sp_addlinkedserver
        @server = @Servidor,
        @srvproduct = N'',
        @provider = N'MSOLEDBSQL',
        @datasrc = @Origen,
        @provstr = @Cifrado,
        @catalog = @Catalogo;

    SELECT @IdServidor = server_id FROM sys.servers WHERE name = @Servidor;
END;

-- Quitar el mapeo predeterminado para todos los logins.
IF EXISTS (
    SELECT 1
    FROM sys.linked_logins
    WHERE server_id = @IdServidor AND local_principal_id = 0
)
    EXEC master.dbo.sp_droplinkedsrvlogin @rmtsrvname = @Servidor, @locallogin = NULL;

IF @Clave IS NOT NULL
BEGIN
    DECLARE @ClaveMapeo sysname = CONVERT(sysname, @Clave);
    SET @Clave = NULL;

    EXEC master.dbo.sp_addlinkedsrvlogin
        @rmtsrvname = @Servidor,
        @useself = N'False',
        @locallogin = @LoginLocal,
        @rmtuser = @LoginRemoto,
        @rmtpassword = @ClaveMapeo;

    SET @ClaveMapeo = NULL;
END;

-- Habilitar consultas distribuidas y deshabilitar llamadas RPC.
EXEC master.dbo.sp_serveroption @server = @Servidor, @optname = N'data access', @optvalue = N'true';
EXEC master.dbo.sp_serveroption @server = @Servidor, @optname = N'rpc', @optvalue = N'false';
EXEC master.dbo.sp_serveroption @server = @Servidor, @optname = N'rpc out', @optvalue = N'false';

EXEC master.dbo.sp_testlinkedserver @servername = @Servidor;

SELECT @Servidor AS ServidorVinculado, @LoginLocal AS LoginLocal, @LoginRemoto AS LoginRemoto;
GO
