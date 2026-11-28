package controller;

import dao.DBContext;
import dao.ParticipantDAO;
import dao.TournamentDAO;
import jakarta.servlet.ServletException;
import jakarta.servlet.annotation.WebServlet;
import jakarta.servlet.http.HttpServlet;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import model.Team;
import model.Tournament;
import service.RollingWindowPointService;

import java.io.BufferedReader;
import java.io.IOException;
import java.io.PrintWriter;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.Types;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

/**
 * High-Performance, Unified Servlet for Match Result Updates and Bracket Advancement.
 * 100% Database-Driven with zero reliance on localStorage.
 */
@WebServlet(name = "MatchUpdateServlet", urlPatterns = {"/api/match-update", "/match-update"})
public class MatchUpdateServlet extends HttpServlet {

    @Override
    protected void doGet(HttpServletRequest request, HttpServletResponse response)
            throws ServletException, IOException {
        doPost(request, response);
    }

    @Override
    protected void doPost(HttpServletRequest request, HttpServletResponse response)
            throws ServletException, IOException {
        request.setCharacterEncoding("UTF-8");
        response.setCharacterEncoding("UTF-8");
        response.setContentType("application/json;charset=UTF-8");

        PrintWriter out = response.getWriter();

        // Support both application/json body and standard form parameters
        Map<String, String> params = extractParameters(request);

        String action = params.getOrDefault("action", "updateMatch");
        String tournamentId = params.get("tournamentId");
        if (tournamentId == null || tournamentId.trim().isEmpty()) {
            tournamentId = params.get("tourneyId");
        }

        try {
            if ("initializeTopSeedCount".equalsIgnoreCase(action)) {
                TournamentDAO dao=new TournamentDAO();
                boolean ok=tournamentId!=null && !tournamentId.trim().isEmpty() && params.get("topSeedCount")!=null
                        && dao.saveTopSeedCount(tournamentId,params.get("topSeedCount"),true);
                if(!ok) response.setStatus(HttpServletResponse.SC_BAD_REQUEST);
                out.print("{\"status\":\""+(ok?"success":"error")+"\",\"topSeedCount\":"
                        +(ok?dao.getTopSeedCount(tournamentId):"null")+"}");
                return;
            }

            if ("liveStatus".equalsIgnoreCase(action)) {
                if (tournamentId == null || tournamentId.trim().isEmpty()) {
                    response.setStatus(HttpServletResponse.SC_BAD_REQUEST);
                    out.print("{\"status\":\"error\"}");
                    return;
                }
                String branchStage = params.get("branchStage");
                String branches = branchStage == null ? "" : ",\"branchLiveStatus\":" + new TournamentDAO().getDEBranchLiveStatusJson(tournamentId.trim(), Integer.parseInt(branchStage));
                response.setHeader("Cache-Control", "no-store");
                out.print("{\"status\":\"success\",\"liveStatus\":"
                        + new TournamentDAO().getLiveStatusJson(tournamentId.trim()) + branches + "}");
                return;
            }

            if ("finishTournament".equalsIgnoreCase(action)) {
                String championName = params.get("championName");
                if (championName == null) championName = params.get("champion");
                boolean ok = handleFinishTournament(tournamentId, championName);
                if (!ok) response.setStatus(HttpServletResponse.SC_CONFLICT);
                out.print("{\"status\":\"" + (ok ? "success" : "error") + "\",\"message\":\"" + (ok ? "Đã hoàn thành giải đấu!" : "Chưa thể hoàn thành giải: hãy kiểm tra lịch đấu và kết quả các trận.") + "\"}");
                return;
            }

            if ("unlockTournament".equalsIgnoreCase(action)) {
                boolean ok = handleUnlockTournament(tournamentId);
                if (!ok) response.setStatus(HttpServletResponse.SC_CONFLICT);
                out.print("{\"status\":\"" + (ok ? "success" : "error") + "\",\"message\":\"" + (ok ? "Đã mở khóa giải đấu!" : "Lỗi mở khóa giải đấu!") + "\"}");
                return;
            }

            if ("saveStage1Status".equalsIgnoreCase(action)) {
                String stage1Status = params.get("stage1Status");
                if (stage1Status == null) stage1Status = params.get("status");
                TournamentDAO tDao = new TournamentDAO();
                boolean ok = tDao.updateTournamentStage1Status(tournamentId, stage1Status != null ? stage1Status : "LOCKED");
                out.print("{\"status\":\"" + (ok ? "success" : "error") + "\",\"message\":\"" + (ok ? "Đã cập nhật trạng thái Stage 1!" : "Lỗi cập nhật Stage 1!") + "\"}");
                return;
            }

            if ("saveStage2Teams".equalsIgnoreCase(action)) {
                String stage2TeamsJson = params.get("stage2Teams");
                if (stage2TeamsJson == null) stage2TeamsJson = params.get("teams");
                TournamentDAO tDao = new TournamentDAO();
                boolean ok = tDao.saveStage2Teams(tournamentId, stage2TeamsJson);
                out.print("{\"status\":\"" + (ok ? "success" : "error") + "\",\"message\":\"" + (ok ? "Đã lưu danh sách Vòng 2 vào CSDL!" : "Lỗi lưu Vòng 2!") + "\"}");
                return;
            }

            if ("saveMultiStageConfig".equalsIgnoreCase(action)) {
                String multiConfigJson = params.get("multiConfig");
                TournamentDAO tDao = new TournamentDAO();
                boolean ok = tDao.saveMultiStageConfig(tournamentId, multiConfigJson);
                out.print("{\"status\":\"" + (ok ? "success" : "error") + "\",\"message\":\"" + (ok ? "Đã lưu cấu hình Multi-Stage!" : "Lỗi lưu cấu hình!") + "\"}");
                return;
            }

            if ("resetFixtureResult".equals(action)) {
                try {
                    out.print(resetFixtureResult(tournamentId, params.get("matchId"),
                            params.get("team1Name"), params.get("team2Name")));
                } catch (IllegalStateException error) {
                    response.setStatus(HttpServletResponse.SC_CONFLICT);
                    out.print(SetupJson.encode(Map.of("status", "error", "message", error.getMessage())));
                }
                return;
            }

            if ("resetMatch".equalsIgnoreCase(action)) {
                String matchId = params.get("matchId");
                if (matchId == null) matchId = params.get("id");
                boolean ok = handleResetMatch(tournamentId, matchId);
                out.print("{\"status\":\"" + (ok ? "success" : "error") + "\",\"message\":\"" + (ok ? "Đã đặt lại trận đấu!" : "Lỗi đặt lại trận đấu!") + "\"}");
                return;
            }

            if ("reset".equalsIgnoreCase(action) || "resetBracket".equalsIgnoreCase(action) || "resetTournament".equalsIgnoreCase(action)) {
                int stage = parseInteger(params.get("stage")) != null ? parseInteger(params.get("stage")) : 1;
                TournamentDAO tDao = new TournamentDAO();
                Tournament tourney = tDao.getTournamentById(tournamentId);
                String fmt = (tourney != null && tourney.getFormat() != null) ? tourney.getFormat().trim().toUpperCase() : "SINGLE_ELIMINATION";

                boolean ok = false;
                if (fmt.contains("GSL")) {
                    ok = new dao.GSLStageDAO().resetBracketMatches(tournamentId, stage);
                } else if (fmt.contains("DOUBLE")) {
                    ok = new dao.DoubleEliminationDAO().resetBracketMatches(tournamentId, stage);
                } else if (fmt.contains("ROUND") || fmt.contains("ROBIN")) {
                    ok = new dao.RoundRobinDAO().resetBracketMatches(tournamentId, stage);
                } else if (fmt.contains("SWISS")) {
                    ok = new dao.SwissSystemDAO().resetBracketMatches(tournamentId, stage);
                } else if (fmt.contains("GROUP")) {
                    ok = new dao.GroupStageDAO().resetBracketMatches(tournamentId, stage);
                } else {
                    ok = new dao.SingleEliminationDAO().resetBracketMatches(tournamentId, stage);
                }

                out.print("{\"status\":\"" + (ok ? "success" : "error") + "\",\"message\":\"" + (ok ? "Đã đặt lại toàn bộ giải đấu!" : "Lỗi khi đặt lại giải đấu!") + "\"}");
                return;
            }

            // Default: updateMatch
            String matchId = params.get("matchId");
            if (matchId == null) matchId = params.get("id");

            Integer score1 = parseInteger(params.get("score1"));
            if (score1 == null) score1 = parseInteger(params.get("team1Score"));

            Integer score2 = parseInteger(params.get("score2"));
            if (score2 == null) score2 = parseInteger(params.get("team2Score"));

            Integer penalty1 = parseInteger(params.get("penalty1"));
            Integer penalty2 = parseInteger(params.get("penalty2"));

            String winnerFlag = params.get("winner");
            if (winnerFlag == null) winnerFlag = params.get("winnerId");

            String team1Name = params.get("team1Name");
            String team2Name = params.get("team2Name");
            String groupIdParam = params.get("groupId");
            if (groupIdParam == null) groupIdParam = params.get("group");

            MatchUpdateResult result = handleUpdateMatch(tournamentId, matchId, score1, score2, penalty1, penalty2, winnerFlag, team1Name, team2Name, parseInteger(params.get("stage")), groupIdParam);

            if (result.success) {
                out.print("{"
                        + "\"status\":\"success\","
                        + "\"resetDependants\":" + result.resetDependants + ","
                        + "\"winnerChanged\":" + result.winnerChanged + ","
                        + "\"message\":\"Cập nhật kết quả thành công!\","
                        + "\"matchId\":\"" + escapeJson(result.matchId) + "\","
                        + "\"winnerId\":\"" + escapeJson(result.winnerId != null ? result.winnerId : "") + "\","
                        + "\"winnerName\":\"" + escapeJson(result.winnerName != null ? result.winnerName : "") + "\","
                        + "\"loserId\":\"" + escapeJson(result.loserId != null ? result.loserId : "") + "\","
                        + "\"nextMatchId\":\"" + escapeJson(result.nextMatchId != null ? result.nextMatchId : "") + "\","
                        + "\"nextSlot\":\"" + escapeJson(result.nextSlot != null ? result.nextSlot : "") + "\","
                        + "\"loserNextMatchId\":\"" + escapeJson(result.loserNextMatchId != null ? result.loserNextMatchId : "") + "\","
                        + "\"loserNextSlot\":\"" + escapeJson(result.loserNextSlot != null ? result.loserNextSlot : "") + "\""
                        + (result.matchesJson != null ? ",\"matchesData\":" + result.matchesJson : "")
                        + "}");
            } else {
                out.print("{\"status\":\"error\",\"message\":\"" + escapeJson(result.errorMessage) + "\"}");
            }

        } catch (Exception e) {
            e.printStackTrace();
            out.print("{\"status\":\"error\",\"message\":\"Lỗi server: " + escapeJson(e.getMessage()) + "\"}");
        }
    }

    public static class MatchUpdateResult {
        public boolean success;
        public boolean resetDependants;
        public boolean winnerChanged;
        public String errorMessage = "";
        public String matchId = "";
        public String winnerId = null;
        public String winnerName = null;
        public String loserId = null;
        public String nextMatchId = null;
        public String nextSlot = null;
        public String loserNextMatchId = null;
        public String loserNextSlot = null;
        public String matchesJson = null;
    }

    /**
     * Core Database Operation: Updates match score, resolves winner/loser, advances bracket, and recalculates group stats.
     */
    public MatchUpdateResult handleUpdateMatch(String tournamentId, String matchId, Integer score1, Integer score2,
                                              Integer penalty1, Integer penalty2, String winnerFlag,
                                              String team1Name, String team2Name) {
        return handleUpdateMatch(tournamentId, matchId, score1, score2, penalty1, penalty2, winnerFlag, team1Name, team2Name, 1, null);
    }

    public MatchUpdateResult handleUpdateMatch(String tournamentId, String matchId, Integer score1, Integer score2,
                                              Integer penalty1, Integer penalty2, String winnerFlag,
                                              String team1Name, String team2Name, Integer stage) {
        return handleUpdateMatch(tournamentId, matchId, score1, score2, penalty1, penalty2, winnerFlag, team1Name, team2Name, stage, null);
    }

    public MatchUpdateResult handleUpdateMatch(String tournamentId, String matchId, Integer score1, Integer score2,
                                              Integer penalty1, Integer penalty2, String winnerFlag,
                                              String team1Name, String team2Name, Integer stage, String groupHint) {
        int maxRetries = 5;
        MatchUpdateResult lastResult = null;

        for (int attempt = 1; attempt <= maxRetries; attempt++) {
            lastResult = executeUpdateMatchAttempt(tournamentId, matchId, score1, score2, penalty1, penalty2,
                    winnerFlag, team1Name, team2Name, stage, groupHint);

            if (lastResult.success) {
                return lastResult;
            }

            // Check if error is a SQL deadlock error (code 1205 or deadlock victim message)
            if (lastResult.errorMessage != null && (
                    lastResult.errorMessage.toLowerCase().contains("deadlock") ||
                    lastResult.errorMessage.contains("1205")
            )) {
                if (attempt < maxRetries) {
                    try {
                        // Exponential jitter backoff (50ms to 200ms)
                        Thread.sleep(50 + (long) (Math.random() * 150));
                    } catch (InterruptedException ignore) {}
                    continue; // Retry!
                }
            } else {
                // Non-deadlock error -> return immediately
                return lastResult;
            }
        }

        return (lastResult != null) ? lastResult : new MatchUpdateResult();
    }

    private MatchUpdateResult executeUpdateMatchAttempt(String tournamentId, String matchId, Integer score1, Integer score2,
                                                       Integer penalty1, Integer penalty2, String winnerFlag,
                                                       String team1Name, String team2Name, Integer stage, String groupHint) {
        MatchUpdateResult res = new MatchUpdateResult();
        if (matchId == null || matchId.trim().isEmpty()) {
            res.errorMessage = "Thiếu matchId!";
            return res;
        }

        int currentStage = (stage != null && stage > 0) ? stage : 1;
        String activeFormat = new TournamentDAO().getStageFormat(tournamentId, currentStage);
        if (activeFormat != null && activeFormat.toUpperCase().contains("SWISS")) {
            dao.SwissSystemDAO swiss = new dao.SwissSystemDAO();
            res.success = score1 != null && score2 != null
                    && swiss.saveMatchScore(tournamentId,currentStage,matchId,score1,score2,winnerFlag,team1Name,team2Name);
            res.matchId=matchId;
            res.errorMessage = res.success ? "" : "Không thể sửa kết quả Swiss. Hãy kiểm tra tỷ số và trạng thái khóa stage.";
            res.matchesJson=swiss.getMatchesJsonForFrontend(tournamentId,currentStage);
            return res;
        }
        String mIdClean = matchId.trim();
        String lastPart = mIdClean;
        int lastUnderscore = mIdClean.lastIndexOf('_');
        if (lastUnderscore != -1 && lastUnderscore < mIdClean.length() - 1) {
            lastPart = mIdClean.substring(lastUnderscore + 1);
        }

        DBContext db = new DBContext();

        try (Connection conn = db.getConnection()) {
            conn.setAutoCommit(false);

            TournamentDAO.assertStage2Ready(conn,tournamentId,currentStage);
            if(currentStage>1) {
                try(PreparedStatement ps=conn.prepareStatement("SELECT 1 FROM matches m WITH (NOLOCK) JOIN tournament_stages s WITH (NOLOCK) ON s.id=m.stage_id AND s.tournament_id=m.tournament_id WHERE m.id=? AND m.tournament_id=? AND s.stage_order=?")) {
                    ps.setString(1,matchId);ps.setString(2,tournamentId);ps.setInt(3,currentStage);
                    try(ResultSet rs=ps.executeQuery()){if(!rs.next())throw new IllegalStateException("Nhánh Stage 2 đã thay đổi. Vui lòng tải lại trang.");}
                }
            }

            boolean hasValidTourneyId = (tournamentId != null && !tournamentId.trim().isEmpty() && !"demo".equalsIgnoreCase(tournamentId.trim()));

            String selectSql = "SELECT m.*, "
                    + "t1.raw_name AS t1_name, t2.raw_name AS t2_name "
                    + "FROM matches m WITH (NOLOCK) "
                    + "LEFT JOIN teams t1 WITH (NOLOCK) ON m.team1_id = t1.id "
                    + "LEFT JOIN teams t2 WITH (NOLOCK) ON m.team2_id = t2.id "
                    + "WHERE (m.id = ? OR m.id = ? OR m.id LIKE '%[_]' + ? OR m.id LIKE '%[_]UB[_]' + ? OR m.id LIKE '%[_]LB[_]' + ? OR m.id LIKE '%[_]GF[_]' + ? "
                    + "OR m.id LIKE '%[_]S1[_]' + ? OR m.id LIKE '%[_]S2[_]' + ? "
                    + "OR m.match_code = ? OR m.match_code = 'Match #' + ? OR CAST(m.match_order AS VARCHAR) = ? OR CAST(m.match_order AS VARCHAR) = ?)"
                    + (hasValidTourneyId ? " AND m.tournament_id = ?" : "");

            String dbMatchId = null;
            String resolvedTourneyId = tournamentId;
            String stageId = null;
            String groupId = null;
            String team1Id = null;
            String team2Id = null;
            String t1Name = team1Name;
            String t2Name = team2Name;
            String nextMatchId = null;
            String nextSlot = null;
            String loserNextMatchId = null;
            String loserNextSlot = null;

            // 1. Try EXACT MATCH by match ID first!
            String exactSql = "SELECT m.*, t1.raw_name AS t1_name, t2.raw_name AS t2_name "
                    + "FROM matches m WITH (NOLOCK) "
                    + "LEFT JOIN teams t1 WITH (NOLOCK) ON m.team1_id = t1.id "
                    + "LEFT JOIN teams t2 WITH (NOLOCK) ON m.team2_id = t2.id "
                    + "WHERE (m.id = ? OR m.id = ?)"
                    + (hasValidTourneyId ? " AND m.tournament_id = ?" : "");

            try (PreparedStatement psExact = conn.prepareStatement(exactSql)) {
                psExact.setString(1, mIdClean);
                psExact.setString(2, (hasValidTourneyId ? (tournamentId.trim() + "_" + mIdClean) : mIdClean));
                if (hasValidTourneyId) {
                    psExact.setString(3, tournamentId.trim());
                }
                try (ResultSet rs = psExact.executeQuery()) {
                    if (rs.next()) {
                        dbMatchId = rs.getString("id");
                        resolvedTourneyId = rs.getString("tournament_id");
                        stageId = rs.getString("stage_id");
                        groupId = rs.getString("group_id");
                        team1Id = rs.getString("team1_id");
                        team2Id = rs.getString("team2_id");
                        if (t1Name == null) t1Name = rs.getString("t1_name");
                        if (t2Name == null) t2Name = rs.getString("t2_name");
                        nextMatchId = rs.getString("next_match_id");
                        nextSlot = rs.getString("next_slot");
                        loserNextMatchId = rs.getString("loser_next_match_id");
                        loserNextSlot = rs.getString("loser_next_slot");
                    }
                }
            }

            // 2. Try match with group filter if groupHint provided
            if (dbMatchId == null && groupHint != null && !groupHint.trim().isEmpty()) {
                String grpClean = groupHint.trim();
                String groupMatchSql = "SELECT m.*, t1.raw_name AS t1_name, t2.raw_name AS t2_name "
                        + "FROM matches m WITH (NOLOCK) "
                        + "LEFT JOIN groups g WITH (NOLOCK) ON (m.group_id = g.id OR m.group_id = g.group_name) "
                        + "LEFT JOIN teams t1 WITH (NOLOCK) ON m.team1_id = t1.id "
                        + "LEFT JOIN teams t2 WITH (NOLOCK) ON m.team2_id = t2.id "
                        + "WHERE (g.id = ? OR g.group_name = ? OR m.group_id = ? OR m.group_id LIKE '%' + ? + '%') "
                        + "AND (m.match_code = ? OR m.match_code = 'Match #' + ? OR CAST(m.match_order AS VARCHAR) = ? OR m.id LIKE '%[_]' + ?) "
                        + (hasValidTourneyId ? " AND m.tournament_id = ?" : "")
                        + " ORDER BY CASE WHEN m.id = ? THEN 0 ELSE 1 END";
                try (PreparedStatement psGrp = conn.prepareStatement(groupMatchSql)) {
                    psGrp.setString(1, grpClean);
                    psGrp.setString(2, grpClean);
                    psGrp.setString(3, grpClean);
                    psGrp.setString(4, grpClean);
                    psGrp.setString(5, mIdClean);
                    psGrp.setString(6, lastPart);
                    psGrp.setString(7, mIdClean);
                    psGrp.setString(8, mIdClean);
                    if (hasValidTourneyId) {
                        psGrp.setString(9, tournamentId.trim());
                        psGrp.setString(10, mIdClean);
                    } else {
                        psGrp.setString(9, mIdClean);
                    }
                    try (ResultSet rs = psGrp.executeQuery()) {
                        if (rs.next()) {
                            dbMatchId = rs.getString("id");
                            resolvedTourneyId = rs.getString("tournament_id");
                            stageId = rs.getString("stage_id");
                            groupId = rs.getString("group_id");
                            team1Id = rs.getString("team1_id");
                            team2Id = rs.getString("team2_id");
                            if (t1Name == null) t1Name = rs.getString("t1_name");
                            if (t2Name == null) t2Name = rs.getString("t2_name");
                            nextMatchId = rs.getString("next_match_id");
                            nextSlot = rs.getString("next_slot");
                            loserNextMatchId = rs.getString("loser_next_match_id");
                            loserNextSlot = rs.getString("loser_next_slot");
                        }
                    }
                }
            }

            // 3. Fallback to match_order or suffix ONLY IF exact match not found
            if (dbMatchId == null) {
                String fallbackSql = "SELECT m.*, t1.raw_name AS t1_name, t2.raw_name AS t2_name "
                        + "FROM matches m WITH (NOLOCK) "
                        + "LEFT JOIN teams t1 WITH (NOLOCK) ON m.team1_id = t1.id "
                        + "LEFT JOIN teams t2 WITH (NOLOCK) ON m.team2_id = t2.id "
                        + "WHERE (m.match_code = ? OR m.match_code = 'Match #' + ? OR CAST(m.match_order AS VARCHAR) = ? OR m.id LIKE '%[_]' + ?) "
                        + (hasValidTourneyId ? " AND m.tournament_id = ?" : "")
                        + " ORDER BY CASE WHEN m.id = ? THEN 0 ELSE 1 END";

                try (PreparedStatement psSel = conn.prepareStatement(fallbackSql)) {
                    psSel.setString(1, mIdClean);
                    psSel.setString(2, lastPart);
                    psSel.setString(3, mIdClean);
                    psSel.setString(4, mIdClean);
                    if (hasValidTourneyId) {
                        psSel.setString(5, tournamentId.trim());
                        psSel.setString(6, mIdClean);
                    } else {
                        psSel.setString(5, mIdClean);
                    }
                    try (ResultSet rs = psSel.executeQuery()) {
                        if (rs.next()) {
                            dbMatchId = rs.getString("id");
                            resolvedTourneyId = rs.getString("tournament_id");
                            stageId = rs.getString("stage_id");
                            groupId = rs.getString("group_id");
                            team1Id = rs.getString("team1_id");
                            team2Id = rs.getString("team2_id");
                            if (t1Name == null) t1Name = rs.getString("t1_name");
                            if (t2Name == null) t2Name = rs.getString("t2_name");
                            nextMatchId = rs.getString("next_match_id");
                            nextSlot = rs.getString("next_slot");
                            loserNextMatchId = rs.getString("loser_next_match_id");
                            loserNextSlot = rs.getString("loser_next_slot");
                        }
                    }
                }
            }

            if (dbMatchId == null) {
                res.errorMessage = "Không tìm thấy trận đấu trong CSDL: " + mIdClean;
                conn.rollback();
                return res;
            }

            // 2. Resolve team IDs if missing but names are present
            if ((team1Id == null || team2Id == null) && resolvedTourneyId != null) {
                ParticipantDAO pDao = new ParticipantDAO();
                List<Team> tourneyTeams = pDao.getTeamsByTournamentId(resolvedTourneyId);
                if (tourneyTeams != null) {
                    for (Team tm : tourneyTeams) {
                        if (team1Id == null && t1Name != null && matchesName(t1Name, tm)) {
                            team1Id = tm.getId();
                        }
                        if (team2Id == null && t2Name != null && matchesName(t2Name, tm)) {
                            team2Id = tm.getId();
                        }
                    }
                }
            }

            // 3. Determine Winner and Loser IDs
            String winnerId = null;
            String loserId = null;
            String winnerName = null;

            if (winnerFlag != null && !winnerFlag.trim().isEmpty()) {
                String wf = winnerFlag.trim();
                if ("draw".equalsIgnoreCase(wf) || "hoa".equalsIgnoreCase(wf) || "0".equals(wf) || "none".equalsIgnoreCase(wf)) {
                    winnerId = null;
                    loserId = null;
                    winnerName = null;
                } else if ("team1".equalsIgnoreCase(wf) || "1".equals(wf)) {
                    winnerId = team1Id;
                    loserId = team2Id;
                    winnerName = t1Name;
                } else if ("team2".equalsIgnoreCase(wf) || "2".equals(wf)) {
                    winnerId = team2Id;
                    loserId = team1Id;
                    winnerName = t2Name;
                } else if (wf.equals(team1Id)) {
                    winnerId = team1Id;
                    loserId = team2Id;
                    winnerName = t1Name;
                } else if (wf.equals(team2Id)) {
                    winnerId = team2Id;
                    loserId = team1Id;
                    winnerName = t2Name;
                }
            }

            // If winner not explicitly selected, derive from scores
            if (winnerId == null && score1 != null && score2 != null) {
                if (score1 > score2) {
                    winnerId = team1Id;
                    loserId = team2Id;
                    winnerName = t1Name;
                } else if (score2 > score1) {
                    winnerId = team2Id;
                    loserId = team1Id;
                    winnerName = t2Name;
                } else if (penalty1 != null && penalty2 != null) {
                    if (penalty1 > penalty2) {
                        winnerId = team1Id;
                        loserId = team2Id;
                        winnerName = t1Name;
                    } else if (penalty2 > penalty1) {
                        winnerId = team2Id;
                        loserId = team1Id;
                        winnerName = t2Name;
                    }
                }
            }

            boolean isDoubleElimination = false;
            boolean linkedFormat = false;
            String matchFormat = null;
            int resolvedStageOrder = 1;
            String previousWinner = null;
            String currentTourneyStatus = null;
            if (resolvedTourneyId != null) {
                try (PreparedStatement psLock = conn.prepareStatement("SELECT status FROM tournaments WITH (UPDLOCK, HOLDLOCK) WHERE id = ?")) {
                    psLock.setString(1, resolvedTourneyId);
                    try (ResultSet rsLock = psLock.executeQuery()) {
                        if (rsLock.next()) currentTourneyStatus = rsLock.getString(1);
                    }
                }
            }
            try (PreparedStatement ps = conn.prepareStatement("""
                    SELECT COALESCE(m.winner_id, CASE
                               WHEN m.status IN ('FINISHED','COMPLETED','DONE') THEN
                                   CASE WHEN m.score1 > m.score2 THEN m.team1_id
                                        WHEN m.score2 > m.score1 THEN m.team2_id
                                        WHEN m.penalty1 > m.penalty2 THEN m.team1_id
                                        WHEN m.penalty2 > m.penalty1 THEN m.team2_id END END),
                           COALESCE(s.format,m.bracket_type), s.stage_order, m.stage_id,
                           a.raw_name, b.raw_name, m.team1_id, m.team2_id
                    FROM matches m WITH (UPDLOCK,HOLDLOCK)
                    LEFT JOIN tournament_stages s ON s.id=m.stage_id AND s.tournament_id=m.tournament_id
                    LEFT JOIN teams a ON a.id=m.team1_id
                    LEFT JOIN teams b ON b.id=m.team2_id
                    WHERE m.id=? AND m.tournament_id=?
                    """)) {
                ps.setString(1, dbMatchId); ps.setString(2, resolvedTourneyId);
                try (ResultSet rs = ps.executeQuery()) {
                    if (rs.next()) {
                        previousWinner = rs.getString(1);
                        String format = rs.getString(2);
                        matchFormat = format;
                        isDoubleElimination = "DOUBLE_ELIMINATION".equalsIgnoreCase(format);
                        linkedFormat = isDoubleElimination || "GSL".equalsIgnoreCase(format)
                                || "SINGLE_ELIMINATION".equalsIgnoreCase(format)
                                || "MAIN".equalsIgnoreCase(format) || "THIRD_PLACE".equalsIgnoreCase(format);
                        if (rs.getObject(3) != null) resolvedStageOrder = rs.getInt(3);
                        stageId = rs.getString(4);
                        if (linkedFormat && (team1Id == null || team2Id == null
                                || !team1Id.equals(rs.getString(7)) || !team2Id.equals(rs.getString(8))
                                || (team1Name != null && !team1Name.trim().equalsIgnoreCase(rs.getString(5)))
                                || (team2Name != null && !team2Name.trim().equalsIgnoreCase(rs.getString(6))))) {
                            throw new IllegalStateException("Hai đội trong trận đã thay đổi. Vui lòng tải lại trang.");
                        }
                    } else {
                        throw new IllegalStateException("Trận đấu đã thay đổi. Vui lòng tải lại trang.");
                    }
                }
            }
            if (resolvedStageOrder != currentStage) {
                throw new IllegalStateException("Trận đấu không thuộc stage đang mở. Vui lòng tải lại trang.");
            }
            TournamentDAO.assertStageEditable(conn, resolvedTourneyId, resolvedStageOrder);
            if (isDoubleElimination && (team1Id == null || team2Id == null || team1Id.equals(team2Id) || winnerId == null)) {
                throw new IllegalStateException("Trận DE cần đủ hai đội và một đội thắng hợp lệ.");
            }
            boolean winnerChanged = !java.util.Objects.equals(previousWinner, winnerId);
            boolean resetDependants = linkedFormat && previousWinner != null && winnerChanged;
            if (resetDependants) {
                dao.DoubleEliminationDAO.resetLinkedMatches(conn, resolvedTourneyId, stageId, dbMatchId);
            }

            // 4. Update match in matches table
            String matchStatus = (score1 != null && score2 != null) ? "FINISHED" : ((team1Id != null && team2Id != null) ? "READY" : "PENDING");
            String updateSql = "UPDATE matches SET "
                    + "team1_id = ?, team2_id = ?, score1 = ?, score2 = ?, penalty1 = ?, penalty2 = ?, "
                    + "winner_id = ?, loser_id = ?, status = ? "
                    + "WHERE id = ?";

            try (PreparedStatement psUp = conn.prepareStatement(updateSql)) {
                if (team1Id != null) psUp.setString(1, team1Id); else psUp.setNull(1, Types.VARCHAR);
                if (team2Id != null) psUp.setString(2, team2Id); else psUp.setNull(2, Types.VARCHAR);
                if (score1 != null) psUp.setInt(3, score1); else psUp.setNull(3, Types.INTEGER);
                if (score2 != null) psUp.setInt(4, score2); else psUp.setNull(4, Types.INTEGER);
                if (penalty1 != null) psUp.setInt(5, penalty1); else psUp.setNull(5, Types.INTEGER);
                if (penalty2 != null) psUp.setInt(6, penalty2); else psUp.setNull(6, Types.INTEGER);
                if (winnerId != null) psUp.setString(7, winnerId); else psUp.setNull(7, Types.VARCHAR);
                if (loserId != null) psUp.setString(8, loserId); else psUp.setNull(8, Types.VARCHAR);
                psUp.setString(9, matchStatus);
                psUp.setString(10, dbMatchId);
                psUp.executeUpdate();
            }

            // 5. Advance Winner to next_match_id (Exact Match Priority!)
            if ((!linkedFormat || winnerChanged) && winnerId != null && nextMatchId != null && !nextMatchId.trim().isEmpty() && resolvedTourneyId != null) {
                String nextClean = nextMatchId.trim();
                String slotCol = ("SLOT_2".equalsIgnoreCase(nextSlot) || "2".equals(nextSlot)) ? "team2_id" : "team1_id";
                String otherSlotCol = slotCol.equals("team1_id") ? "team2_id" : "team1_id";

                String exactAdvSql = "UPDATE matches SET " + slotCol + " = ?, "
                        + "status = CASE WHEN (" + otherSlotCol + " IS NOT NULL) THEN 'READY' ELSE status END "
                        + "WHERE tournament_id = ? AND id = ?";
                int updatedCount = 0;
                try (PreparedStatement psAdvExact = conn.prepareStatement(exactAdvSql)) {
                    psAdvExact.setString(1, winnerId);
                    psAdvExact.setString(2, resolvedTourneyId);
                    psAdvExact.setString(3, nextClean);
                    updatedCount = psAdvExact.executeUpdate();
                }

                if (updatedCount == 0) {
                    String advSql = "UPDATE matches SET " + slotCol + " = ?, "
                            + "status = CASE WHEN (" + otherSlotCol + " IS NOT NULL) THEN 'READY' ELSE status END "
                            + "WHERE tournament_id = ? AND (id LIKE '%[_]' + ? OR match_code = ?)"
                            + (groupId != null ? " AND (group_id = ? OR group_id LIKE '%' + ? + '%')" : "");
                    try (PreparedStatement psAdv = conn.prepareStatement(advSql)) {
                        psAdv.setString(1, winnerId);
                        psAdv.setString(2, resolvedTourneyId);
                        psAdv.setString(3, nextClean);
                        psAdv.setString(4, nextClean);
                        if (groupId != null) {
                            psAdv.setString(5, groupId);
                            psAdv.setString(6, groupId);
                        }
                        psAdv.executeUpdate();
                    }
                }
            }

            // 6. Advance Loser to loser_next_match_id (Double Elimination Lower Bracket Drop - Exact Match Priority!)
            if ((!linkedFormat || winnerChanged) && loserId != null && loserNextMatchId != null && !loserNextMatchId.trim().isEmpty() && resolvedTourneyId != null) {
                String dropClean = loserNextMatchId.trim();
                String slotCol = ("SLOT_2".equalsIgnoreCase(loserNextSlot) || "2".equals(loserNextSlot)) ? "team2_id" : "team1_id";
                String otherSlotCol = slotCol.equals("team1_id") ? "team2_id" : "team1_id";

                String exactDropSql = "UPDATE matches SET " + slotCol + " = ?, "
                        + "status = CASE WHEN (" + otherSlotCol + " IS NOT NULL) THEN 'READY' ELSE status END "
                        + "WHERE tournament_id = ? AND id = ?";
                int droppedCount = 0;
                try (PreparedStatement psDropExact = conn.prepareStatement(exactDropSql)) {
                    psDropExact.setString(1, loserId);
                    psDropExact.setString(2, resolvedTourneyId);
                    psDropExact.setString(3, dropClean);
                    droppedCount = psDropExact.executeUpdate();
                }

                if (droppedCount == 0) {
                    String dropSql = "UPDATE matches SET " + slotCol + " = ?, "
                            + "status = CASE WHEN (" + otherSlotCol + " IS NOT NULL) THEN 'READY' ELSE status END "
                            + "WHERE tournament_id = ? AND (id LIKE '%[_]' + ? OR match_code = ?)"
                            + (groupId != null ? " AND (group_id = ? OR group_id LIKE '%' + ? + '%')" : "");
                    try (PreparedStatement psDrop = conn.prepareStatement(dropSql)) {
                        psDrop.setString(1, loserId);
                        psDrop.setString(2, resolvedTourneyId);
                        psDrop.setString(3, dropClean);
                        psDrop.setString(4, dropClean);
                        if (groupId != null) {
                            psDrop.setString(5, groupId);
                            psDrop.setString(6, groupId);
                        }
                        psDrop.executeUpdate();
                    }
                }
            }

            // 7. Update Group Standings if match belongs to a Group
            if (groupId != null && !groupId.trim().isEmpty()) {
                updateGroupTableStandings(conn, groupId);
            }

            // 8. Auto-advance tournament status to ONGOING if currently DRAFT / INCOMING
            if (resolvedTourneyId != null && (currentTourneyStatus == null || "DRAFT".equalsIgnoreCase(currentTourneyStatus) || "INCOMING".equalsIgnoreCase(currentTourneyStatus))) {
                try (PreparedStatement psTourn = conn.prepareStatement(
                        "UPDATE tournaments SET status = 'ONGOING' WHERE id = ? AND (status IS NULL OR status = 'DRAFT' OR status = 'INCOMING')")) {
                    psTourn.setString(1, resolvedTourneyId);
                    psTourn.executeUpdate();
                } catch (Exception ignore) {}
            }

            if (isDoubleElimination) {
                new dao.DoubleEliminationDAO().syncByeAdvancementsInDB(conn, resolvedTourneyId, resolvedStageOrder);
            }
            conn.commit();

            res.success = true;
            res.resetDependants = resetDependants;
            res.winnerChanged = winnerChanged;
            res.matchId = dbMatchId;
            res.winnerId = winnerId;
            res.winnerName = winnerName;
            res.loserId = loserId;
            res.nextMatchId = nextMatchId;
            res.nextSlot = nextSlot;
            res.loserNextMatchId = loserNextMatchId;
            res.loserNextSlot = loserNextSlot;

            // Clear in-memory caches to reflect new match state immediately
            RollingWindowPointService.clearAllCaches();
            TournamentDAO.clearTournamentCaches();

            if (isDoubleElimination || resetDependants) {
                try {
                    res.matchesJson = fixtureSnapshot(resolvedTourneyId, resolvedStageOrder, matchFormat);
                } catch (Exception ignore) {}
            }

        } catch (Exception e) {
            e.printStackTrace();
            String errMsg = e.getMessage();
            if (e.getCause() != null && e.getCause().getMessage() != null) {
                errMsg = errMsg + " (" + e.getCause().getMessage() + ")";
            }
            res.errorMessage = "Database error: " + errMsg;
        }

        return res;
    }

    /**
     * Resets a match: clears score, winner, loser and resets status to PENDING/READY.
     */
    private String resetFixtureResult(String tournamentId, String matchId, String team1Name, String team2Name) throws Exception {
        if (tournamentId == null || matchId == null || matchId.isBlank()) {
            throw new IllegalStateException("Không tìm thấy trận đấu.");
        }
        String format;
        int stage;
        try (Connection conn = new DBContext().getConnection()) {
            conn.setAutoCommit(false);
            try {
                try (PreparedStatement lock = conn.prepareStatement(
                        "SELECT id FROM dbo.tournaments WITH (UPDLOCK,HOLDLOCK) WHERE id=?")) {
                    lock.setString(1, tournamentId);
                    try (ResultSet row = lock.executeQuery()) {
                        if (!row.next()) throw new IllegalStateException("Không tìm thấy giải đấu.");
                    }
                }
                if (dao.LeagueSeasonResultDAO.isClosedTournament(conn, tournamentId)) {
                    throw new IllegalStateException("Mùa League đã chốt.");
                }
                String groupId;
                String stageId;
                int round;
                try (PreparedStatement query = conn.prepareStatement("""
                        SELECT COALESCE(s.stage_order, 1), m.group_id, m.stage_id, m.round_number,
                               COALESCE(s.format, m.bracket_type) AS format, a.raw_name, b.raw_name
                        FROM dbo.matches m
                        LEFT JOIN dbo.tournament_stages s ON s.id=m.stage_id AND s.tournament_id=m.tournament_id
                        JOIN dbo.teams a ON a.id=m.team1_id
                        JOIN dbo.teams b ON b.id=m.team2_id
                        WHERE m.id=? AND m.tournament_id=? AND ISNULL(m.is_bye,0)=0
                          AND m.team1_id IS NOT NULL AND m.team2_id IS NOT NULL
                          AND m.status IN ('COMPLETED','FINISHED','DONE')
                          AND m.score1 IS NOT NULL AND m.score2 IS NOT NULL
                          AND (s.format IN ('SINGLE_ELIMINATION','DOUBLE_ELIMINATION','ROUND_ROBIN',
                                            'GROUP_STAGE','GSL','SWISS','SWISS_LITE')
                            OR (m.stage_id IS NULL AND m.bracket_type IN ('MAIN','ROUND_ROBIN','THIRD_PLACE','SWISS')))
                        """)) {
                    query.setString(1, matchId);
                    query.setString(2, tournamentId);
                    try (ResultSet row = query.executeQuery()) {
                        if (!row.next()) throw new IllegalStateException("Không tìm thấy kết quả trận có thể reset.");
                        if ((team1Name != null && !team1Name.trim().equalsIgnoreCase(row.getString(6)))
                                || (team2Name != null && !team2Name.trim().equalsIgnoreCase(row.getString(7)))) {
                            throw new IllegalStateException("Hai đội trong trận đã thay đổi. Vui lòng tải lại trang.");
                        }
                        stage = row.getInt(1);
                        groupId = row.getString(2);
                        stageId = row.getString(3);
                        round = row.getInt(4);
                        format = row.getString(5);
                    }
                }
                TournamentDAO.assertStageEditable(conn, tournamentId, stage);
                if ("DOUBLE_ELIMINATION".equals(format)) {
                    new dao.DoubleEliminationDAO().resetMatchAndDependants(conn, tournamentId, stageId, matchId);
                } else {
                    if (format.startsWith("SWISS")) {
                        dao.SwissSystemDAO.invalidateLaterRounds(conn, tournamentId, stage, round);
                    } else if ("SINGLE_ELIMINATION".equals(format) || "GSL".equals(format)
                            || "MAIN".equals(format) || "THIRD_PLACE".equals(format)) {
                        dao.DoubleEliminationDAO.resetLinkedMatches(conn, tournamentId, stageId, matchId);
                    }
                    try (PreparedStatement clear = conn.prepareStatement("""
                            UPDATE dbo.matches SET score1=NULL, score2=NULL, penalty1=NULL, penalty2=NULL,
                                winner_id=NULL, loser_id=NULL, status='READY' WHERE id=? AND tournament_id=?
                            """)) {
                        clear.setString(1, matchId);
                        clear.setString(2, tournamentId);
                        clear.executeUpdate();
                    }
                    if ("GROUP_STAGE".equals(format)) recalculateGroupStandings(conn, groupId);
                }
                conn.commit();
            } catch (Exception error) {
                conn.rollback();
                throw error;
            }
        }
        RollingWindowPointService.clearAllCaches();
        return "{\"status\":\"success\",\"format\":" + SetupJson.encode(format)
                + ",\"matchesData\":" + fixtureSnapshot(tournamentId, stage, format) + "}";
    }

    private String fixtureSnapshot(String tournamentId, int stage, String format) {
        return switch (format) {
            case "DOUBLE_ELIMINATION" -> new dao.DoubleEliminationDAO()
                    .getMatchesJsonForFrontend(tournamentId, stage, true);
            case "GSL" -> new dao.GSLStageDAO().getMatchesJsonForFrontend(tournamentId, stage);
            case "SWISS", "SWISS_LITE" -> new dao.SwissSystemDAO().getMatchesJsonForFrontend(tournamentId, stage);
            case "ROUND_ROBIN" -> new dao.RoundRobinDAO().getMatchesJsonForFrontend(tournamentId, stage);
            case "GROUP_STAGE" -> new dao.GroupStageDAO().getMatchesJsonForFrontend(tournamentId, stage);
            default -> new dao.SingleEliminationDAO().getMatchesJsonForFrontend(tournamentId, stage);
        };
    }

    public boolean handleResetMatch(String tournamentId, String matchId) {
        int maxRetries = 5;
        for (int attempt = 1; attempt <= maxRetries; attempt++) {
            boolean ok = executeResetMatchAttempt(tournamentId, matchId);
            if (ok) return true;
            try {
                Thread.sleep(50 + (long) (Math.random() * 150));
            } catch (InterruptedException ignore) {}
        }
        return false;
    }

    private boolean executeResetMatchAttempt(String tournamentId, String matchId) {
        if (matchId == null || matchId.trim().isEmpty()) return false;
        String mIdClean = matchId.trim();
        String lastPart = mIdClean;
        int lastUnderscore = mIdClean.lastIndexOf('_');
        if (lastUnderscore != -1 && lastUnderscore < mIdClean.length() - 1) {
            lastPart = mIdClean.substring(lastUnderscore + 1);
        }

        String selectSql = "SELECT id, tournament_id, team1_id, team2_id, next_match_id, next_slot, loser_next_match_id, loser_next_slot, group_id "
                + "FROM matches WITH (NOLOCK) WHERE ("
                + "id = ? OR id = ? OR id LIKE '%[_]' + ? OR id LIKE '%[_]UB[_]' + ? OR id LIKE '%[_]LB[_]' + ? OR id LIKE '%[_]GF[_]' + ? "
                + "OR id LIKE '%[_]S1[_]' + ? OR id LIKE '%[_]S2[_]' + ? OR match_code = ? OR match_code = 'Match #' + ? "
                + "OR CAST(match_order AS VARCHAR) = ? OR CAST(match_order AS VARCHAR) = ?)"
                + (tournamentId != null && !tournamentId.trim().isEmpty() ? " AND tournament_id = ?" : "");

        DBContext db = new DBContext();
        try (Connection conn = db.getConnection()) {
            conn.setAutoCommit(false);
            try(PreparedStatement ps=conn.prepareStatement("SELECT s.stage_order FROM matches m LEFT JOIN tournament_stages s ON s.id=m.stage_id AND s.tournament_id=m.tournament_id WHERE m.id=? AND m.tournament_id=?")) {
                ps.setString(1,mIdClean);ps.setString(2,tournamentId);
                try(ResultSet rs=ps.executeQuery()) {
                    if(rs.next()) TournamentDAO.assertStageEditable(conn,tournamentId,Math.max(1, rs.getInt(1)));
                    else if(mIdClean.startsWith("M_")) return false;
                }
            }
            // Swiss results affect subsequent pairings. Use the explicit round reset API.
            try (PreparedStatement ps=conn.prepareStatement("SELECT 1 FROM matches WHERE id=? AND tournament_id=? AND bracket_type='SWISS'")) {
                ps.setString(1,mIdClean);ps.setString(2,tournamentId);
                try(ResultSet rs=ps.executeQuery()) { if(rs.next()) { conn.rollback(); return false; } }
            }
            // Full DE match IDs must not fall through ambiguous numeric-suffix lookup.
            if (tournamentId != null && !tournamentId.trim().isEmpty()) {
                try (PreparedStatement psLock = conn.prepareStatement("SELECT id FROM tournaments WITH (UPDLOCK, HOLDLOCK) WHERE id = ?")) {
                    psLock.setString(1, tournamentId.trim());
                    try (ResultSet rsLock = psLock.executeQuery()) { /* serialize per tournament */ }
                }
            }
            try (PreparedStatement ps = conn.prepareStatement("SELECT m.stage_id, s.format FROM matches m WITH (NOLOCK) JOIN tournament_stages s WITH (NOLOCK) ON s.id = m.stage_id WHERE m.id = ? AND m.tournament_id = ?")) {
                ps.setString(1, mIdClean); ps.setString(2, tournamentId);
                try (ResultSet rs = ps.executeQuery()) {
                    if (rs.next() && "DOUBLE_ELIMINATION".equalsIgnoreCase(rs.getString(2))) {
                        new dao.DoubleEliminationDAO().resetMatchAndDependants(conn, tournamentId, rs.getString(1), mIdClean);
                        conn.commit();
                        RollingWindowPointService.clearAllCaches();
                        return true;
                    }
                }
            }


            String dbMatchId = null;
            String resolvedTourneyId = tournamentId;
            String team1Id = null;
            String team2Id = null;
            String nextMatchId = null;
            String nextSlot = null;
            String loserNextMatchId = null;
            String loserNextSlot = null;
            String groupId = null;

            try (PreparedStatement psSel = conn.prepareStatement(selectSql)) {
                psSel.setString(1, mIdClean);
                psSel.setString(2, lastPart);
                psSel.setString(3, lastPart);
                psSel.setString(4, lastPart);
                psSel.setString(5, lastPart);
                psSel.setString(6, lastPart);
                psSel.setString(7, lastPart);
                psSel.setString(8, lastPart);
                psSel.setString(9, mIdClean);
                psSel.setString(10, lastPart);
                psSel.setString(11, lastPart);
                psSel.setString(12, mIdClean);
                if (tournamentId != null && !tournamentId.trim().isEmpty()) {
                    psSel.setString(13, tournamentId.trim());
                }
                try (ResultSet rs = psSel.executeQuery()) {
                    if (rs.next()) {
                        dbMatchId = rs.getString("id");
                        resolvedTourneyId = rs.getString("tournament_id");
                        team1Id = rs.getString("team1_id");
                        team2Id = rs.getString("team2_id");
                        nextMatchId = rs.getString("next_match_id");
                        nextSlot = rs.getString("next_slot");
                        loserNextMatchId = rs.getString("loser_next_match_id");
                        loserNextSlot = rs.getString("loser_next_slot");
                        groupId = rs.getString("group_id");
                    }
                }
            }

            if (dbMatchId == null) {
                conn.rollback();
                return false;
            }

            try (PreparedStatement stageQuery = conn.prepareStatement(
                    "SELECT COALESCE(s.stage_order, 1) FROM matches m LEFT JOIN tournament_stages s ON s.id=m.stage_id WHERE m.id=?")) {
                stageQuery.setString(1, dbMatchId);
                try (ResultSet rs = stageQuery.executeQuery()) {
                    if (!rs.next()) return false;
                    TournamentDAO.assertStageEditable(conn, resolvedTourneyId, rs.getInt(1));
                }
            }
            String newStatus = (team1Id != null && team2Id != null) ? "READY" : "PENDING";
            String updateSql = "UPDATE matches SET score1 = NULL, score2 = NULL, penalty1 = NULL, penalty2 = NULL, "
                    + "winner_id = NULL, loser_id = NULL, status = ? WHERE id = ?";
            try (PreparedStatement psUp = conn.prepareStatement(updateSql)) {
                psUp.setString(1, newStatus);
                psUp.setString(2, dbMatchId);
                psUp.executeUpdate();
            }

            // If advanced winner was propagated, clear it from next match
            if (nextMatchId != null && !nextMatchId.trim().isEmpty() && resolvedTourneyId != null) {
                String nextClean = nextMatchId.trim();
                String nextLast = nextClean;
                int nIdx = nextClean.lastIndexOf('_');
                if (nIdx != -1 && nIdx < nextClean.length() - 1) {
                    nextLast = nextClean.substring(nIdx + 1);
                }

                String slotCol = ("SLOT_2".equalsIgnoreCase(nextSlot) || "2".equals(nextSlot)) ? "team2_id" : "team1_id";
                String clearAdvSql = "UPDATE matches SET " + slotCol + " = NULL, status = 'PENDING' "
                        + "WHERE tournament_id = ? AND ("
                        + "id = ? OR id = ? OR id LIKE '%[_]' + ? OR id LIKE '%[_]UB[_]' + ? OR id LIKE '%[_]LB[_]' + ? OR id LIKE '%[_]GF[_]' + ? "
                        + "OR id LIKE '%[_]S1[_]' + ? OR id LIKE '%[_]S2[_]' + ? OR match_code = ? OR match_code = 'Match #' + ? "
                        + "OR CAST(match_order AS VARCHAR) = ? OR CAST(match_order AS VARCHAR) = ?)";
                try (PreparedStatement psClear = conn.prepareStatement(clearAdvSql)) {
                    psClear.setString(1, resolvedTourneyId);
                    psClear.setString(2, nextClean);
                    psClear.setString(3, nextLast);
                    psClear.setString(4, nextLast);
                    psClear.setString(5, nextLast);
                    psClear.setString(6, nextLast);
                    psClear.setString(7, nextLast);
                    psClear.setString(8, nextLast);
                    psClear.setString(9, nextLast);
                    psClear.setString(10, nextClean);
                    psClear.setString(11, nextLast);
                    psClear.setString(12, nextLast);
                    psClear.setString(13, nextClean);
                    psClear.executeUpdate();
                }
            }

            // If loser was dropped to loser bracket, clear it
            if (loserNextMatchId != null && !loserNextMatchId.trim().isEmpty() && resolvedTourneyId != null) {
                String dropClean = loserNextMatchId.trim();
                String dropLast = dropClean;
                int dIdx = dropClean.lastIndexOf('_');
                if (dIdx != -1 && dIdx < dropClean.length() - 1) {
                    dropLast = dropClean.substring(dIdx + 1);
                }

                String slotCol = ("SLOT_2".equalsIgnoreCase(loserNextSlot) || "2".equals(loserNextSlot)) ? "team2_id" : "team1_id";
                String clearDropSql = "UPDATE matches SET " + slotCol + " = NULL, status = 'PENDING' "
                        + "WHERE tournament_id = ? AND ("
                        + "id = ? OR id = ? OR id LIKE '%[_]' + ? OR id LIKE '%[_]UB[_]' + ? OR id LIKE '%[_]LB[_]' + ? OR id LIKE '%[_]GF[_]' + ? "
                        + "OR id LIKE '%[_]S1[_]' + ? OR id LIKE '%[_]S2[_]' + ? OR match_code = ? OR match_code = 'Match #' + ? "
                        + "OR CAST(match_order AS VARCHAR) = ? OR CAST(match_order AS VARCHAR) = ?)";
                try (PreparedStatement psClearDrop = conn.prepareStatement(clearDropSql)) {
                    psClearDrop.setString(1, resolvedTourneyId);
                    psClearDrop.setString(2, dropClean);
                    psClearDrop.setString(3, dropLast);
                    psClearDrop.setString(4, dropLast);
                    psClearDrop.setString(5, dropLast);
                    psClearDrop.setString(6, dropLast);
                    psClearDrop.setString(7, dropLast);
                    psClearDrop.setString(8, dropLast);
                    psClearDrop.setString(9, dropLast);
                    psClearDrop.setString(10, dropClean);
                    psClearDrop.setString(11, dropLast);
                    psClearDrop.setString(12, dropLast);
                    psClearDrop.setString(13, dropClean);
                    psClearDrop.executeUpdate();
                }
            }

            if (groupId != null && !groupId.trim().isEmpty()) {
                updateGroupTableStandings(conn, groupId);
            }

            conn.commit();
            RollingWindowPointService.clearAllCaches();
            return true;
        } catch (Exception e) {
            e.printStackTrace();
            return false;
        }
    }

    /**
     * Completes a tournament and records champion name in database.
     */
    public boolean handleFinishTournament(String tournamentId, String championName) {
        return retryTournamentTransition(() -> finishTournamentAttempt(tournamentId, championName), "Cannot finish tournament and save standings");
    }

    private boolean finishTournamentAttempt(String tournamentId, String championName) throws Exception {
        if (tournamentId == null || tournamentId.trim().isEmpty()) return false;
        try(Connection conn=new DBContext().getConnection()) {
            conn.setAutoCommit(false);
            boolean multi;
            try(PreparedStatement ps=conn.prepareStatement("SELECT tournament_type FROM tournaments WITH (UPDLOCK,HOLDLOCK) WHERE id=?")) {
                ps.setQueryTimeout(20);
                ps.setString(1,tournamentId);try(ResultSet rs=ps.executeQuery()){if(!rs.next())return false;multi="MULTI_STAGE".equalsIgnoreCase(rs.getString(1));}
            }
            if(multi) {
                TournamentDAO.assertStage2Ready(conn,tournamentId,2);
            }
            if (!hasCompleteFinalSchedule(conn, tournamentId, multi)) return false;
            if (!RollingWindowPointService.getInstance().refreshForTournamentTransition(conn, tournamentId, "COMPLETED")) return false;
            try(PreparedStatement ps=conn.prepareStatement("UPDATE tournaments SET status='COMPLETED',champion_name=COALESCE(?,champion_name) WHERE id=?")) {
                ps.setString(1,championName==null || championName.trim().isEmpty()?null:championName.trim());ps.setString(2,tournamentId);ps.executeUpdate();
            }
            conn.commit();RollingWindowPointService.clearAllCaches();TournamentDAO.clearTournamentCaches();return true;
        }
    }

    private boolean retryTournamentTransition(java.util.concurrent.Callable<Boolean> operation, String message) {
        for (int attempt = 1; attempt <= 5; attempt++) {
            try { return operation.call(); }
            catch (Exception failure) {
                RollingWindowPointService.clearAllCaches();
                boolean transientLock = false;
                for (Throwable cause = failure; cause != null; cause = cause.getCause()) {
                    if (cause instanceof java.sql.SQLException) {
                        java.sql.SQLException sql = (java.sql.SQLException) cause;
                        transientLock = sql.getErrorCode() == 1205 || sql.getErrorCode() == 1222 || "40001".equals(sql.getSQLState());
                        if (transientLock) break;
                    }
                }
                if (!transientLock || attempt == 5) {
                    java.util.logging.Logger.getLogger(MatchUpdateServlet.class.getName()).log(java.util.logging.Level.WARNING, message, failure);
                    return false;
                }
                // A deadlock victim was rolled back when its connection closed; retry the whole transaction.
                try { Thread.sleep(java.util.concurrent.ThreadLocalRandom.current().nextInt(50, 201)); }
                catch (InterruptedException interrupted) { Thread.currentThread().interrupt(); return false; }
            }
        }
        return false;
    }

    /** Validate persisted results under tournament/match locks before committing completion. */
    private boolean hasCompleteFinalSchedule(Connection conn, String tournamentId, boolean multi) throws java.sql.SQLException {
        int stage = multi ? 2 : 1;
        String format;
        try (PreparedStatement ps = conn.prepareStatement("SELECT format FROM tournament_stages WHERE tournament_id=? AND stage_order=?")) {
            ps.setString(1, tournamentId); ps.setInt(2, stage);
            try (ResultSet rs = ps.executeQuery()) {
                if (!rs.next() || rs.getString(1) == null) return false;
                format = rs.getString(1).trim().toUpperCase(java.util.Locale.ROOT);
            }
        }
        int participants;
        String participantSql = multi
                ? "SELECT COUNT(*) FROM tournaments t CROSS APPLY OPENJSON(t.stage2_teams) j WHERE t.id=?"
                : "SELECT COUNT(*) FROM teams WHERE tournament_id=?";
        try (PreparedStatement ps = conn.prepareStatement(participantSql)) {
            ps.setString(1, tournamentId);
            try (ResultSet rs = ps.executeQuery()) { rs.next(); participants = rs.getInt(1); }
        }
        if (participants < 2) return false;
        boolean allowDraw = "ROUND_ROBIN".equals(format) || "GROUP_STAGE".equals(format);
        int realMatches = 0;
        boolean hasGrandFinal = false;
        Map<Integer, Integer> rounds = new HashMap<>();
        java.util.Set<String> scheduledTeams = new java.util.HashSet<>();
        // Completion only reads scores. Shared serializable locks protect validation while
        // allowing the standings calculator to read through its independent connection.
        // UPDLOCK could escalate to a table X lock and block that same calculation.
        String sql = "SELECT m.*, a.id AS valid_team1, b.id AS valid_team2 FROM matches m WITH (HOLDLOCK) "
                + "LEFT JOIN tournament_stages s ON s.id=m.stage_id AND s.tournament_id=m.tournament_id "
                + "LEFT JOIN teams a ON a.id=m.team1_id AND a.tournament_id=m.tournament_id "
                + "LEFT JOIN teams b ON b.id=m.team2_id AND b.tournament_id=m.tournament_id "
                + "WHERE m.tournament_id=? AND (s.stage_order=? OR (m.stage_id IS NULL AND ?=1))";
        try (PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setQueryTimeout(20);
            ps.setString(1, tournamentId); ps.setInt(2, stage); ps.setInt(3, stage);
            try (ResultSet rs = ps.executeQuery()) {
                while (rs.next()) {
                    String status = rs.getString("status");
                    if (!("FINISHED".equalsIgnoreCase(status) || "COMPLETED".equalsIgnoreCase(status) || "DONE".equalsIgnoreCase(status))) return false;
                    String first = rs.getString("valid_team1"), second = rs.getString("valid_team2"), winner = rs.getString("winner_id");
                    if ((rs.getString("team1_id") != null && first == null) || (rs.getString("team2_id") != null && second == null)) return false;
                    if (first != null) scheduledTeams.add(first);
                    if (second != null) scheduledTeams.add(second);
                    if (rs.getBoolean("is_bye")) {
                        // A resolved BYE can have one entrant or be an empty bracket node; never two real opponents.
                        if (first != null && second != null) return false;
                        String survivor = first != null ? first : second;
                        if (!java.util.Objects.equals(survivor, winner)) return false;
                        continue;
                    }
                    if (first == null || second == null || first.equals(second)) return false;
                    Integer score1 = (Integer) rs.getObject("score1"), score2 = (Integer) rs.getObject("score2");
                    if (score1 == null || score2 == null || score1 < 0 || score2 < 0) return false;
                    String expectedWinner;
                    if (!score1.equals(score2)) expectedWinner = score1 > score2 ? first : second;
                    else if (allowDraw) expectedWinner = null;
                    else {
                        Integer penalty1 = (Integer) rs.getObject("penalty1"), penalty2 = (Integer) rs.getObject("penalty2");
                        if (penalty1 == null || penalty2 == null || penalty1 < 0 || penalty2 < 0 || penalty1.equals(penalty2)
                                || format.contains("SWISS")) return false;
                        expectedWinner = penalty1 > penalty2 ? first : second;
                    }
                    if (!java.util.Objects.equals(expectedWinner, winner)) return false;
                    realMatches++;
                    rounds.merge(rs.getInt("round_number"), 1, Integer::sum);
                    if ("GRAND_FINAL".equalsIgnoreCase(rs.getString("bracket_type"))) hasGrandFinal = true;
                }
            }
        }
        if (realMatches == 0 || scheduledTeams.size() != participants) return false;
        // Also reject a partially generated schedule whose existing games all happen to be finished.
        if ("SINGLE_ELIMINATION".equals(format)) return realMatches >= participants - 1;
        if ("DOUBLE_ELIMINATION".equals(format)) return hasGrandFinal && realMatches >= 2L * participants - 2;
        if ("ROUND_ROBIN".equals(format)) return realMatches >= (long) participants * (participants - 1) / 2;
        if (format.contains("SWISS")) {
            return participants == 16 && realMatches == 33 && rounds.size() == 5
                    && rounds.getOrDefault(1,0) == 8 && rounds.getOrDefault(2,0) == 8 && rounds.getOrDefault(3,0) == 8
                    && rounds.getOrDefault(4,0) == 6 && rounds.getOrDefault(5,0) == 3;
        }
        return "GSL".equals(format) || "GROUP_STAGE".equals(format);
    }

    public boolean handleUnlockTournament(String tournamentId) {
        return retryTournamentTransition(() -> unlockTournamentAttempt(tournamentId), "Cannot unlock tournament and save standings");
    }

    private boolean unlockTournamentAttempt(String tournamentId) throws Exception {
        if (tournamentId == null || tournamentId.trim().isEmpty()) return false;
        try (Connection conn = new DBContext().getConnection()) {
            conn.setAutoCommit(false);
            boolean league;
            try (PreparedStatement ps = conn.prepareStatement("SELECT s.ranking_model FROM tournaments t WITH (UPDLOCK,HOLDLOCK) "
                    + "LEFT JOIN series s ON s.id=t.series_id WHERE t.id=?")) {
                ps.setString(1, tournamentId.trim());
                try (ResultSet rs = ps.executeQuery()) {
                    if (!rs.next()) return false;
                    league = "LEAGUE_SYSTEM".equals(rs.getString(1));
                }
            }
            if (league && dao.LeagueSeasonResultDAO.isClosedTournament(conn, tournamentId.trim())) return false;
            if (!RollingWindowPointService.getInstance().refreshForTournamentTransition(conn, tournamentId.trim(), "ONGOING")) return false;
            try (PreparedStatement ps = conn.prepareStatement("UPDATE tournaments SET status='ONGOING',champion_name=NULL WHERE id=?")) {
                ps.setString(1, tournamentId.trim()); ps.executeUpdate();
            }
            conn.commit();
            RollingWindowPointService.clearAllCaches();
            return true;
        }
    }

    /**
     * Recalculates stats and standings for all teams in a group based on finished matches.
     */
    public static void updateGroupTableStandings(Connection conn, String groupId) {
        try {
            recalculateGroupStandings(conn, groupId);
        } catch (Exception e) {
            System.err.println("[MatchUpdateServlet] updateGroupTableStandings error: " + e.getMessage());
        }
    }

    private static void recalculateGroupStandings(Connection conn, String groupId) throws java.sql.SQLException {
        if (groupId == null || groupId.trim().isEmpty()) return;
        // Check if group_teams table actually has rows for this groupId
        String checkSql = "SELECT TOP 1 1 FROM group_teams WITH (NOLOCK) WHERE group_id = ?";
        try (PreparedStatement psCheck = conn.prepareStatement(checkSql)) {
            psCheck.setString(1, groupId.trim());
            try (ResultSet rsCheck = psCheck.executeQuery()) {
                if (!rsCheck.next()) {
                    return; // Not a group table (e.g. GSL bracket), skip to avoid locking!
                }
            }
        }

        // Recalculate stats for each group_team
        String calcSql = "UPDATE gt SET "
                + "gt.matches_played = ISNULL(stats.mp, 0), "
                + "gt.wins = ISNULL(stats.w, 0), "
                + "gt.draws = ISNULL(stats.d, 0), "
                + "gt.losses = ISNULL(stats.l, 0), "
                + "gt.goals_scored = ISNULL(stats.gf, 0), "
                + "gt.goals_conceded = ISNULL(stats.ga, 0), "
                + "gt.goal_difference = ISNULL(stats.gf, 0) - ISNULL(stats.ga, 0), "
                + "gt.points = ISNULL(stats.pts, 0) "
                + "FROM group_teams gt "
                + "LEFT JOIN ("
                + "  SELECT t_id, "
                + "         COUNT(*) AS mp, "
                + "         SUM(CASE WHEN is_win = 1 THEN 1 ELSE 0 END) AS w, "
                + "         SUM(CASE WHEN is_draw = 1 THEN 1 ELSE 0 END) AS d, "
                + "         SUM(CASE WHEN is_loss = 1 THEN 1 ELSE 0 END) AS l, "
                + "         SUM(gf) AS gf, "
                + "         SUM(ga) AS ga, "
                + "         SUM(CASE WHEN is_win = 1 THEN 3 WHEN is_draw = 1 THEN 1 ELSE 0 END) AS pts "
                + "  FROM ("
                + "    SELECT team1_id AS t_id, score1 AS gf, score2 AS ga, "
                + "           CASE WHEN score1 > score2 THEN 1 ELSE 0 END AS is_win, "
                + "           CASE WHEN score1 = score2 THEN 1 ELSE 0 END AS is_draw, "
                + "           CASE WHEN score1 < score2 THEN 1 ELSE 0 END AS is_loss "
                + "    FROM matches WITH (NOLOCK) WHERE group_id = ? AND status = 'FINISHED' AND score1 IS NOT NULL AND score2 IS NOT NULL "
                + "    UNION ALL "
                + "    SELECT team2_id AS t_id, score2 AS gf, score1 AS ga, "
                + "           CASE WHEN score2 > score1 THEN 1 ELSE 0 END AS is_win, "
                + "           CASE WHEN score2 = score1 THEN 1 ELSE 0 END AS is_draw, "
                + "           CASE WHEN score2 < score1 THEN 1 ELSE 0 END AS is_loss "
                + "    FROM matches WITH (NOLOCK) WHERE group_id = ? AND status = 'FINISHED' AND score1 IS NOT NULL AND score2 IS NOT NULL "
                + "  ) sub GROUP BY t_id"
                + ") stats ON gt.team_id = stats.t_id "
                + "WHERE gt.group_id = ?";

        try (PreparedStatement psCalc = conn.prepareStatement(calcSql)) {
            psCalc.setString(1, groupId);
            psCalc.setString(2, groupId);
            psCalc.setString(3, groupId);
            psCalc.executeUpdate();
        }

        // Update rank_in_group based on points, goal_difference, goals_scored
        String rankSql = "WITH RankedGroup AS ("
                + "  SELECT id, ROW_NUMBER() OVER ("
                + "    ORDER BY points DESC, goal_difference DESC, goals_scored DESC, seed_in_group ASC"
                + "  ) AS new_rank "
                + "  FROM group_teams WHERE group_id = ?"
                + ") "
                + "UPDATE gt SET gt.rank_in_group = rg.new_rank "
                + "FROM group_teams gt JOIN RankedGroup rg ON gt.id = rg.id";

        try (PreparedStatement psRank = conn.prepareStatement(rankSql)) {
            psRank.setString(1, groupId);
            psRank.executeUpdate();
        }
    }

    private boolean matchesName(String name, Team tm) {
        if (name == null || tm == null) return false;
        String n = name.trim().toLowerCase();
        if (tm.getId() != null && String.valueOf(tm.getId()).trim().toLowerCase().equals(n)) return true;
        if (tm.getName() != null && tm.getName().trim().toLowerCase().equals(n)) return true;
        if (tm.getRawName() != null && tm.getRawName().trim().toLowerCase().equals(n)) return true;
        if (tm.getNormalizedName() != null && tm.getNormalizedName().trim().toLowerCase().equals(n)) return true;
        return false;
    }

    private Integer parseInteger(String val) {
        if (val == null || val.trim().isEmpty()) return null;
        try {
            return Integer.parseInt(val.trim());
        } catch (Exception e) {
            return null;
        }
    }

    private String escapeJson(String s) {
        if (s == null) return "";
        return s.replace("\\", "\\\\").replace("\"", "\\\"").replace("\n", "\\n").replace("\r", "\\r");
    }

    private Map<String, String> extractParameters(HttpServletRequest request) {
        Map<String, String> map = new HashMap<>();

        // 1. Get standard query & form parameters
        for (Map.Entry<String, String[]> entry : request.getParameterMap().entrySet()) {
            if (entry.getValue() != null && entry.getValue().length > 0) {
                map.put(entry.getKey(), entry.getValue()[0]);
            }
        }

        // 2. Fallback: Parse application/json payload if body contains JSON
        String contentType = request.getContentType();
        if (contentType != null && contentType.toLowerCase().contains("application/json")) {
            try {
                StringBuilder sb = new StringBuilder();
                try (BufferedReader reader = request.getReader()) {
                    String line;
                    while ((line = reader.readLine()) != null) {
                        sb.append(line);
                    }
                }
                String jsonStr = sb.toString().trim();
                if (jsonStr.startsWith("{") && jsonStr.endsWith("}")) {
                    parseSimpleJsonMap(jsonStr, map);
                }
            } catch (Exception ignore) {}
        }

        return map;
    }

    private void parseSimpleJsonMap(String json, Map<String, String> map) {
        String content = json.substring(1, json.length() - 1);
        String[] pairs = content.split(",(?=(?:[^\"]*\"[^\"]*\")*[^\"]*$)");
        for (String pair : pairs) {
            String[] kv = pair.split(":(?=(?:[^\"]*\"[^\"]*\")*[^\"]*$)");
            if (kv.length == 2) {
                String k = kv[0].trim().replace("\"", "");
                String v = kv[1].trim().replace("\"", "");
                if (!"null".equalsIgnoreCase(v)) {
                    map.put(k, v);
                }
            }
        }
    }
}
