package dao;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

public class EloSeriesDAO {
    public static final int INITIAL_ELO = 1000;

    public List<Map<String, Object>> listGroups(String seriesId) throws Exception {
        String sql = """
                SELECT g.id, g.name, COUNT(p.id) AS team_count
                FROM elo_series_groups g LEFT JOIN partner_participants p ON p.series_id = g.series_id
                    AND TRIM(p.group_name) = g.name
                WHERE g.series_id = ? GROUP BY g.id, g.name ORDER BY g.id
                """;
        List<Map<String, Object>> groups = new ArrayList<>();
        try (Connection conn = new DBContext().getConnection();
                PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, seriesId);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    int id = rs.getInt("id");
                    groups.add(Map.of("id", id, "name", rs.getString("name"),
                            "teamCount", rs.getInt("team_count"), "color", (id - 1) % 6));
                }
            }
        }
        return groups;
    }

    public int countTeams(String seriesId) throws Exception {
        try (Connection conn = new DBContext().getConnection();
                PreparedStatement ps = conn.prepareStatement(
                        "SELECT COUNT(*) FROM partner_participants WHERE series_id = ?")) {
            ps.setString(1, seriesId);
            try (ResultSet rs = ps.executeQuery()) {
                rs.next();
                return rs.getInt(1);
            }
        }
    }

    public List<Map<String, Object>> listTeams(String seriesId, int groupId) throws Exception {
        String sql = """
                SELECT p.id, p.name, g.name AS group_name, g.id AS group_id, rating.elo,
                       RANK() OVER (ORDER BY rating.elo DESC) AS place
                FROM partner_participants p
                LEFT JOIN elo_series_groups g ON g.series_id = p.series_id
                    AND g.name = TRIM(p.group_name)
                OUTER APPLY (
                    SELECT TOP 1 COALESCE(s.current_elo, ?) AS elo
                    FROM series_standings s WHERE s.series_id = p.series_id AND s.partner_participant_id = p.id
                    ORDER BY s.phase_number DESC, s.updated_at DESC, s.id
                ) latest
                CROSS APPLY (SELECT COALESCE(latest.elo, ?) AS elo) rating
                WHERE p.series_id = ? AND (? = 0 OR g.id = ?)
                ORDER BY rating.elo DESC, p.name, p.id
                """;
        List<Map<String, Object>> teams = new ArrayList<>();
        try (Connection conn = new DBContext().getConnection();
                PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setInt(1, INITIAL_ELO);
            ps.setInt(2, INITIAL_ELO);
            ps.setString(3, seriesId);
            ps.setInt(4, groupId);
            ps.setInt(5, groupId);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    int id = rs.getInt("group_id");
                    String group = rs.getString("group_name");
                    teams.add(Map.of("id", rs.getString("id"), "groupId", id, "name", rs.getString("name"), "group", group == null ? "Chưa phân nhóm" : group,
                            "elo", rs.getDouble("elo"), "rank", rs.getLong("place"),
                            "color", id == 0 ? -1 : (id - 1) % 6));
                }
            }
        }
        return teams;
    }

    public void createGroup(String seriesId, String name) throws Exception {
        try (Connection conn = new DBContext().getConnection()) {
            conn.setAutoCommit(false);
            try {
                lockSeries(conn, seriesId);
                insertGroup(conn, seriesId, name);
                conn.commit();
            } catch (Exception e) {
                conn.rollback();
                throw e;
            }
        }
    }

    private void insertGroup(Connection conn, String seriesId, String name) throws Exception {
        if (name.isBlank() || name.length() > 100) {
            throw new IllegalArgumentException("Nhập tên nhóm từ 1 đến 100 ký tự.");
        }
        try (PreparedStatement ps = conn.prepareStatement("""
                INSERT INTO elo_series_groups (series_id, name) SELECT ?, ?
                WHERE NOT EXISTS (SELECT 1 FROM elo_series_groups
                    WHERE series_id = ? AND LOWER(name) = LOWER(?))
                """)) {
            ps.setString(1, seriesId);
            ps.setNString(2, name);
            ps.setString(3, seriesId);
            ps.setNString(4, name);
            if (ps.executeUpdate() == 0) throw new IllegalArgumentException("Tên nhóm đã tồn tại.");
        }
    }

    public int registerTeams(String seriesId, int groupId, String newGroupName, List<String> names) throws Exception {
        if (names.isEmpty() || names.stream().anyMatch(name -> name.length() > 255)) {
            throw new IllegalArgumentException("Nhập ít nhất một đội. Tên đội tối đa 255 ký tự.");
        }
        int added = 0;
        try (Connection conn = new DBContext().getConnection()) {
            conn.setAutoCommit(false);
            try {
                int phase = lockSeries(conn, seriesId);
                String group = null;
                if (newGroupName != null) {
                    insertGroup(conn, seriesId, newGroupName);
                    group = newGroupName;
                } else if (groupId > 0) try (PreparedStatement ps = conn.prepareStatement(
                        "SELECT name FROM elo_series_groups WHERE series_id = ? AND id = ?")) {
                    ps.setString(1, seriesId);
                    ps.setInt(2, groupId);
                    try (ResultSet rs = ps.executeQuery()) {
                        if (!rs.next()) throw new IllegalArgumentException("Chọn một nhóm của chuỗi.");
                        group = rs.getString(1);
                    }
                }
                Set<String> existing = new HashSet<>();
                try (PreparedStatement ps = conn.prepareStatement(
                        "SELECT name FROM partner_participants WHERE series_id = ?")) {
                    ps.setString(1, seriesId);
                    try (ResultSet rs = ps.executeQuery()) {
                        while (rs.next()) existing.add(rs.getString(1).strip().toLowerCase(Locale.ROOT));
                    }
                }
                try (PreparedStatement partner = conn.prepareStatement("""
                        INSERT INTO partner_participants (id, series_id, name, group_name) VALUES (?, ?, ?, ?)
                        """);
                        PreparedStatement standing = conn.prepareStatement("""
                        INSERT INTO series_standings (id, series_id, phase_number, normalized_team_name,
                            partner_participant_id, group_name, current_elo) VALUES (?, ?, ?, ?, ?, ?, ?)
                        """)) {
                    for (String name : names) {
                        if (!existing.add(name.toLowerCase(Locale.ROOT))) continue;
                        String partnerId = "PARTNER_" + UUID.randomUUID();
                        partner.setString(1, partnerId);
                        partner.setString(2, seriesId);
                        partner.setNString(3, name);
                        partner.setNString(4, group);
                        partner.executeUpdate();

                        standing.setString(1, "ST_" + UUID.randomUUID());
                        standing.setString(2, seriesId);
                        standing.setInt(3, phase);
                        standing.setNString(4, name);
                        standing.setString(5, partnerId);
                        standing.setNString(6, group);
                        standing.setInt(7, INITIAL_ELO);
                        standing.executeUpdate();
                        added++;
                    }
                }
                if (added == 0) throw new IllegalArgumentException("Các đội này đã có trong chuỗi.");
                conn.commit();
            } catch (Exception e) {
                conn.rollback();
                throw e;
            }
        }
        if (added > 0) SeriesDAO.clearSeriesCaches();
        return added;
    }

    private int lockSeries(Connection conn, String seriesId) throws Exception {
        try (PreparedStatement ps = conn.prepareStatement("""
                SELECT COALESCE(current_phase, 1) FROM series WITH (UPDLOCK, HOLDLOCK)
                WHERE id = ? AND ranking_model = 'FIFA_ELO' AND status = 'ACTIVE'
                """)) {
            ps.setString(1, seriesId);
            try (ResultSet rs = ps.executeQuery()) {
                if (!rs.next()) throw new IllegalArgumentException("Chuỗi Elo đã đóng hoặc không tồn tại.");
                return rs.getInt(1);
            }
        }
    }
}
