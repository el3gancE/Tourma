SET XACT_ABORT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
BEGIN TRANSACTION;
GO

CREATE OR ALTER TRIGGER dbo.tr_matches_live_elo ON dbo.matches
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    IF ROWCOUNT_BIG() = 0 RETURN;
    SET NOCOUNT ON;
    IF EXISTS (SELECT 1 FROM inserted) AND EXISTS (SELECT 1 FROM deleted)
       AND NOT (UPDATE(status) OR UPDATE(score1) OR UPDATE(score2) OR UPDATE(penalty1) OR UPDATE(penalty2)
                OR UPDATE(winner_id) OR UPDATE(team1_id) OR UPDATE(team2_id) OR UPDATE(is_bye)
                OR UPDATE(tournament_id) OR UPDATE(id)) RETURN;

    -- Standalone, League and Rolling matches have no live rating to create.
    -- Keep processing any previously rated match so its rating can be withdrawn.
    DECLARE @hasRatedInput BIT = 0;
    SELECT TOP (1) @hasRatedInput = 1
    FROM inserted i
    JOIN dbo.tournaments t ON t.id = i.tournament_id
    JOIN dbo.elo_tournament_settings e ON e.tournament_id = t.id
    JOIN dbo.series s ON s.id = t.series_id AND s.ranking_model = 'FIFA_ELO'
    WHERE i.status IN ('FINISHED', 'COMPLETED', 'DONE')
      AND i.team1_id IS NOT NULL AND i.team2_id IS NOT NULL
      AND i.score1 >= 0 AND i.score2 >= 0 AND ISNULL(i.is_bye, 0) = 0
    OPTION (LOOP JOIN, MAXDOP 1);

    IF @hasRatedInput = 0
    BEGIN
        SELECT TOP (1) @hasRatedInput = 1
        FROM deleted d
        JOIN dbo.elo_result_order previous ON previous.match_id = d.id
        WHERE previous.partner1_id IS NOT NULL
        OPTION (LOOP JOIN, MAXDOP 1);
    END;
    IF @hasRatedInput = 0 RETURN;

    DECLARE @changes TABLE (
        match_id VARCHAR(100) NOT NULL PRIMARY KEY,
        series_id VARCHAR(50) NOT NULL,
        partner1_id VARCHAR(50) NULL,
        partner2_id VARCHAR(50) NULL,
        importance DECIMAL(9,3) NULL,
        outcome1 DECIMAL(3,2) NULL,
        outcome2 DECIMAL(3,2) NULL
    );

    INSERT INTO @changes
    SELECT affected.id, COALESCE(old.series_id, valid.series_id), valid.partner1_id, valid.partner2_id,
           valid.importance, valid.outcome1, valid.outcome2
    FROM (SELECT id FROM inserted UNION SELECT id FROM deleted) affected
    LEFT JOIN dbo.elo_valid_match_results valid ON valid.match_id = affected.id
    LEFT JOIN dbo.elo_result_order old ON old.match_id = affected.id
    WHERE (old.result_order IS NOT NULL OR valid.match_id IS NOT NULL)
      AND EXISTS (
          SELECT valid.partner1_id, valid.partner2_id, valid.importance, valid.outcome1, valid.outcome2
          EXCEPT SELECT old.partner1_id, old.partner2_id, old.importance, old.outcome1, old.outcome2
      )
    OPTION (LOOP JOIN, MAXDOP 1);

    DECLARE @series_id VARCHAR(50), @from_order BIGINT, @lock_result INT, @resource NVARCHAR(255);
    DECLARE @replay_start TABLE (result_order BIGINT);
    DECLARE circuits CURSOR LOCAL FAST_FORWARD FOR SELECT DISTINCT series_id FROM @changes ORDER BY series_id;
    OPEN circuits;
    FETCH NEXT FROM circuits INTO @series_id;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @resource = N'Tourma Elo:' + @series_id;
        EXEC @lock_result = sys.sp_getapplock @Resource = @resource, @LockMode = 'Exclusive',
                @LockOwner = 'Transaction', @LockTimeout = 15000;
        IF @lock_result < 0 THROW 51040, N'Không thể khóa bảng Elo để lưu kết quả. Vui lòng thử lại.', 1;

        DELETE FROM @replay_start;
        UPDATE old SET partner1_id = changed.partner1_id, partner2_id = changed.partner2_id,
                       importance = changed.importance, outcome1 = changed.outcome1, outcome2 = changed.outcome2
        OUTPUT inserted.result_order INTO @replay_start
        FROM dbo.elo_result_order old JOIN @changes changed ON changed.match_id = old.match_id
        WHERE old.series_id = @series_id;

        INSERT INTO dbo.elo_result_order (series_id, match_id, partner1_id, partner2_id, importance, outcome1, outcome2)
        OUTPUT inserted.result_order INTO @replay_start
        SELECT TOP (2147483647) @series_id, changed.match_id, changed.partner1_id, changed.partner2_id,
               changed.importance, changed.outcome1, changed.outcome2
        FROM @changes changed
        WHERE changed.series_id = @series_id AND changed.partner1_id IS NOT NULL
          AND NOT EXISTS (SELECT 1 FROM dbo.elo_result_order old WHERE old.match_id = changed.match_id)
        ORDER BY changed.match_id;

        SELECT @from_order = MIN(result_order) FROM @replay_start;
        IF @from_order IS NOT NULL EXEC dbo.replay_elo_results @series_id, @from_order;
        FETCH NEXT FROM circuits INTO @series_id;
    END;
    CLOSE circuits;
    DEALLOCATE circuits;
END;
GO

IF NOT EXISTS (SELECT 1 FROM dbo.schema_migrations WHERE version = '20261206_elo_match_trigger_scope')
    INSERT INTO dbo.schema_migrations (version, description)
    VALUES ('20261206_elo_match_trigger_scope', N'Giới hạn xử lý Elo theo các trận bị thay đổi');

COMMIT TRANSACTION;
