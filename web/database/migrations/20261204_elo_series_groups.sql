SET XACT_ABORT ON;
BEGIN TRANSACTION;

IF OBJECT_ID(N'dbo.elo_series_groups', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.elo_series_groups (
        id INT IDENTITY(1,1) PRIMARY KEY,
        series_id VARCHAR(50) NOT NULL REFERENCES dbo.series(id) ON DELETE CASCADE,
        name NVARCHAR(100) NOT NULL,
        CONSTRAINT UQ_elo_series_group UNIQUE (series_id, name)
    );
END;

INSERT INTO dbo.elo_series_groups (series_id, name)
SELECT DISTINCT p.series_id, TRIM(p.group_name)
FROM dbo.partner_participants p JOIN dbo.series s ON s.id = p.series_id
WHERE s.ranking_model = 'FIFA_ELO' AND NULLIF(TRIM(p.group_name), N'') IS NOT NULL
AND NOT EXISTS (
    SELECT 1 FROM dbo.elo_series_groups g
    WHERE g.series_id = p.series_id AND g.name = TRIM(p.group_name)
);

COMMIT TRANSACTION;
