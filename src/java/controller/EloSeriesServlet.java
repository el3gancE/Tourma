package controller;

import dao.EloSeriesDAO;
import dao.SeriesDAO;
import jakarta.servlet.ServletException;
import jakarta.servlet.annotation.WebServlet;
import jakarta.servlet.http.HttpServlet;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.Map;
import model.Series;

@WebServlet({"/elo/dashboard", "/elo/teams"})
public class EloSeriesServlet extends HttpServlet {
    private final EloSeriesDAO elo = new EloSeriesDAO();

    @Override
    protected void doGet(HttpServletRequest request, HttpServletResponse response)
            throws ServletException, IOException {
        handle(request, response, false);
    }

    @Override
    protected void doPost(HttpServletRequest request, HttpServletResponse response)
            throws ServletException, IOException {
        request.setCharacterEncoding("UTF-8");
        handle(request, response, true);
    }

    private void handle(HttpServletRequest request, HttpServletResponse response, boolean submit)
            throws ServletException, IOException {
        String id = value(request, "id");
        Series series = id.isEmpty() ? null : new SeriesDAO().getSeriesById(id);
        if (series == null || !"FIFA_ELO".equals(series.getRankingModel())) {
            response.sendError(HttpServletResponse.SC_NOT_FOUND);
            return;
        }

        boolean registration = "/elo/teams".equals(request.getServletPath());
        int groupId = groupId(value(request, registration && submit ? "selectedGroup" : "group"));
        try {
            if (!submit && !registration && "live".equals(value(request, "view"))) {
                response.setHeader("Cache-Control", "no-store");
                request.setAttribute("eloGroupId", groupId);
                request.setAttribute("eloTeams", elo.listTeams(series.getId(), groupId));
                request.getRequestDispatcher("/WEB-INF/elo-ranking-rows.jsp").forward(request, response);
                return;
            }
            if (submit) {
                try {
                    if (registration) {
                        List<String> names = value(request, "bulkTeamNames").lines().map(String::strip)
                                .filter(name -> !name.isEmpty()).toList();
                        String newGroup = "new".equals(value(request, "selectedGroup"))
                                ? value(request, "newGroupName") : null;
                        elo.registerTeams(series.getId(), groupId, newGroup, names);
                    } else {
                        elo.createGroup(series.getId(), value(request, "groupName"));
                    }
                    String encodedId = URLEncoder.encode(series.getId(), StandardCharsets.UTF_8);
                    response.sendRedirect(request.getContextPath() + (registration ? "/elo/teams?id=" : "/elo/dashboard?id=") + encodedId);
                    return;
                } catch (IllegalArgumentException e) {
                    response.setStatus(HttpServletResponse.SC_BAD_REQUEST);
                    request.setAttribute("eloError", e.getMessage());
                }
            }
            List<Map<String, Object>> groups = elo.listGroups(series.getId());
            int requestedGroup = groupId;
            if (groups.stream().noneMatch(group -> group.get("id").equals(requestedGroup))) groupId = 0;
            request.setAttribute("eloSeries", series);
            request.setAttribute("eloGroups", groups);
            request.setAttribute("eloGroupId", groupId);
            request.setAttribute("eloTeamCount", elo.countTeams(series.getId()));
            request.setAttribute("eloInitialRating", EloSeriesDAO.INITIAL_ELO);
            request.setAttribute("eloTeams", elo.listTeams(series.getId(), registration ? 0 : groupId));
            request.getRequestDispatcher("/WEB-INF/" + (registration ? "elo-teams.jsp" : "elo-dashboard.jsp"))
                    .forward(request, response);
        } catch (Exception e) {
            throw new ServletException("Không thể tải hoặc lưu chuỗi Elo.", e);
        }
    }

    private static String value(HttpServletRequest request, String key) {
        String input = request.getParameter(key);
        return input == null ? "" : input.strip();
    }

    private static int groupId(String value) {
        try {
            return Math.max(0, Integer.parseInt(value));
        } catch (NumberFormatException e) {
            return 0;
        }
    }
}
