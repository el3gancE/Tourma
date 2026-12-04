SET XACT_ABORT ON;
SET ANSI_NULLS ON;
SET QUOTED_IDENTIFIER ON;
BEGIN TRANSACTION;

IF OBJECT_ID(N'dbo.elo_result_order', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.elo_result_order (
        result_order BIGINT IDENTITY(1,1) NOT NULL PRIMARY KEY,
        series_id VARCHAR(50) NOT NULL REFERENCES dbo.series(id) ON DELETE CASCADE,
        match_id VARCHAR(100) NOT NULL UNIQUE,
        partner1_id VARCHAR(50) NULL,
        partner2_id VARCHAR(50) NULL,
        importance DECIMAL(9,3) NULL,
        outcome1 DECIMAL(3,2) NULL,
        outcome2 DECIMAL(3,2) NULL
    );
    CREATE INDEX IX_elo_result_order_series ON dbo.elo_result_order (series_id, result_order)
        INCLUDE (partner1_id, partner2_id, importance, outcome1, outcome2);
END;

IF OBJECT_ID(N'dbo.elo_rating_after_match', N'U') IS NULL
BEGIN
    CREATE TABLE dbo.elo_rating_after_match (
        series_id VARCHAR(50) NOT NULL,
        result_order BIGINT NOT NULL REFERENCES dbo.elo_result_order(result_order) ON DELETE CASCADE,
        partner_id VARCHAR(50) NOT NULL,
        rating DECIMAL(20,10) NOT NULL,
        CONSTRAINT PK_elo_rating_after_match PRIMARY KEY (series_id, result_order, partner_id)
    );
    CREATE INDEX IX_elo_rating_after_match_latest ON dbo.elo_rating_after_match (series_id, partner_id, result_order DESC)
        INCLUDE (rating);
END;
GO

-- Only scored fixtures between two registered partners in an Elo tournament contribute.
CREATE OR ALTER VIEW dbo.elo_valid_match_results AS
SELECT m.id AS match_id, t.series_id, m.created_at, t.tournament_index_in_series,
       COALESCE(s.stage_order, 1) AS stage_order, m.round_number, m.match_order,
       a.partner_participant_id AS partner1_id, b.partner_participant_id AS partner2_id,
       e.importance,
       CONVERT(DECIMAL(3,2), CASE
           WHEN m.score1 > m.score2 THEN 1
           WHEN m.score1 < m.score2 THEN 0
           WHEN m.penalty1 > m.penalty2 THEN 0.75
           ELSE 0.50 END) AS outcome1,
       CONVERT(DECIMAL(3,2), CASE
           WHEN m.score2 > m.score1 THEN 1
           WHEN m.score2 < m.score1 THEN 0
           WHEN m.penalty2 > m.penalty1 THEN 0.75
           ELSE 0.50 END) AS outcome2
FROM dbo.matches m
JOIN dbo.tournaments t ON t.id = m.tournament_id
JOIN dbo.elo_tournament_settings e ON e.tournament_id = t.id
JOIN dbo.series circuit ON circuit.id = t.series_id AND circuit.ranking_model = 'FIFA_ELO'
JOIN dbo.teams a ON a.id = m.team1_id AND a.tournament_id = t.id
JOIN dbo.teams b ON b.id = m.team2_id AND b.tournament_id = t.id
JOIN dbo.partner_participants pa ON pa.id = a.partner_participant_id AND pa.series_id = t.series_id
JOIN dbo.partner_participants pb ON pb.id = b.partner_participant_id AND pb.series_id = t.series_id
LEFT JOIN dbo.tournament_stages s ON s.id = m.stage_id AND s.tournament_id = t.id
WHERE m.status IN ('FINISHED', 'COMPLETED', 'DONE')
  AND ISNULL(m.is_bye, 0) = 0 AND pa.id <> pb.id AND m.score1 >= 0 AND m.score2 >= 0
  AND (
       (m.score1 > m.score2 AND m.winner_id = m.team1_id)
    OR (m.score2 > m.score1 AND m.winner_id = m.team2_id)
    OR (m.score1 = m.score2 AND (
           (m.winner_id IS NULL AND ISNULL(m.penalty1, 0) = ISNULL(m.penalty2, 0))
        OR (m.penalty1 >= 0 AND m.penalty2 >= 0 AND (
               (m.penalty1 > m.penalty2 AND m.winner_id = m.team1_id)
            OR (m.penalty2 > m.penalty1 AND m.winner_id = m.team2_id)))
    ))
  );
GO

-- Caller owns the transaction and the Series Elo application lock.
CREATE OR ALTER PROCEDURE dbo.replay_elo_results
    @series_id VARCHAR(50),
    @from_order BIGINT
AS
BEGIN
    SET NOCOUNT ON;
    DELETE FROM dbo.elo_rating_after_match WHERE series_id = @series_id AND result_order >= @from_order;

    DECLARE @position BIGINT, @p1 VARCHAR(50), @p2 VARCHAR(50), @importance DECIMAL(9,3),
            @outcome1 DECIMAL(3,2), @outcome2 DECIMAL(3,2),
            @rating1 DECIMAL(20,10), @rating2 DECIMAL(20,10), @expected1 FLOAT;

    DECLARE results CURSOR LOCAL FAST_FORWARD FOR
        SELECT result_order, partner1_id, partner2_id, importance, outcome1, outcome2
        FROM dbo.elo_result_order
        WHERE series_id = @series_id AND result_order >= @from_order AND partner1_id IS NOT NULL
        ORDER BY result_order;
    OPEN results;
    FETCH NEXT FROM results INTO @position, @p1, @p2, @importance, @outcome1, @outcome2;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        SELECT @rating1 = COALESCE((
            SELECT TOP (1) rating FROM dbo.elo_rating_after_match
            WHERE series_id = @series_id AND partner_id = @p1 AND result_order < @position
            ORDER BY result_order DESC), 1000);
        SELECT @rating2 = COALESCE((
            SELECT TOP (1) rating FROM dbo.elo_rating_after_match
            WHERE series_id = @series_id AND partner_id = @p2 AND result_order < @position
            ORDER BY result_order DESC), 1000);
        SET @expected1 = CASE
            WHEN @rating2 - @rating1 > 24000 THEN 0
            WHEN @rating1 - @rating2 > 24000 THEN 1
            ELSE 1.0 / (1.0 + POWER(CAST(10 AS FLOAT), (CAST(@rating2 AS FLOAT) - @rating1) / 600.0))
        END;

        INSERT INTO dbo.elo_rating_after_match (series_id, result_order, partner_id, rating)
        VALUES (@series_id, @position, @p1, @rating1 + @importance * (@outcome1 - @expected1)),
               (@series_id, @position, @p2, @rating2 + @importance * (@outcome2 - (1 - @expected1)));
        FETCH NEXT FROM results INTO @position, @p1, @p2, @importance, @outcome1, @outcome2;
    END;
    CLOSE results;
    DEALLOCATE results;

    UPDATE standing SET current_elo = COALESCE(latest.rating, 1000)
    FROM dbo.series_standings standing
    OUTER APPLY (
        SELECT TOP (1) rating FROM dbo.elo_rating_after_match
        WHERE series_id = @series_id AND partner_id = standing.partner_participant_id
        ORDER BY result_order DESC
    ) latest
    WHERE standing.series_id = @series_id AND standing.partner_participant_id IS NOT NULL
      AND (standing.current_elo IS NULL OR standing.current_elo <> COALESCE(latest.rating, 1000));
END;
GO

-- Keep the order row when a fixture is reset or regenerated. Inactive rows have no participants.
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
      );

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

-- Earlier results have no recorded confirmation time. Bootstrap them by persisted fixture creation order.
-- A migration rerun must never re-seed already-tracked matches, including inactive results.
IF NOT EXISTS (SELECT 1 FROM dbo.schema_migrations WHERE version = '20261204_elo_tournament_live')
BEGIN
    INSERT INTO dbo.elo_result_order (series_id, match_id, partner1_id, partner2_id, importance, outcome1, outcome2)
    SELECT TOP (2147483647) valid.series_id, valid.match_id, valid.partner1_id, valid.partner2_id,
           valid.importance, valid.outcome1, valid.outcome2
    FROM dbo.elo_valid_match_results valid
    WHERE NOT EXISTS (SELECT 1 FROM dbo.elo_result_order old WHERE old.match_id = valid.match_id)
    ORDER BY valid.series_id, valid.created_at, valid.tournament_index_in_series, valid.stage_order,
             valid.round_number, valid.match_order, valid.match_id;

    DECLARE @series_id VARCHAR(50), @from_order BIGINT;
    DECLARE bootstrap CURSOR LOCAL FAST_FORWARD FOR
        SELECT series_id, MIN(result_order) FROM dbo.elo_result_order GROUP BY series_id ORDER BY series_id;
    OPEN bootstrap;
    FETCH NEXT FROM bootstrap INTO @series_id, @from_order;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        EXEC dbo.replay_elo_results @series_id, @from_order;
        FETCH NEXT FROM bootstrap INTO @series_id, @from_order;
    END;
    CLOSE bootstrap;
    DEALLOCATE bootstrap;

    INSERT INTO dbo.schema_migrations (version, description)
    VALUES ('20261204_elo_tournament_live', N'Tính lại Elo theo thứ tự ghi nhận kết quả');
END;

COMMIT TRANSACTION;
