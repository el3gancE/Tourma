package controller;

import dao.ParticipantDAO;
import dao.SeriesDAO;
import dao.SeriesConfigurationTemplateDAO;
import dao.TournamentDAO;
import jakarta.servlet.ServletException;
import jakarta.servlet.annotation.WebServlet;
import jakarta.servlet.http.HttpServlet;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import model.PartnerParticipant;
import model.Series;
import model.Team;
import model.Tournament;

/**
 * Controller Servlet for Step 3: Sub-Tournament Teams Management
 * Pattern: /rolling/tournament-teams
 */
@WebServlet(name = "RollingTournamentTeamsServlet", urlPatterns = {"/rolling/tournament-teams"})
public class RollingTournamentTeamsServlet extends HttpServlet {

    @Override
    protected void doGet(HttpServletRequest request, HttpServletResponse response)
            throws ServletException, IOException {

        String tournamentId = request.getParameter("id");
        if (tournamentId == null || tournamentId.trim().isEmpty()) {
            tournamentId = request.getParameter("tournamentId");
        }

        if ("partner-picker".equals(request.getParameter("view"))) {
            renderPartnerPicker(request, response, tournamentId);
            return;
        }

        String copiedFromParam = request.getParameter("copiedFrom");
        if (copiedFromParam != null && !copiedFromParam.trim().isEmpty()
                && !new TournamentDAO().canCopyTournamentConfig(copiedFromParam, tournamentId)) {
            response.sendError(HttpServletResponse.SC_BAD_REQUEST, "Chỉ được sao chép cấu hình từ giải khác trong cùng Series.");
            return;
        }

        SeriesDAO seriesDAO = new SeriesDAO();
        ParticipantDAO participantDAO = new ParticipantDAO();

        String advSeatsParam = request.getParameter("advancingSeatsCount");
        if (advSeatsParam == null || advSeatsParam.trim().isEmpty()) {
            advSeatsParam = request.getParameter("advanceCount");
        }
        int advSeats = 0;
        if (advSeatsParam != null && !advSeatsParam.trim().isEmpty()) {
            try {
                advSeats = Integer.parseInt(advSeatsParam.trim());
            } catch (Exception ignore) {}
        }

        String fmt = request.getParameter("format");
        if (fmt == null || fmt.trim().isEmpty()) fmt = request.getParameter("selectedFormat");
        String tType = request.getParameter("tournamentType");
        if (tType == null || tType.trim().isEmpty()) tType = request.getParameter("selectedTournamentType");
        if (tType == null || tType.trim().isEmpty()) tType = request.getParameter("tournamentType");
        if (tType == null || tType.trim().isEmpty()) tType = request.getParameter("type");

        String s1F = request.getParameter("stage1Format");
        String s2F = request.getParameter("stage2Format");

        String tierName = request.getParameter("tierName");
        if (tierName == null || tierName.trim().isEmpty()) {
            tierName = request.getParameter("selectedTierName");
        }
        if (tierName == null || tierName.trim().isEmpty()) {
            tierName = request.getParameter("tier");
        }

        if (tournamentId != null && tierName != null && !tierName.trim().isEmpty()) {
            new TournamentDAO().updateTournamentTier(tournamentId.trim(), tierName.trim());
        }

        if (tournamentId != null && ((fmt != null && !fmt.trim().isEmpty()) || advSeats > 0)) {
            if (!new TournamentDAO().updateTournamentFormatAndType(tournamentId.trim(), fmt, tType, s1F, s2F, advSeats, request.getParameter("multiConfig"))) {
                response.sendError(409, "Không lưu được cấu hình. Stage đã có trận không thể đổi cấu trúc.");
                return;
            }
        }

        if (copiedFromParam != null && !copiedFromParam.trim().isEmpty() && tournamentId != null && !tournamentId.trim().isEmpty()) {
            if (!new TournamentDAO().copyPointsConfigFromTournament(copiedFromParam.trim(), tournamentId.trim(), request.getParameter("multiConfig") == null)) {
                response.sendError(409, "Không thể lưu cấu hình sao chép.");
                return;
            }
        }

        Tournament tournament = null;
        if (tournamentId != null && !tournamentId.trim().isEmpty()) {
            tournament = new TournamentDAO().getTournamentById(tournamentId.trim(), false);
        }

        if (tournament == null) {
            response.sendRedirect(request.getContextPath() + "/my-series");
            return;
        }

        String seriesId = tournament.getSeriesId();
        Series series = null;
        if (seriesId != null && !seriesId.trim().isEmpty()) {
            series = seriesDAO.getSeriesById(seriesId);
        }

        List<Team> currentTeams = participantDAO.getTeamsByTournamentId(tournament.getId());
        request.setAttribute("tournament", tournament);
        request.setAttribute("setupTournament", tournament);
        request.setAttribute("series", series);
        request.setAttribute("setupSeries", series);
        request.setAttribute("currentTeams", currentTeams);
        if (series != null && "ROLLING_WINDOW".equals(series.getRankingModel())) {
            request.setAttribute("setupTemplatesAvailable", true);
            request.setAttribute("setupTemplateTeamDefault", currentTeams.size());
            try {
                request.setAttribute("setupAppliedTemplate", new SeriesConfigurationTemplateDAO().getApplied(tournament.getId()));
            } catch (Exception e) {
                throw new ServletException("Cannot read applied setup template", e);
            }
        }
        request.getRequestDispatcher("/common/rolling/rolling-tournament-teams.jsp").forward(request, response);
    }

    private void renderPartnerPicker(HttpServletRequest request, HttpServletResponse response, String tournamentId)
            throws ServletException, IOException {
        Tournament tournament = getTournamentByIdSafe(tournamentId);
        if (tournament == null || tournament.getSeriesId() == null || tournament.getSeriesId().isBlank()) {
            response.sendError(HttpServletResponse.SC_NOT_FOUND);
            return;
        }
        String seriesId = tournament.getSeriesId();
        SeriesDAO seriesDAO = new SeriesDAO();
        Series series = seriesDAO.getSeriesById(seriesId);
        ParticipantDAO participantDAO = new ParticipantDAO();
        List<Team> currentTeams = participantDAO.getTeamsByTournamentId(tournament.getId());
        service.RollingWindowPointService standings = service.RollingWindowPointService.getInstance();
        List<PartnerParticipant> partnerList = seriesDAO.getPartnerParticipantsBySeriesId(seriesId);
        List<service.RollingWindowPointService.RollingStandingDTO> standingsDTOList = partnerList.isEmpty()
                ? java.util.Collections.emptyList() : standings.calculateSeriesStandingsWithExpiry(seriesId);
        List<model.SeriesStanding> standingsList = !partnerList.isEmpty() && standingsDTOList.isEmpty()
                ? seriesDAO.getStandingsBySeriesId(seriesId) : java.util.Collections.emptyList();
        request.setAttribute("seriesTournamentTeams", participantDAO.getTeamsBySeriesId(seriesId));
        request.setAttribute("tournament", tournament);
        request.setAttribute("series", series);
        request.setAttribute("currentTeams", currentTeams);
        request.setAttribute("partnerList", partnerList);
        request.setAttribute("standingsList", standingsList);
        request.setAttribute("standingsDTOList", standingsDTOList);
        request.setAttribute("tournamentsList", new TournamentDAO().getTournamentsBySeriesId(seriesId));
        request.setAttribute("serverTourneyPoints", partnerList.isEmpty()
                ? java.util.Collections.emptyList() : standings.getTourneyPointsPerTournament(seriesId));
        request.setAttribute("serverTourneyParticipation", partnerList.isEmpty()
                ? java.util.Collections.emptyList() : standings.getTourneyParticipationPerTournament(seriesId));

        response.setHeader("Cache-Control", "no-store");
        request.getRequestDispatcher("/WEB-INF/rolling-partner-picker.jsp").forward(request, response);
    }

    @Override
    protected void doPost(HttpServletRequest request, HttpServletResponse response)
            throws ServletException, IOException {

        request.setCharacterEncoding("UTF-8");
        String action = request.getParameter("action");
        String tournamentId = request.getParameter("tournamentId");
        String seriesId = request.getParameter("seriesId");
        ParticipantDAO participantDAO = new ParticipantDAO();
        Tournament destination = new TournamentDAO().getTournamentById(tournamentId, false);
        if (destination == null || destination.getSeriesId() == null || destination.getSeriesId().trim().isEmpty()) {
            response.sendError(400, "Không tìm thấy giải con.");
            return;
        }
        if (dao.EloTournamentDAO.hasManagedRoster(destination)) {
            response.sendError(409, "Danh sách đội của giải Elo này được quản lý từ tổng quan giải chính.");
            return;
        }
        seriesId = destination.getSeriesId();
        if ("copyConfiguration".equals(action)) {
            response.setContentType("application/json;charset=UTF-8");
            TournamentDAO configDAO = new TournamentDAO();
            String sourceId = request.getParameter("sourceTournamentId");
            boolean copied = false;
            try {
                if (configDAO.canCopyTournamentConfig(sourceId, tournamentId)) {
                    Tournament source = configDAO.getTournamentById(sourceId, false);
                    List<String> formats = configDAO.getStageFormats(sourceId);
                    String first = formats.isEmpty() ? source.getFormat() : formats.get(0);
                    String second = formats.size() > 1 ? formats.get(1) : null;
                    String config = source.getMultiStageConfig();
                    String clientConfig = request.getParameter("multiConfig");
                    if (config == null || config.trim().isEmpty()) {
                        config = clientConfig;
                    } else if (clientConfig != null && !clientConfig.trim().isEmpty()
                            && !config.contains("advanceCount") && !config.contains("totalAdvanceCount")) {
                        config = clientConfig;
                    }
                    int advSeats = source.getAdvancingSeatsCount();
                    if (advSeats <= 0) {
                        try { advSeats = Integer.parseInt(request.getParameter("advancingSeatsCount")); } catch (Exception ignore) {}
                    }
                    copied = configDAO.updateTournamentFormatAndType(tournamentId, first,
                            source.getTournamentType(), first, second, advSeats, config)
                            && configDAO.copyPointsConfigFromTournament(sourceId, tournamentId, false)
                            && configDAO.updateTournamentTier(tournamentId, source.getTierName());
                    if (copied) new SeriesConfigurationTemplateDAO().clearApplied(seriesId, tournamentId);
                }
            } catch (Exception error) {
                getServletContext().log("Cannot copy Series tournament configuration", error);
            }
            if (!copied) response.setStatus(409);
            response.getWriter().write(copied ? "{\"status\":\"success\"}"
                    : "{\"status\":\"error\",\"message\":\"Không lưu được điểm và cấu hình. Kiểm tra giải nguồn cùng Series và khóa lịch thi đấu.\"}");
            return;
        }
        String copySource = request.getParameter("copiedFrom");
        TournamentDAO setupDAO = new TournamentDAO();
        if (copySource != null && !copySource.trim().isEmpty()
                && !setupDAO.canCopyTournamentConfig(copySource, tournamentId)) {
            response.sendError(400, "Chỉ được sao chép cấu hình trong cùng Series.");
            return;
        }
        if ("saveTeamsOrder".equalsIgnoreCase(action)) {
            String names = request.getParameter("orderedTeamNames");
            int count = names == null || names.trim().isEmpty() ? 0 : names.trim().split("\\r?\\n").length;
            Tournament source = copySource == null || copySource.trim().isEmpty() ? null : setupDAO.getTournamentById(copySource, false);
            Series series = new SeriesDAO().getSeriesById(seriesId);
            int required = source == null ? 0 : source.getTeamCount();
            if (series != null && "ROLLING_WINDOW".equals(series.getRankingModel())) {
                try {
                    var applied = new SeriesConfigurationTemplateDAO().getApplied(tournamentId);
                    if (applied != null) required = applied.teamCount();
                } catch (Exception e) {
                    throw new ServletException("Cannot read required team count", e);
                }
            }
            if (count < 2 || (required > 0 && count != required)) {
                response.sendError(400, "Số đội tham gia chưa khớp yêu cầu của cấu hình.");
                return;
            }
        }
        if ("addPartnerTeams".equalsIgnoreCase(action)) {
            try {
                validatePartnerExclusions(tournamentId, request.getParameterValues("excludedTournamentIds"),
                        request.getParameterValues("selectedTeamNames"), participantDAO);
            } catch (IllegalArgumentException e) {
                response.sendError(HttpServletResponse.SC_BAD_REQUEST, e.getMessage());
                return;
            }
        }
        if (!new TournamentDAO().saveTopSeedCount(tournamentId, request.getParameter("topSeedCount"))
                || !new TournamentDAO().saveClassicDraw(tournamentId, request.getParameter("classicDraw"))) {
            response.sendError(HttpServletResponse.SC_BAD_REQUEST, "Không thể lưu cấu hình phân cặp vào DB.");
            return;
        }

        String advSeatsParam = request.getParameter("advancingSeatsCount");
        if (advSeatsParam == null || advSeatsParam.trim().isEmpty()) {
            advSeatsParam = request.getParameter("advanceCount");
        }
        int advSeats = 0;
        if (advSeatsParam != null && !advSeatsParam.trim().isEmpty()) {
            try {
                advSeats = Integer.parseInt(advSeatsParam.trim());
            } catch (Exception ignore) {}
        }

        String fmt = request.getParameter("selectedFormat");
        if (fmt == null || fmt.trim().isEmpty()) fmt = request.getParameter("format");
        String tType = request.getParameter("selectedTournamentType");
        if (tType == null || tType.trim().isEmpty()) tType = request.getParameter("type");

        if (tournamentId != null && ((fmt != null && !fmt.trim().isEmpty()) || advSeats > 0)) {
            if (!setupDAO.updateTournamentFormatAndType(tournamentId, fmt, tType,
                    request.getParameter("stage1Format"), request.getParameter("stage2Format"), advSeats,
                    request.getParameter("multiConfig"))) {
                response.sendError(409, "Không lưu được cấu hình. Stage đã có lịch không thể đổi cấu trúc.");
                return;
            }
        }

        if ("addPartnerTeams".equalsIgnoreCase(action)) {
            String[] selectedTeamNames = request.getParameterValues("selectedTeamNames");
            if (selectedTeamNames != null && selectedTeamNames.length > 0 && tournamentId != null) {
                participantDAO.addTeamsToTournament(tournamentId, Arrays.asList(selectedTeamNames));
                refreshTeamsJson(tournamentId, participantDAO);
            }
        } else if ("bulkAdd".equalsIgnoreCase(action)) {
            String bulkText = request.getParameter("teamNamesText");
            if (bulkText != null && !bulkText.trim().isEmpty() && tournamentId != null) {
                String[] lines = bulkText.split("\\r?\\n");
                List<String> teamList = new ArrayList<>();
                for (String line : lines) {
                    if (line != null && !line.trim().isEmpty()) {
                        teamList.add(line.trim());
                    }
                }
                if (!teamList.isEmpty()) {
                    participantDAO.addTeamsToTournament(tournamentId, teamList);
                    refreshTeamsJson(tournamentId, participantDAO);
                }
            }
        } else if ("removeTeam".equalsIgnoreCase(action)) {
            String teamId = request.getParameter("teamId");
            if (teamId != null && !teamId.trim().isEmpty()) {
                participantDAO.deleteTeamById(teamId.trim());
            }
        } else if ("bulkRemoveTeams".equalsIgnoreCase(action)) {
            String[] deleteTeamIds = request.getParameterValues("deleteTeamIds");
            if (deleteTeamIds != null && deleteTeamIds.length > 0) {
                for (String tid : deleteTeamIds) {
                    if (tid != null && !tid.trim().isEmpty()) {
                        participantDAO.deleteTeamById(tid.trim());
                    }
                }
            }
        } else if ("saveTeamsOrder".equalsIgnoreCase(action)) {
            String orderedNamesRaw = request.getParameter("orderedTeamNames");
            if (orderedNamesRaw != null && !orderedNamesRaw.trim().isEmpty() && tournamentId != null) {
                String[] lines = orderedNamesRaw.split("\\r?\\n");
                List<String> teamList = new ArrayList<>();
                for (String line : lines) {
                    if (line != null && !line.trim().isEmpty()) {
                        teamList.add(line.trim());
                    }
                }
                if (!teamList.isEmpty()) {
                    List<String> currentNames = new ArrayList<>();
                    for (Team team : participantDAO.getTeamsByTournamentId(tournamentId)) currentNames.add(team.getRawName());
                    if (!currentNames.equals(teamList) && !participantDAO.saveTournamentTeams(tournamentId, teamList)) {
                        response.sendError(409, "Không lưu được thứ tự đội. Hãy kiểm tra lịch thi đấu hiện có.");
                        return;
                    }
                    refreshTeamsJson(tournamentId, participantDAO);
                }
            }
            String nextFormat = new dao.TournamentDAO().getStage1Format(tournamentId);
            String nextPath = "GSL".equalsIgnoreCase(nextFormat) || "GROUP_STAGE".equalsIgnoreCase(nextFormat)
                    ? "/common/manage-group.jsp?id=" + tournamentId + "&format=" + nextFormat
                    : "/rolling/point-config?id=" + tournamentId;
            response.sendRedirect(request.getContextPath() + nextPath + "&seriesId=" + (seriesId != null ? seriesId : ""));
            return;
        }

        response.sendRedirect(request.getContextPath() + "/rolling/tournament-teams?id=" + tournamentId + "&seriesId=" + (seriesId != null ? seriesId : ""));
    }

    /** Resolve the Series from the target tournament, never from submitted seriesId. */
    private void validatePartnerExclusions(String tournamentId, String[] excludedIds, String[] selectedNames,
            ParticipantDAO participantDAO) {
        if (excludedIds == null || excludedIds.length == 0) return;
        Tournament target = getTournamentByIdSafe(tournamentId);
        if (target == null || target.getSeriesId() == null)
            throw new IllegalArgumentException("Không tìm thấy giải con trong Series.");
        java.util.Set<String> allowed = new java.util.HashSet<>();
        for (Tournament sibling : new TournamentDAO().getTournamentsBySeriesId(target.getSeriesId()))
            if (!sibling.getId().equals(target.getId())) allowed.add(sibling.getId());
        java.util.Set<String> excludedNames = new java.util.HashSet<>();
        java.util.Map<String, List<Team>> teams = participantDAO.getTeamsBySeriesId(target.getSeriesId());
        for (String excluded : excludedIds) {
            if (!allowed.contains(excluded))
                throw new IllegalArgumentException("Chỉ được loại trừ giải khác trong cùng Series.");
            for (Team team : teams.getOrDefault(excluded, java.util.Collections.emptyList()))
                if (team.getRawName() != null) excludedNames.add(team.getRawName().trim().toLowerCase(java.util.Locale.ROOT));
        }
        if (selectedNames != null) for (String name : selectedNames)
            if (name != null && excludedNames.contains(name.trim().toLowerCase(java.util.Locale.ROOT)))
                throw new IllegalArgumentException("Có đội đã tham gia giải đang được loại trừ. Hãy mở lại danh sách Partner.");
    }

    private Tournament getTournamentByIdSafe(String id) {
        if (id == null || id.trim().isEmpty()) return null;
        String sql = "SELECT t.*, (SELECT TOP 1 format FROM tournament_stages WHERE tournament_id = t.id ORDER BY stage_order ASC) AS stage_format, " +
                     "(SELECT TOP 1 tm.raw_name FROM matches m JOIN teams tm ON m.winner_id = tm.id WHERE m.tournament_id = t.id AND m.winner_id IS NOT NULL ORDER BY m.round_number DESC) AS db_champion_name " +
                     "FROM tournaments t WHERE t.id = ?";
        dao.DBContext db = new dao.DBContext();
        try (Connection conn = db.getConnection();
             PreparedStatement ps = conn.prepareStatement(sql)) {
            ps.setString(1, id.trim());
            try (ResultSet rs = ps.executeQuery()) {
                if (rs.next()) {
                    Tournament t = new Tournament(
                        rs.getString("id"),
                        rs.getString("series_id"),
                        rs.getString("name"),
                        rs.getString("tournament_type"),
                        rs.getString("series_event_type"),
                        rs.getString("tier_name"),
                        rs.getInt("tournament_index_in_series"),
                        rs.getInt("phase_number"),
                        rs.getInt("max_teams_per_group"),
                        rs.getInt("advancing_seats_count"),
                        rs.getString("linked_qualifier_tournament_id"),
                        rs.getString("status"),
                        rs.getTimestamp("created_at")
                    );
                    try {
                        String fmt = rs.getString("stage_format");
                        if (fmt != null && !fmt.trim().isEmpty()) {
                            t.setFormat(fmt.trim());
                        }
                    } catch (Exception ignore) {}
                    try {
                        String st = rs.getString("status");
                        if ("COMPLETED".equalsIgnoreCase(st)) {
                            String champDirect = rs.getString("champion_name");
                            String champSub = rs.getString("db_champion_name");
                            String champ = (champDirect != null && !champDirect.trim().isEmpty()) ? champDirect.trim() : champSub;
                            if (champ != null && !champ.trim().isEmpty()) {
                                t.setChampionName(champ.trim());
                            }
                        }
                    } catch (Exception ignore) {}
                    try {
                        t.setSeriesRewardPoints(rs.getInt("series_reward_points"));
                    } catch (Exception ignore) {}
                    try {
                        t.setSeriesPointsConfig(rs.getString("series_points_config"));
                    } catch (Exception ignore) {}
                    return t;
                }
            }
        } catch (Exception e) {
            e.printStackTrace();
        }
        return null;
    }

    /**
     * Reads the current team list from the teams table and writes a JSON array
     * to tournaments.teams_json so rolling-standings can fall back to DB
     * instead of localStorage when quota is exceeded.
     */
    private void refreshTeamsJson(String tournamentId, dao.ParticipantDAO pDao) {
        if (tournamentId == null || tournamentId.trim().isEmpty()) return;
        try {
            java.util.List<model.Team> teams = pDao.getTeamsByTournamentId(tournamentId.trim());
            if (teams == null || teams.isEmpty()) return;
            StringBuilder sb = new StringBuilder("[");
            for (int i = 0; i < teams.size(); i++) {
                if (i > 0) sb.append(",");
                String name = teams.get(i).getRawName();
                if (name == null) name = "";
                sb.append("\"").append(name.replace("\\", "\\\\").replace("\"", "\\\"")).append("\"");
            }
            sb.append("]");
            new dao.TournamentDAO().saveTeamsJson(tournamentId.trim(), sb.toString());
        } catch (Exception e) {
            System.err.println("[RollingTournamentTeamsServlet] refreshTeamsJson failed: " + e.getMessage());
        }
    }
}
