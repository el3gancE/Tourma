SET XACT_ABORT ON;
BEGIN TRANSACTION;

IF OBJECT_ID(N'dbo.elo_qualifiers', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.elo_qualifiers (
        main_id VARCHAR(50) NOT NULL,
        group_id INT NOT NULL,
        qualifier_id VARCHAR(50) NOT NULL UNIQUE REFERENCES dbo.tournaments(id),
        seat_count INT NOT NULL CHECK (seat_count > 0),
        CONSTRAINT PK_elo_qualifiers PRIMARY KEY (main_id, group_id),
        CONSTRAINT FK_elo_qualifiers_main_group FOREIGN KEY (main_id, group_id)
            REFERENCES dbo.elo_tournament_groups(tournament_id, group_id) ON DELETE CASCADE
    );
END;

IF OBJECT_ID(N'dbo.elo_qualifier_seats', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.elo_qualifier_seats (
        qualifier_id VARCHAR(50) NOT NULL REFERENCES dbo.elo_qualifiers(qualifier_id) ON DELETE CASCADE,
        slot INT NOT NULL,
        partner_id VARCHAR(50) NOT NULL,
        team_name NVARCHAR(255) NOT NULL,
        CONSTRAINT PK_elo_qualifier_seats PRIMARY KEY (qualifier_id, slot),
        CONSTRAINT UQ_elo_qualifier_seats_partner UNIQUE (qualifier_id, partner_id)
    );
END;

COMMIT TRANSACTION;