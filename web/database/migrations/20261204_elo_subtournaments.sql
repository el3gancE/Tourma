SET XACT_ABORT ON;
BEGIN TRANSACTION;

IF OBJECT_ID(N'dbo.elo_tournament_settings', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.elo_tournament_settings (
        tournament_id VARCHAR(50) NOT NULL PRIMARY KEY
            REFERENCES dbo.tournaments(id) ON DELETE CASCADE,
        importance DECIMAL(9, 3) NOT NULL CHECK (importance > 0)
    );
END;

IF OBJECT_ID(N'dbo.elo_tournament_groups', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.elo_tournament_groups (
        tournament_id VARCHAR(50) NOT NULL
            REFERENCES dbo.elo_tournament_settings(tournament_id) ON DELETE CASCADE,
        group_id INT NOT NULL REFERENCES dbo.elo_series_groups(id),
        CONSTRAINT PK_elo_tournament_groups PRIMARY KEY (tournament_id, group_id)
    );
END;

COMMIT TRANSACTION;