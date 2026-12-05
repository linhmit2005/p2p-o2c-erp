/*==============================================================================
  Description: Create MiniERP database with FULL recovery model (for PITR)
               and standard READ COMMITTED locking for concurrency testing.
==============================================================================*/

USE master;
GO

IF DB_ID(N'MiniERP') IS NULL
BEGIN
    CREATE DATABASE MiniERP;
END
GO

ALTER DATABASE MiniERP SET RECOVERY FULL;
GO


ALTER DATABASE MiniERP SET READ_COMMITTED_SNAPSHOT OFF;
GO

USE MiniERP;
GO

