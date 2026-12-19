package dao;

import java.math.BigDecimal;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

public class EloTournamentDAO {
    static final String FINAL_CUT_SEATS_SQL = "TRY_CONVERT(int, JSON_VALUE(CASE WHEN ISJSON(t.multi_stage_config)=1 "
            + "THEN t.multi_stage_config ELSE '{}' END, '$.eloFinalCutSeats'))";

    public List<Map<String, Object>> list(String seriesId) throws Exception {
        String sql = """
                SELECT t.id, t.name, t.series_event_type, t.status, t.tournament_index_in_series,
                       e.importance, g.name AS group_name, g.id AS group_id, q.main_id, m.name AS main_name,
                       (SELECT COUNT(*) FROM teams p WHERE p.tournament_id = t.id) AS team_count
                FROM tournaments t
                LEFT JOIN elo_tournament_settings e ON e.tournament_id = t.id
                LEFT JOIN elo_qualifiers q ON q.qualifier_id=t.id
                LEFT JOIN tournaments m ON m.id=q.main_id
                LEFT JOIN elo_tournament_groups a ON a.tournament_id = t.id
                LEFT JOIN elo_series_groups g ON g.id = a.group_id
                WHERE t.series_id = ?
                ORDER BY t.tournament_index_in_series DESC, t.created_at DESC, t.id, g.id
                """;
        Map<String, Map<String, Object>> items = new LinkedHashMap<>();
        Map<String, List<String>> groups = new LinkedHashMap<>();
        try (Connection conn = new DBContext().getConnection();
                PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, seriesId);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    String id = rs.getString("id");
                    if (!items.containsKey(id)) {
                        Map<String, Object> item = new LinkedHashMap<>();
                        item.put("id", id);
                        item.put("name", rs.getString("name"));
                        item.put("eventType", rs.getString("series_event_type"));
                        item.put("mainId", rs.getString("main_id"));
                        item.put("mainName", rs.getString("main_name"));
                        item.put("status", rs.getString("status"));
                        item.put("importance", rs.getBigDecimal("importance"));
                        item.put("index", rs.getInt("tournament_index_in_series"));
                        item.put("teamCount", rs.getInt("team_count"));
                        items.put(id, item);
                        groups.put(id, new ArrayList<>());
                    }
                    String group = rs.getString("group_name");
                    if (group != null) groups.get(id).add(group);
                }
            }
        }
        items.forEach((id, item) -> item.put("groups", String.join(", ", groups.get(id))));
        return List.copyOf(items.values());
    }

    public int create(String seriesId, String name, boolean main, BigDecimal importance,
            Set<Integer> groupIds, Set<String> partnerIds) throws Exception {
        if (name.isBlank() || name.length() > 255) {
            throw new IllegalArgumentException("Nhập tên giải từ 1 đến 255 ký tự.");
        }
        if (importance.signum() <= 0 || importance.compareTo(new BigDecimal("999999.999")) > 0
                || importance.stripTrailingZeros().scale() > 3) {
            throw new IllegalArgumentException("Hệ số Elo phải lớn hơn 0 và có tối đa 3 chữ số thập phân.");
        }
        if (groupIds.isEmpty() || (!main && groupIds.size() != 1)) {
            throw new IllegalArgumentException(main ? "Chọn ít nhất một nhóm." : "Chọn đúng một nhóm cho giải nội bộ.");
        }
        if ((!main && partnerIds.size() < 2) || (main && !partnerIds.isEmpty())) {
            throw new IllegalArgumentException(main ? "Giải chính nhận đội từ vòng loại." : "Chọn ít nhất hai đội trong nhóm.");
        }

        String tournamentId = "TOURNEY_" + UUID.randomUUID();
        int index;
        try (Connection conn = new DBContext().getConnection()) {
            conn.setAutoCommit(false);
            try {
                lockSeries(conn, seriesId);
                validateGroups(conn, seriesId, groupIds);
                index = insertDraft(conn, tournamentId, seriesId, name, main ? "MAIN" : "NONE", importance, groupIds);
                if (!main) insertTeams(conn, tournamentId, seriesId, groupIds.iterator().next(), partnerIds);
                conn.commit();
            } catch (Exception e) {
                conn.rollback();
                throw e;
            }
        }
        SeriesDAO.clearSeriesCaches();
        TournamentDAO.clearTournamentCaches();
        return index;
    }

    public record MainEvent(String id, String name, String status, BigDecimal importance,
            List<Map<String, Object>> groups, List<Map<String, Object>> seats, String groupFormat) {
        public String getId() { return id; }
        public String getName() { return name; }
        public String getStatus() { return status; }
        public BigDecimal getImportance() { return importance; }
        public List<Map<String, Object>> getGroups() { return groups; }
        public List<Map<String, Object>> getSeats() { return seats; }
        public boolean isNeedsGroups() { return groupFormat != null; }
        public String getGroupFormat() { return groupFormat; }
        public boolean isReady() {
            return !groups.isEmpty() && groups.stream().allMatch(group -> Boolean.TRUE.equals(group.get("closed")))
                    && seats.size() >= 2;
        }
    }

    public MainEvent overview(String seriesId, String mainId) throws Exception {
        try (Connection conn = new DBContext().getConnection()) {
            try (PreparedStatement ps = conn.prepareStatement("""
                    SELECT t.name, t.status, e.importance, (SELECT s.format FROM tournament_stages s
                        WHERE s.tournament_id=t.id AND s.stage_order=1 AND s.format IN ('GROUP_STAGE', 'GSL')
                          AND NOT EXISTS (SELECT 1 FROM matches WHERE tournament_id=t.id)) FROM tournaments t
                    JOIN elo_tournament_settings e ON e.tournament_id=t.id
                    WHERE t.series_id=? AND t.id=? AND t.series_event_type='MAIN'
                    """)) {
                ps.setString(1, seriesId); ps.setString(2, mainId);
                try (ResultSet rs = ps.executeQuery()) {
                    if (!rs.next()) return null;
                    String name = rs.getString(1), status = rs.getString(2);
                    BigDecimal importance = rs.getBigDecimal(3);
                    String groupFormat = rs.getString(4);
                    rs.close();
                    return new MainEvent(mainId, name, status, importance,
                            qualifierGroups(conn, mainId), confirmedSeats(conn, mainId), groupFormat);
                }
            }
        }
    }

    private List<Map<String, Object>> qualifierGroups(Connection conn, String mainId) throws Exception {
        List<Map<String, Object>> groups = new ArrayList<>();
        try (PreparedStatement ps = conn.prepareStatement("""
                SELECT g.id, g.name, q.qualifier_id, t.name AS qualifier_name, t.status, q.seat_count,
                    (SELECT COUNT(*) FROM elo_qualifier_seats s WHERE s.qualifier_id=q.qualifier_id) AS confirmed_count,
                    COALESCE(current_stage.stage_order, 1) AS current_stage, current_stage.format AS current_format,
                    (SELECT COUNT(*) FROM matches WHERE stage_id=current_stage.id) AS match_count
                FROM elo_tournament_groups a JOIN elo_series_groups g ON g.id=a.group_id
                LEFT JOIN elo_qualifiers q ON q.main_id=a.tournament_id AND q.group_id=g.id
                LEFT JOIN tournaments t ON t.id=q.qualifier_id
                OUTER APPLY (
                    SELECT TOP 1 s.id, s.format, s.stage_order FROM tournament_stages s
                    WHERE s.tournament_id=q.qualifier_id AND
                        (s.stage_order=1 OR t.stage1_status IN ('LOCKED','COMPLETED'))
                    ORDER BY s.stage_order DESC
                ) current_stage
                WHERE a.tournament_id=? ORDER BY g.id
                """)) {
            ps.setString(1, mainId);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    Map<String, Object> row = new LinkedHashMap<>();
                    int seats = rs.getInt("seat_count"), confirmed = rs.getInt("confirmed_count");
                    row.put("id", rs.getInt("id"));
                    row.put("name", rs.getString("name"));
                    row.put("qualifierId", rs.getString("qualifier_id"));
                    row.put("qualifierName", rs.getString("qualifier_name"));
                    row.put("seats", seats);
                    row.put("closed", seats > 0 && confirmed == seats && "COMPLETED".equals(rs.getString("status")));
                    row.put("stage", rs.getInt("current_stage"));
                    row.put("format", rs.getString("current_format"));
                    row.put("needsGroups", Set.of("GROUP_STAGE", "GSL").contains(java.util.Objects.toString(rs.getString("current_format"), "")) && rs.getInt("match_count") == 0);
                    groups.add(row);
                }
            }
        }
        return groups;
    }

    private List<Map<String, Object>> confirmedSeats(Connection conn, String mainId) throws Exception {
        List<Map<String, Object>> seats = new ArrayList<>();
        try (PreparedStatement ps = conn.prepareStatement("""
                SELECT s.partner_id, s.team_name, g.name AS group_name
                FROM elo_qualifier_seats s JOIN elo_qualifiers q ON q.qualifier_id=s.qualifier_id
                JOIN elo_series_groups g ON g.id=q.group_id
                WHERE q.main_id=? ORDER BY q.group_id, s.slot
                """)) {
            ps.setString(1, mainId);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) seats.add(Map.of("partnerId", rs.getString("partner_id"),
                        "name", rs.getString("team_name"), "group", rs.getString("group_name")));
            }
        }
        return seats;
    }

    public record QualifierDraft(String name, BigDecimal importance, int groupId, int seats,
            String firstFormat, String finalFormat, int stageCut, Set<String> teams) {}

    public void createQualifier(String seriesId, String mainId, QualifierDraft draft) throws Exception {
        int entrants = draft.teams().size();
        boolean multi = !draft.finalFormat().isEmpty();
        int finalEntrants = multi ? draft.stageCut() : entrants;
        String lastFormat = multi ? draft.finalFormat() : draft.firstFormat();
        if (draft.name().isBlank() || draft.name().length() > 255) throw new IllegalArgumentException("Nhập tên vòng loại hợp lệ.");
        validateQualifierFormat(draft.firstFormat(), entrants, multi ? finalEntrants : draft.seats());
        if (multi) validateQualifierFormat(lastFormat, finalEntrants, draft.seats());
        if (multi && (finalEntrants >= entrants || ("SWISS_LITE".equals(draft.firstFormat()) && finalEntrants != 8))) {
            throw new IllegalArgumentException("Số đội qua giai đoạn 2 không hợp lệ. Swiss chuyển đúng 8 đội.");
        }
        if (multi && "DOUBLE_ELIMINATION".equals(draft.firstFormat())
                && !service.CountAdvanceTeamService.isValidDECutTarget(entrants, finalEntrants)) {
            throw new IllegalArgumentException("Double Elimination cần số đội vào giai đoạn 2 là lũy thừa của 2.");
        }
        if (draft.seats() <= 0 || draft.seats() > ("SWISS_LITE".equals(lastFormat) ? 8 : finalEntrants - 1)) {
            throw new IllegalArgumentException("Số suất vượt quá số đội mà thể thức cuối có thể chọn.");
        }
        if ("DOUBLE_ELIMINATION".equals(lastFormat) && draft.seats() > 1
                && !service.CountAdvanceTeamService.isValidDECutTarget(finalEntrants, draft.seats())) {
            throw new IllegalArgumentException("Double Elimination cần số suất vào giải chính là 1 hoặc lũy thừa của 2.");
        }
        Map<String, Object> config = new java.util.LinkedHashMap<>();
        if (multi) {
            config.put("stage1Format", draft.firstFormat());
            config.put("stage2Format", draft.finalFormat());
        }
        if (draft.seats() > 1 && Set.of("SINGLE_ELIMINATION", "DOUBLE_ELIMINATION").contains(lastFormat)) {
            config.put("eloFinalCutSeats", draft.seats());
        }
        String qualifierId = "TOURNEY_" + UUID.randomUUID();
        try (Connection conn = new DBContext().getConnection()) {
            conn.setAutoCommit(false);
            try {
                lockSeries(conn, seriesId);
                BigDecimal mainImportance = lockMainDraft(conn, seriesId, mainId);
                if (draft.importance().signum() <= 0 || draft.importance().compareTo(mainImportance) >= 0) {
                    throw new IllegalArgumentException("Hệ số vòng loại phải lớn hơn 0 và nhỏ hơn hệ số giải chính.");
                }
                Map<String, Object> group = qualifierGroups(conn, mainId).stream()
                        .filter(row -> row.get("id").equals(draft.groupId())).findFirst()
                        .orElseThrow(() -> new IllegalArgumentException("Nhóm không thuộc giải chính này."));
                if (group.get("qualifierId") != null) throw new IllegalArgumentException("Nhóm đã có vòng loại.");
                insertDraft(conn, qualifierId, seriesId, draft.name(), "QUALIFIER", draft.importance(), Set.of(draft.groupId()));
                insertTeams(conn, qualifierId, seriesId, draft.groupId(), draft.teams());
                try (PreparedStatement ps = conn.prepareStatement(
                        "INSERT INTO elo_qualifiers (main_id, group_id, qualifier_id, seat_count) VALUES (?, ?, ?, ?)")) {
                    ps.setString(1, mainId); ps.setInt(2, draft.groupId()); ps.setString(3, qualifierId);
                    ps.setInt(4, draft.seats()); ps.executeUpdate();
                }
                try (PreparedStatement ps = conn.prepareStatement("""
                        UPDATE tournaments SET tournament_type=?, advancing_seats_count=?, multi_stage_config=?, status='ONGOING' WHERE id=?
                        """)) {
                    ps.setString(1, multi ? "MULTI_STAGE" : "SINGLE_STAGE");
                    ps.setInt(2, multi ? draft.stageCut() : draft.seats());
                    ps.setNString(3, config.isEmpty() ? null : controller.SetupJson.encode(config));
                    ps.setString(4, qualifierId); ps.executeUpdate();
                }
                insertStage(conn, qualifierId, 1, draft.firstFormat());
                if (multi) insertStage(conn, qualifierId, 2, draft.finalFormat());
                conn.commit();
            } catch (Exception e) {
                conn.rollback();
                throw e;
            }
        }
        clearCaches();
    }

    private void validateQualifierFormat(String format, int teams, int seats) {
        if (!Set.of("SINGLE_ELIMINATION", "DOUBLE_ELIMINATION", "ROUND_ROBIN", "GROUP_STAGE", "SWISS_LITE", "GSL").contains(format) || teams < 2
                || ("SWISS_LITE".equals(format) && teams != 16) || ("ROUND_ROBIN".equals(format) && teams > 24)) {
            throw new IllegalArgumentException("Thể thức hoặc số đội chưa hợp lệ. Swiss cần đúng 16 đội, Round Robin tối đa 24 đội.");
        }
        if ("GSL".equals(format) && java.util.stream.IntStream.of(2, 4, 8, 16, 32)
                .noneMatch(groups -> GSLStageDAO.validQualifierLayout(teams, groups, seats))) {
            throw new IllegalArgumentException("Số đội và số suất GSL phải chia được vào 2, 4, 8, 16 hoặc 32 bảng bằng nhau.");
        }
    }

    private BigDecimal lockMainDraft(Connection conn, String seriesId, String id) throws Exception {
        try (PreparedStatement ps = conn.prepareStatement("""
                SELECT e.importance FROM tournaments t WITH (UPDLOCK, HOLDLOCK)
                JOIN elo_tournament_settings e ON e.tournament_id=t.id
                WHERE t.id=? AND t.series_id=? AND t.series_event_type='MAIN' AND t.status='DRAFT'
                """)) {
            ps.setString(1, id); ps.setString(2, seriesId);
            try (ResultSet rs = ps.executeQuery()) {
                if (!rs.next()) throw new IllegalArgumentException("Giải chính không còn ở trạng thái nháp.");
                return rs.getBigDecimal(1);
            }
        }
    }

    public record MainSetup(String type, String firstFormat, String finalFormat, int advancing, String config) {}

    public void openMain(String seriesId, String mainId, MainSetup setup) throws Exception {
        try (Connection conn = new DBContext().getConnection()) {
            conn.setAutoCommit(false);
            try {
                lockSeries(conn, seriesId);
                lockMainDraft(conn, seriesId, mainId);
                List<Map<String, Object>> groups = qualifierGroups(conn, mainId);
                if (groups.isEmpty() || groups.stream().anyMatch(group -> !Boolean.TRUE.equals(group.get("closed")))) {
                    throw new IllegalArgumentException("Mỗi nhóm cần có một vòng loại đã chốt.");
                }
                List<Map<String, Object>> seats = confirmedSeats(conn, mainId);
                int count = seats.size();
                boolean multi = "MULTI_STAGE".equals(setup.type());
                validateMainSetup(setup, count, multi);
                if (seats.stream().map(seat -> seat.get("partnerId")).distinct().count() != count) {
                    throw new IllegalArgumentException("Một đội xuất hiện ở nhiều suất vòng loại.");
                }
                try (PreparedStatement ps = conn.prepareStatement("""
                        SELECT CASE WHEN EXISTS (SELECT 1 FROM matches WHERE tournament_id=?)
                          OR EXISTS (SELECT 1 FROM groups g JOIN tournament_stages s ON s.id=g.stage_id WHERE s.tournament_id=?)
                          THEN 1 ELSE 0 END
                        """)) {
                    ps.setString(1, mainId); ps.setString(2, mainId);
                    try (ResultSet rs = ps.executeQuery()) {
                        rs.next();
                        if (rs.getBoolean(1)) throw new IllegalArgumentException("Giải chính đã có bảng hoặc lịch đấu.");
                    }
                }
                List<String> existingPartners = new ArrayList<>();
                try (PreparedStatement ps = conn.prepareStatement("SELECT partner_participant_id FROM teams WHERE tournament_id=?")) {
                    ps.setString(1, mainId);
                    try (ResultSet rs = ps.executeQuery()) {
                        while (rs.next()) existingPartners.add(rs.getString(1));
                    }
                }
                if (existingPartners.isEmpty()) {
                    try (PreparedStatement ps = teamInsertStatement(conn)) {
                        int seed = 1;
                        for (Map<String, Object> seat : seats) {
                            addTeam(ps, mainId, (String) seat.get("partnerId"), (String) seat.get("name"), seed++);
                        }
                        ps.executeBatch();
                    }
                } else if (existingPartners.size() != count
                        || !new java.util.HashSet<>(existingPartners).equals(
                                seats.stream().map(seat -> seat.get("partnerId")).collect(java.util.stream.Collectors.toSet()))) {
                    throw new IllegalArgumentException("Danh sách đội hiện tại không khớp các suất đã chốt.");
                }
                saveMainStage(conn, mainId, 1, setup.firstFormat());
                if (multi) {
                    saveMainStage(conn, mainId, 2, setup.finalFormat());
                } else {
                    try (PreparedStatement ps = conn.prepareStatement("DELETE FROM tournament_stages WHERE tournament_id=? AND stage_order=2")) {
                        ps.setString(1, mainId); ps.executeUpdate();
                    }
                }
                try (PreparedStatement ps = conn.prepareStatement("""
                        UPDATE tournaments SET status='ONGOING', tournament_type=?, advancing_seats_count=?,
                            multi_stage_config=JSON_MODIFY(?, '$.eloFinalCutSeats', NULL) WHERE id=?
                        """)) {
                    ps.setString(1, setup.type());
                    ps.setInt(2, multi || "GSL".equals(setup.firstFormat()) ? setup.advancing() : 0);
                    ps.setNString(3, setup.config());
                    ps.setString(4, mainId); ps.executeUpdate();
                }
                conn.commit();
            } catch (Exception e) {
                conn.rollback();
                throw e;
            }
        }
        clearCaches();
    }

    private void validateMainSetup(MainSetup setup, int teams, boolean multi) {
        String first = setup.firstFormat();
        if (setup.config().isBlank() || (!multi && !"SINGLE_STAGE".equals(setup.type())) || teams < 2
                || !Set.of("SINGLE_ELIMINATION", "DOUBLE_ELIMINATION", "ROUND_ROBIN", "GROUP_STAGE", "SWISS_LITE", "GSL").contains(first)
                || (!multi && "GSL".equals(first))
                || ("SWISS_LITE".equals(first) && teams != 16) || ("ROUND_ROBIN".equals(first) && teams > 24)) {
            throw new IllegalArgumentException("Thể thức không phù hợp với số đội giành vé.");
        }
        int advancing = setup.advancing();
        if (multi && (advancing < 4 || advancing >= teams
                || !Set.of("SINGLE_ELIMINATION", "DOUBLE_ELIMINATION", "ROUND_ROBIN").contains(setup.finalFormat())
                || ("ROUND_ROBIN".equals(setup.finalFormat()) && advancing > 24)
                || ("SWISS_LITE".equals(first) && advancing != 8)
                || ("DOUBLE_ELIMINATION".equals(first) && !service.CountAdvanceTeamService.isValidDECutTarget(teams, advancing))
                || ("GSL".equals(first) && !service.CountAdvanceTeamService.isPowerOfTwo(advancing)))) {
            throw new IllegalArgumentException("Thể thức giai đoạn 2 hoặc số đội đi tiếp không hợp lệ.");
        }
        if ("GSL".equals(first)) validateQualifierFormat(first, teams, advancing);
    }

    private void insertStage(Connection conn, String id, int order, String format) throws Exception {
        try (PreparedStatement ps = conn.prepareStatement("""
                INSERT INTO tournament_stages (id,tournament_id,stage_order,stage_name,format,status)
                VALUES (?, ?, ?, ?, ?, 'PENDING')
                """)) {
            ps.setString(1, "STAGE_" + UUID.randomUUID()); ps.setString(2, id);
            ps.setInt(3, order); ps.setNString(4, "Stage " + order); ps.setString(5, format); ps.executeUpdate();
        }
    }

    private void saveMainStage(Connection conn, String id, int order, String format) throws Exception {
        try (PreparedStatement ps = conn.prepareStatement("UPDATE tournament_stages SET format=? WHERE tournament_id=? AND stage_order=?")) {
            ps.setString(1, format); ps.setString(2, id); ps.setInt(3, order);
            if (ps.executeUpdate() > 0) return;
        }
        insertStage(conn, id, order, format);
    }

    public void closeQualifier(String seriesId, String mainId, String qualifierId) throws Exception {
        try (Connection conn = new DBContext().getConnection()) {
            conn.setAutoCommit(false);
            try {
                lockSeries(conn, seriesId);
                lockMainDraft(conn, seriesId, mainId);
                finishQualifier(conn, qualifierId, mainId);
                conn.commit();
            } catch (Exception e) {
                conn.rollback();
                throw e;
            }
        }
        clearCaches();
    }

    public void finishQualifier(Connection conn, String qualifierId, String mainId) throws Exception {
        int stage, seats;
        try (PreparedStatement ps = conn.prepareStatement("""
                SELECT t.tournament_type, t.status, q.seat_count FROM tournaments t WITH (UPDLOCK, HOLDLOCK)
                JOIN elo_qualifiers q ON q.qualifier_id=t.id
                WHERE t.id=? AND (? IS NULL OR q.main_id=?)
                """)) {
            ps.setString(1, qualifierId); ps.setString(2, mainId); ps.setString(3, mainId);
            try (ResultSet rs = ps.executeQuery()) {
                if (!rs.next()) throw new IllegalArgumentException("Vòng loại không thuộc giải chính này.");
                if ("COMPLETED".equals(rs.getString("status"))) return;
                stage = "MULTI_STAGE".equals(rs.getString("tournament_type")) ? 2 : 1;
                seats = rs.getInt("seat_count");
            }
        }
        List<String> winners = new TournamentDAO().finalQualifierTeamIds(conn, qualifierId, stage, seats);
        if (winners.size() != seats) throw new IllegalStateException("Vòng loại chưa xác định đủ suất.");
        try (PreparedStatement ps = conn.prepareStatement("""
                INSERT INTO elo_qualifier_seats (qualifier_id, slot, partner_id, team_name)
                SELECT ?, ?, p.id, t.raw_name FROM teams t JOIN partner_participants p ON p.id=t.partner_participant_id
                JOIN elo_qualifiers q ON q.qualifier_id=t.tournament_id
                JOIN elo_series_groups g ON g.id=q.group_id AND g.series_id=p.series_id AND g.name=TRIM(p.group_name)
                WHERE t.id=? AND t.tournament_id=?
                """)) {
            int slot = 1;
            for (String winner : winners) {
                ps.setString(1, qualifierId); ps.setInt(2, slot++);
                ps.setString(3, winner); ps.setString(4, qualifierId);
                if (ps.executeUpdate() != 1) throw new IllegalStateException("Đội giành vé không còn thuộc nhóm vòng loại.");
            }
        }
        try (PreparedStatement ps = conn.prepareStatement("UPDATE tournaments SET status='COMPLETED', champion_name=NULL WHERE id=?")) {
            ps.setString(1, qualifierId); ps.executeUpdate();
        }
    }

    public static boolean isLinkedQualifier(Connection conn, String id) throws java.sql.SQLException {
        try (PreparedStatement exists = conn.prepareStatement("SELECT OBJECT_ID(N'dbo.elo_qualifiers', N'U')")) {
            try (ResultSet rs = exists.executeQuery()) {
                if (!rs.next() || rs.getObject(1) == null) return false;
            }
        }
        try (PreparedStatement ps = conn.prepareStatement("SELECT 1 FROM elo_qualifiers WHERE qualifier_id=?")) {
            ps.setString(1, id);
            try (ResultSet rs = ps.executeQuery()) { return rs.next(); }
        }
    }

    static void enableFinalCutOnReset(Connection conn, String id) throws java.sql.SQLException {
        if (!isLinkedQualifier(conn, id)) return;
        String sql = """
                UPDATE t SET multi_stage_config = JSON_MODIFY(
                    CASE WHEN ISJSON(t.multi_stage_config)=1 THEN t.multi_stage_config ELSE '{}' END,
                    '$.eloFinalCutSeats', q.seat_count)
                FROM tournaments t
                JOIN elo_qualifiers q ON q.qualifier_id=t.id
                CROSS APPLY (VALUES (CASE WHEN t.tournament_type='MULTI_STAGE' THEN 2 ELSE 1 END)) final_stage(stage_order)
                JOIN tournament_stages s ON s.tournament_id=t.id AND s.stage_order=final_stage.stage_order
                WHERE t.id=? AND q.seat_count > 1
                  AND q.seat_count < CASE WHEN final_stage.stage_order=2 THEN t.advancing_seats_count
                      ELSE (SELECT COUNT(*) FROM teams WHERE tournament_id=t.id) END
                  AND (s.format='SINGLE_ELIMINATION'
                      OR (s.format='DOUBLE_ELIMINATION' AND (q.seat_count & (q.seat_count - 1))=0))
                """;
        try (PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, id);
            ps.executeUpdate();
        }
    }

    public int qualifierSeats(String qualifierId) {
        try (Connection conn = new DBContext().getConnection();
                PreparedStatement ps = conn.prepareStatement("SELECT seat_count FROM elo_qualifiers WHERE qualifier_id=?")) {
            ps.setString(1, qualifierId);
            try (ResultSet rs = ps.executeQuery()) { return rs.next() ? rs.getInt(1) : 0; }
        } catch (Exception e) {
            throw new IllegalStateException("Không thể tải số suất vòng loại.", e);
        }
    }

    public String qualifierMainId(String qualifierId) {
        try (Connection conn = new DBContext().getConnection()) {
            if (!isLinkedQualifier(conn, qualifierId)) return null;
            try (PreparedStatement ps = conn.prepareStatement("SELECT main_id FROM elo_qualifiers WHERE qualifier_id=?")) {
                ps.setString(1, qualifierId);
                try (ResultSet rs = ps.executeQuery()) { return rs.next() ? rs.getString(1) : null; }
            }
        } catch (Exception e) {
            throw new IllegalStateException("Không thể tải giải chính liên kết.", e);
        }
    }

    public static boolean hasManagedRoster(model.Tournament tournament) {
        if (tournament == null || tournament.getSeriesId() == null
                || !Set.of("MAIN", "QUALIFIER").contains(java.util.Objects.toString(tournament.getSeriesEventType(), ""))) {
            return false;
        }
        model.Series series = new SeriesDAO().getSeriesById(tournament.getSeriesId());
        return series != null && "FIFA_ELO".equals(series.getRankingModel());
    }

    private void clearCaches() {
        SeriesDAO.clearSeriesCaches();
        TournamentDAO.clearTournamentCaches();
    }


    private void lockSeries(Connection conn, String seriesId) throws Exception {
        try (PreparedStatement ps = conn.prepareStatement("""
                SELECT id FROM series WITH (UPDLOCK, HOLDLOCK)
                WHERE id = ? AND ranking_model = 'FIFA_ELO' AND status = 'ACTIVE'
                """)) {
            ps.setString(1, seriesId);
            try (ResultSet rs = ps.executeQuery()) {
                if (!rs.next()) throw new IllegalArgumentException("Chuỗi Elo đã đóng hoặc không tồn tại.");
            }
        }
    }

    private void validateGroups(Connection conn, String seriesId, Set<Integer> groupIds) throws Exception {
        try (PreparedStatement ps = conn.prepareStatement("SELECT id FROM elo_series_groups WHERE series_id = ?")) {
            ps.setString(1, seriesId);
            Set<Integer> validGroups = new java.util.HashSet<>();
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) validGroups.add(rs.getInt(1));
            }
            if (!validGroups.containsAll(groupIds)) throw new IllegalArgumentException("Chỉ chọn nhóm thuộc chuỗi này.");
        }
    }

    private int insertDraft(Connection conn, String id, String seriesId, String name, String eventType,
            BigDecimal importance, Set<Integer> groupIds) throws Exception {
        int index;
        try (PreparedStatement ps = conn.prepareStatement(
                "SELECT COALESCE(MAX(tournament_index_in_series), 0) + 1 FROM tournaments WHERE series_id = ?")) {
            ps.setString(1, seriesId);
            try (ResultSet rs = ps.executeQuery()) {
                rs.next();
                index = rs.getInt(1);
            }
        }
        try (PreparedStatement ps = conn.prepareStatement("""
                INSERT INTO tournaments (id, series_id, name, series_event_type, tournament_index_in_series, status)
                VALUES (?, ?, ?, ?, ?, 'DRAFT')
                """)) {
            ps.setString(1, id);
            ps.setString(2, seriesId);
            ps.setNString(3, name);
            ps.setString(4, eventType);
            ps.setInt(5, index);
            ps.executeUpdate();
        }
        try (PreparedStatement ps = conn.prepareStatement(
                "INSERT INTO elo_tournament_settings (tournament_id, importance) VALUES (?, ?)")) {
            ps.setString(1, id);
            ps.setBigDecimal(2, importance);
            ps.executeUpdate();
        }
        try (PreparedStatement ps = conn.prepareStatement(
                "INSERT INTO elo_tournament_groups (tournament_id, group_id) VALUES (?, ?)")) {
            for (int groupId : groupIds) {
                ps.setString(1, id);
                ps.setInt(2, groupId);
                ps.addBatch();
            }
            ps.executeBatch();
        }
        return index;
    }

    private void insertTeams(Connection conn, String tournamentId, String seriesId, int groupId,
            Set<String> partnerIds) throws Exception {
        Map<String, String> eligible = new LinkedHashMap<>();
        try (PreparedStatement ps = conn.prepareStatement("""
                SELECT p.id, p.name FROM partner_participants p
                JOIN elo_series_groups g ON g.series_id = p.series_id AND g.name = TRIM(p.group_name)
                WHERE p.series_id = ? AND g.id = ? ORDER BY p.name, p.id
                """)) {
            ps.setString(1, seriesId);
            ps.setInt(2, groupId);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) eligible.put(rs.getString(1), rs.getString(2));
            }
        }
        if (!eligible.keySet().containsAll(partnerIds)) {
            throw new IllegalArgumentException("Các đội của giải nội bộ phải thuộc nhóm đã chọn.");
        }
        try (PreparedStatement ps = teamInsertStatement(conn)) {
            int seed = 1;
            for (String partnerId : partnerIds) addTeam(ps, tournamentId, partnerId, eligible.get(partnerId), seed++);
            ps.executeBatch();
        }
    }

    private PreparedStatement teamInsertStatement(Connection conn) throws java.sql.SQLException {
        return conn.prepareStatement("""
                INSERT INTO teams (id, tournament_id, partner_participant_id, raw_name, normalized_name, original_seed)
                VALUES (?, ?, ?, ?, ?, ?)
                """);
    }

    private void addTeam(PreparedStatement ps, String tournamentId, String partnerId, String name, int seed)
            throws java.sql.SQLException {
        ps.setString(1, "TEAM_" + UUID.randomUUID());
        ps.setString(2, tournamentId);
        ps.setString(3, partnerId);
        ps.setNString(4, name);
        ps.setNString(5, name.strip().toLowerCase(Locale.ROOT));
        ps.setInt(6, seed);
        ps.addBatch();
    }
}
