package controller;

import dao.EloSeriesDAO;
import dao.EloTournamentDAO;
import dao.SeriesDAO;
import jakarta.servlet.ServletException;
import jakarta.servlet.annotation.WebServlet;
import jakarta.servlet.http.HttpServlet;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;
import java.math.BigDecimal;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.util.LinkedHashSet;
import java.util.Set;
import model.Series;

@WebServlet({"/elo/tournaments", "/elo/create-tournament"})
public class EloTournamentServlet extends HttpServlet {
    private final EloSeriesDAO seriesData = new EloSeriesDAO();
    private final EloTournamentDAO tournaments = new EloTournamentDAO();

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
        boolean creating = "/elo/create-tournament".equals(request.getServletPath());
        if (submit && !creating) {
            response.sendError(HttpServletResponse.SC_METHOD_NOT_ALLOWED);
            return;
        }
        Series series = new SeriesDAO().getSeriesById(value(request, "id"));
        if (series == null || !"FIFA_ELO".equals(series.getRankingModel())) {
            response.sendError(HttpServletResponse.SC_NOT_FOUND);
            return;
        }

        request.setAttribute("eloSeries", series);
        try {
            if (submit) {
                try {
                    int index = create(request, series.getId());
                    String encodedId = URLEncoder.encode(series.getId(), StandardCharsets.UTF_8);
                    response.sendRedirect(request.getContextPath() + "/elo/tournaments?id=" + encodedId
                            + "#elo-event-" + index);
                    return;
                } catch (IllegalArgumentException e) {
                    response.setStatus(HttpServletResponse.SC_BAD_REQUEST);
                    request.setAttribute("eloError", e.getMessage());
                }
            }
            if (creating) {
                request.setAttribute("eloGroups", seriesData.listGroups(series.getId()));
                request.setAttribute("eloTeams", seriesData.listTeams(series.getId(), 0));
                request.setAttribute("selectedGroups", values(request, "mainGroupId"));
                request.setAttribute("selectedPartners", values(request, "partnerId"));
            } else {
                request.setAttribute("eloTournaments", tournaments.list(series.getId()));
            }
            request.getRequestDispatcher(creating ? "/WEB-INF/elo-create-tournament.jsp"
                    : "/WEB-INF/elo-tournaments.jsp").forward(request, response);
        } catch (Exception e) {
            throw new ServletException("Không thể tải hoặc lưu giải con Elo.", e);
        }
    }

    private int create(HttpServletRequest request, String seriesId) throws Exception {
        String type = value(request, "eventType");
        if (!"INTERNAL".equals(type) && !"MAIN".equals(type)) {
            throw new IllegalArgumentException("Chọn loại giải.");
        }

        boolean main = "MAIN".equals(type);
        Set<String> submittedGroups = main ? values(request, "mainGroupId") : Set.of(value(request, "internalGroupId"));
        Set<Integer> groupIds = new LinkedHashSet<>();
        for (String group : submittedGroups) {
            if (group.isBlank()) continue;
            try {
                int id = Integer.parseInt(group);
                if (id <= 0) throw new NumberFormatException();
                groupIds.add(id);
            } catch (NumberFormatException e) {
                throw new IllegalArgumentException("Nhóm đã chọn không hợp lệ.");
            }
        }
        BigDecimal importance;
        try {
            String input = value(request, "importance");
            if (!input.matches("[0-9]{1,6}([.,][0-9]{1,3})?")) throw new NumberFormatException();
            importance = new BigDecimal(input.replace(',', '.'));
        } catch (NumberFormatException e) {
            throw new IllegalArgumentException("Nhập hệ số Elo hợp lệ.");
        }
        return tournaments.create(seriesId, value(request, "name"), main, importance, groupIds,
                values(request, "partnerId"));
    }

    private static String value(HttpServletRequest request, String key) {
        String value = request.getParameter(key);
        return value == null ? "" : value.strip();
    }

    private static Set<String> values(HttpServletRequest request, String key) {
        String[] submitted = request.getParameterValues(key);
        Set<String> values = new LinkedHashSet<>();
        if (submitted != null) {
            for (String value : submitted) {
                if (!value.isBlank()) values.add(value.strip());
            }
        }
        return values;
    }
}
