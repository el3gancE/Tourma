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
import java.util.Arrays;
import java.util.LinkedHashSet;
import java.util.Set;
import model.Series;

@WebServlet("/elo/main")
public class EloMainTournamentServlet extends HttpServlet {
    private final EloTournamentDAO tournaments = new EloTournamentDAO();

    @Override
    protected void doGet(HttpServletRequest request, HttpServletResponse response)
            throws ServletException, IOException {
        show(request, response, false);
    }

    @Override
    protected void doPost(HttpServletRequest request, HttpServletResponse response)
            throws ServletException, IOException {
        request.setCharacterEncoding("UTF-8");
        show(request, response, true);
    }

    private void show(HttpServletRequest request, HttpServletResponse response, boolean submit)
            throws ServletException, IOException {
        Series series = new SeriesDAO().getSeriesById(value(request, "id"));
        String mainId = value(request, "mainId");
        if (series == null || !"FIFA_ELO".equals(series.getRankingModel()) || mainId.isEmpty()) {
            response.sendError(HttpServletResponse.SC_NOT_FOUND);
            return;
        }
        try {
            EloTournamentDAO.MainEvent main = tournaments.overview(series.getId(), mainId);
            if (main == null) {
                response.sendError(HttpServletResponse.SC_NOT_FOUND);
                return;
            }
            String action = value(request, "action");
            int groupId = number(value(request, "group"));
            boolean creating = "createQualifier".equals(action);
            boolean settingUp = "setup".equals(action) || "openMain".equals(action);
            String mainUrl = "/elo/main?id=" + encode(series.getId()) + "&mainId=" + encode(mainId);
            if (submit) {
                try {
                    switch (action) {
                        case "createQualifier" -> tournaments.createQualifier(series.getId(), mainId,
                                new EloTournamentDAO.QualifierDraft(value(request, "name"), importance(request),
                                        groupId, number(value(request, "seats")), value(request, "firstFormat"),
                                        value(request, "finalFormat"), number(value(request, "stageCut")), partners(request)));
                        case "closeQualifier" -> tournaments.closeQualifier(series.getId(), mainId, value(request, "qualifierId"));
                        case "openMain" -> {
                            String type = value(request, "tournamentType");
                            String first = "MULTI_STAGE".equals(type) ? value(request, "stage1Format") : value(request, "format");
                            tournaments.openMain(series.getId(), mainId, new EloTournamentDAO.MainSetup(type, first,
                                    value(request, "stage2Format"), number(value(request, "advancingSeatsCount")),
                                    value(request, "multiConfig")));
                            String next = Set.of("GROUP_STAGE", "GSL").contains(first)
                                    ? "/common/manage-group.jsp?id=" + encode(mainId) + "&format=" + first + "&stage=1&seriesId=" + encode(series.getId())
                                    : "/my-tournaments?action=matches&id=" + encode(mainId);
                            response.sendRedirect(request.getContextPath() + next);
                            return;
                        }
                        default -> throw new IllegalArgumentException("Thao tác không hợp lệ.");
                    }
                    response.sendRedirect(request.getContextPath() + mainUrl);
                    return;
                } catch (IllegalArgumentException | IllegalStateException e) {
                    response.setStatus(HttpServletResponse.SC_BAD_REQUEST);
                    request.setAttribute("eloError", e.getMessage());
                }
            }
            request.setAttribute("eloSeries", series);
            request.setAttribute("eloMain", main);
            if (settingUp && "DRAFT".equals(main.status()) && main.isReady()) {
                request.setAttribute("eloMainSetup", true);
                request.setAttribute("setupTournament", new dao.TournamentDAO().getTournamentById(mainId, false));
            }
            if (creating && "DRAFT".equals(main.status())) {
                main.groups().stream().filter(group -> group.get("id").equals(groupId) && group.get("qualifierId") == null)
                        .findFirst().ifPresent(group -> request.setAttribute("eloQualifierGroup", group));
                if (request.getAttribute("eloQualifierGroup") != null) {
                    request.setAttribute("eloQualifierTeams", new EloSeriesDAO().listTeams(series.getId(), groupId));
                    request.setAttribute("selectedQualifierPartners", partners(request));
                }
            }
            response.setHeader("Cache-Control", "no-store");
            request.getRequestDispatcher("/WEB-INF/elo-main.jsp").forward(request, response);
        } catch (Exception e) {
            throw new ServletException("Không thể tải hoặc lưu giải chính Elo.", e);
        }
    }

    private static String value(HttpServletRequest request, String name) {
        String value = request.getParameter(name);
        return value == null ? "" : value.strip();
    }

    private static int number(String value) {
        try { return Integer.parseInt(value); }
        catch (NumberFormatException e) { return 0; }
    }

    private static BigDecimal importance(HttpServletRequest request) {
        String input = value(request, "importance");
        if (!input.matches("[0-9]{1,6}([.,][0-9]{1,3})?")) {
            throw new IllegalArgumentException("Nhập hệ số Elo hợp lệ.");
        }
        return new BigDecimal(input.replace(',', '.'));
    }

    private static Set<String> partners(HttpServletRequest request) {
        String[] submitted = request.getParameterValues("partnerId");
        return submitted == null ? Set.of() : new LinkedHashSet<>(Arrays.asList(submitted));
    }

    private static String encode(String id) {
        return URLEncoder.encode(id, StandardCharsets.UTF_8);
    }
}
