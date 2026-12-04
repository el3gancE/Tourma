<%@page contentType="text/html" pageEncoding="UTF-8"%>
<%@page import="dao.TournamentDAO, dao.SeriesDAO"%>
<%@page import="model.Tournament, model.Series, java.util.List"%>
<%
    String sidebarRoute = (String) request.getAttribute("jakarta.servlet.forward.request_uri");
    if (sidebarRoute == null) sidebarRoute = request.getRequestURI();
    sidebarRoute = sidebarRoute.substring(request.getContextPath().length());
    String activeStep = "";
    if ("/elo/dashboard".equals(sidebarRoute)) activeStep = "elo-standings";
    else if ("/elo/teams".equals(sidebarRoute)) activeStep = "elo-teams";
    else if ("/elo/tournaments".equals(sidebarRoute) || "/elo/create-tournament".equals(sidebarRoute) || "/elo/main".equals(sidebarRoute)) activeStep = "elo-events";
    else if ("/rolling/dashboard".equals(sidebarRoute) || "/common/rolling/rolling-dashboard.jsp".equals(sidebarRoute)) activeStep = "dashboard";
    else if ("/rolling/standings".equals(sidebarRoute) || "/common/rolling/rolling-standings.jsp".equals(sidebarRoute)) activeStep = "standings";
    else if ("/rolling-hof".equals(sidebarRoute) || "/common/rolling/rolling-hof.jsp".equals(sidebarRoute)) activeStep = "hof";
    else if ("/rolling/team-list".equals(sidebarRoute) || "/common/rolling/rolling-team-list.jsp".equals(sidebarRoute)) activeStep = "team-list";
    else if ("/rolling/tournament-list".equals(sidebarRoute) || "/common/rolling/rolling-tournament-list.jsp".equals(sidebarRoute)) activeStep = "tournament-list";
    else if ("/common/configure-tournament-format.jsp".equals(sidebarRoute)) activeStep = "format";
    else if ("/rolling/tournament-teams".equals(sidebarRoute) || "/common/rolling/rolling-tournament-teams.jsp".equals(sidebarRoute) || "/common/configure-tournament-teams.jsp".equals(sidebarRoute)) activeStep = "teams";
    else if ("/common/manage-group.jsp".equals(sidebarRoute)) activeStep = "manage-group";
    else if ("/rolling/point-config".equals(sidebarRoute) || "/common/rolling/rolling-point-config.jsp".equals(sidebarRoute)) activeStep = "point-config";
    else if ("/common/round-robin-standings.jsp".equals(sidebarRoute)) activeStep = "2".equals(request.getParameter("stage")) ? "standings2" : "standings1";
    else if ("/common/group-standing.jsp".equals(sidebarRoute)) activeStep = "group-standing";
    else if ("/rolling/tournament-summary".equals(sidebarRoute) || "/common/rolling/rolling-tournament-summary.jsp".equals(sidebarRoute)) activeStep = "summary";
    else if (java.util.Arrays.asList("/common/single-elimination.jsp", "/common/double-elimination.jsp", "/common/swiss-stage.jsp", "/common/gsl.jsp", "/common/group-stage.jsp", "/common/round-robin.jsp").contains(sidebarRoute)) activeStep = "bracket";
    String tournamentId = request.getParameter("id");
    if (tournamentId == null) tournamentId = "";

    String seriesId = request.getParameter("seriesId");
    if (seriesId == null || seriesId.trim().isEmpty()) {
        seriesId = (String) request.getAttribute("seriesId");
    }
    if (seriesId == null) seriesId = "";

    String format = request.getParameter("format");
    String tournamentName = "";
    String tournamentType = "SINGLE_STAGE";
    Tournament currentTournament = null;

    List<String> stageFormats = null;
    String stage1Format = "SINGLE_ELIMINATION";
    String stage2Format = "SINGLE_ELIMINATION";

    if (!tournamentId.trim().isEmpty() && !sidebarRoute.startsWith("/elo/")) {
        try {
            TournamentDAO tDao = new TournamentDAO();
            currentTournament = (Tournament) request.getAttribute("setupTournament");
            if (currentTournament == null || !tournamentId.equals(currentTournament.getId())) {
                currentTournament = tDao.getTournamentById(tournamentId);
            }
            if (currentTournament != null) {
                if (currentTournament.getName() != null) tournamentName = currentTournament.getName();
                if (currentTournament.getFormat() != null) format = currentTournament.getFormat();
                if (currentTournament.getTournamentType() != null) tournamentType = currentTournament.getTournamentType();
                if (seriesId.trim().isEmpty() && currentTournament.getSeriesId() != null) {
                    seriesId = currentTournament.getSeriesId();
                }
            }
            stageFormats = tDao.getStageFormats(tournamentId);
            if (stageFormats != null && stageFormats.size() > 0) {
                stage1Format = stageFormats.get(0);
            }
            if (stageFormats != null && stageFormats.size() > 1) {
                stage2Format = stageFormats.get(1);
            }
        } catch (Exception e) {}
    }

    Series currentSeries = null;
    int subTourneyCount = 0;
    if (!seriesId.trim().isEmpty()) {
        try {
            SeriesDAO sDao = new SeriesDAO();
            Series setupSeries = (Series) request.getAttribute("setupSeries");
            boolean setupPage = setupSeries != null && seriesId.trim().equals(setupSeries.getId());
            currentSeries = setupPage ? setupSeries : sDao.getSeriesById(seriesId.trim());
            if (currentSeries != null) {
                subTourneyCount = setupPage ? sDao.countTournamentsBySeriesId(currentSeries.getId())
                        : sDao.getTournamentsBySeriesId(currentSeries.getId()).size();
            }
        } catch (Exception e) {}
    }

    if (format == null || format.trim().isEmpty()) {
        format = "SINGLE_ELIMINATION";
    }

    String targetBracketUrl = "single-elimination.jsp";
    if ("DOUBLE_ELIMINATION".equalsIgnoreCase(format)) {
        targetBracketUrl = "double-elimination.jsp";
    } else if ("ROUND_ROBIN".equalsIgnoreCase(format)) {
        targetBracketUrl = "round-robin.jsp";
    } else if ("GROUP_STAGE".equalsIgnoreCase(format)) {
        targetBracketUrl = "group-stage.jsp";
    } else if ("GSL".equalsIgnoreCase(format)) {
        targetBracketUrl = "gsl.jsp";
    } else if ("SWISS_LITE".equalsIgnoreCase(format) || "SWISS".equalsIgnoreCase(format)) {
        targetBracketUrl = "swiss-stage.jsp";
    }

    String targetBracketUrlStage1 = "single-elimination.jsp";
    if ("DOUBLE_ELIMINATION".equalsIgnoreCase(stage1Format)) targetBracketUrlStage1 = "double-elimination.jsp";
    else if ("ROUND_ROBIN".equalsIgnoreCase(stage1Format)) targetBracketUrlStage1 = "round-robin.jsp";
    else if ("GROUP_STAGE".equalsIgnoreCase(stage1Format)) targetBracketUrlStage1 = "group-stage.jsp";
    else if ("GSL".equalsIgnoreCase(stage1Format)) targetBracketUrlStage1 = "gsl.jsp";
    else if ("SWISS_LITE".equalsIgnoreCase(stage1Format) || "SWISS".equalsIgnoreCase(stage1Format)) targetBracketUrlStage1 = "swiss-stage.jsp";

    String targetBracketUrlStage2 = "single-elimination.jsp";
    if ("DOUBLE_ELIMINATION".equalsIgnoreCase(stage2Format)) targetBracketUrlStage2 = "double-elimination.jsp";
    else if ("ROUND_ROBIN".equalsIgnoreCase(stage2Format)) targetBracketUrlStage2 = "round-robin.jsp";
    else if ("GROUP_STAGE".equalsIgnoreCase(stage2Format)) targetBracketUrlStage2 = "group-stage.jsp";
    else if ("GSL".equalsIgnoreCase(stage2Format)) targetBracketUrlStage2 = "gsl.jsp";
    else if ("SWISS_LITE".equalsIgnoreCase(stage2Format) || "SWISS".equalsIgnoreCase(stage2Format)) targetBracketUrlStage2 = "swiss-stage.jsp";

    boolean isMultiStage = "MULTI_STAGE".equalsIgnoreCase(tournamentType);
    boolean hasSeries = (currentSeries != null);
    boolean leagueSeries = hasSeries && "LEAGUE_SYSTEM".equals(currentSeries.getRankingModel());
    boolean eloSeriesSidebar = hasSeries && "FIFA_ELO".equals(currentSeries.getRankingModel());
    if (eloSeriesSidebar && request.getAttribute("eloSeries") == null) request.setAttribute("eloSeries", currentSeries);
    boolean eloLockedRoster = eloSeriesSidebar && currentTournament != null
            && ("MAIN".equals(currentTournament.getSeriesEventType()) || "QUALIFIER".equals(currentTournament.getSeriesEventType()));
    String eloGroupStageParam = eloLockedRoster && "2".equals(request.getParameter("stage")) ? "&amp;stage=2" : "";
    boolean hasTournament = (currentTournament != null);
    List<dao.LeagueSeasonDAO.Competition> seasonCompetitions = java.util.Collections.emptyList();
    if (leagueSeries && hasTournament) {
        try {
            seasonCompetitions = new dao.LeagueSeasonDAO().listSiblingCompetitions(currentSeries.getId(), currentTournament.getId());
        } catch (Exception e) {
            application.log("Không thể tải danh sách giải cùng mùa League.", e);
        }
    }
%>

<link rel="stylesheet" href="${pageContext.request.contextPath}/css/design-tokens.css?v=20261125">
<link rel="stylesheet" href="${pageContext.request.contextPath}/css/sidebar.css?v=20261031-tabs">

<aside class="app-left-sidebar tournament-sidebar" aria-label="Điều hướng giải đấu">
    <div class="sidebar-workspace-heading"><span class="sidebar-workspace-mark" aria-hidden="true"><i class="fa-solid fa-trophy"></i></span><span>Không gian giải đấu</span></div>

    <% if (eloSeriesSidebar) { %>
    <%@include file="/WEB-INF/elo-sidebar.jspf"%>
    <% } else if (leagueSeries) { %>
    <% String leagueSeriesQuery = java.net.URLEncoder.encode(currentSeries.getId(), "UTF-8");
    %>
    <nav class="sidebar-section" aria-label="Chuỗi giải League">
        <ul class="sidebar-menu-list">
            <li class="sidebar-menu-item">
                <a class="sidebar-menu-link" href="${pageContext.request.contextPath}/league/dashboard?id=<%= leagueSeriesQuery %>">
                    <i class="fa-solid fa-table-columns" aria-hidden="true"></i> <span>Tổng quan League</span>
                </a>
            </li>
            <li class="sidebar-menu-item">
                <a class="sidebar-menu-link" href="${pageContext.request.contextPath}/league/season/teams?id=<%= leagueSeriesQuery %>">
                    <i class="fa-solid fa-users" aria-hidden="true"></i> <span>Đội tham gia</span>
                </a>
            </li>
        </ul>
    </nav>
    <% if (!seasonCompetitions.isEmpty()) {
        String seasonQuery = "?id=" + leagueSeriesQuery + "&amp;seasonId="
                + java.net.URLEncoder.encode(seasonCompetitions.get(0).seasonId(), "UTF-8");
        int currentDivision = seasonCompetitions.stream()
                .filter(competition -> competition.tournamentId().equals(request.getParameter("id")))
                .mapToInt(dao.LeagueSeasonDAO.Competition::divisionLevel).findFirst().orElse(0);
        String statsQuery = seasonQuery + (currentDivision > 0 ? "&amp;division=" + currentDivision : "");
    %>
    <nav class="sidebar-section" aria-label="Mùa giải">
        <div class="sidebar-section-header">Mùa giải</div>
        <ul class="sidebar-menu-list">
            <li class="sidebar-menu-item">
                <a class="sidebar-menu-link" href="${pageContext.request.contextPath}/league/season/dashboard<%= seasonQuery %>">
                    <i class="fa-regular fa-calendar" aria-hidden="true"></i> <span>Tổng quan mùa</span>
                </a>
            </li>
            <li class="sidebar-menu-item">
                <a class="sidebar-menu-link" href="${pageContext.request.contextPath}/league/season/stats<%= statsQuery %>">
                    <i class="fa-solid fa-chart-simple" aria-hidden="true"></i> <span>Thông số</span>
                </a>
            </li>
            <% for (dao.LeagueSeasonDAO.Competition competition : seasonCompetitions) {
                boolean selected = competition.tournamentId().equals(currentTournament.getId());
                String matchId = java.net.URLEncoder.encode(competition.tournamentId(), "UTF-8");
            %>
            <li class="sidebar-menu-item">
                <a class="sidebar-menu-link <%= selected ? "active" : "" %>" aria-current="<%= selected ? "true" : "false" %>"
                   href="${pageContext.request.contextPath}/my-tournaments?action=matches&amp;id=<%= matchId %>">
                    <i class="fa-solid <%= "Cúp SE".equals(competition.label()) ? "fa-trophy" : "fa-layer-group" %>" aria-hidden="true"></i>
                    <span><%= competition.label() %></span>
                </a>
            </li>
            <% } %>
        </ul>
    </nav>
    <% } %>
    <% } else if (hasSeries) { %>
    <nav class="sidebar-section" aria-label="Chuỗi giải">
    <!-- ========================================================= -->
    <!-- MỤC 1: QUẢN LÝ CHUỖI GIẢI (SERIES SECTION)                -->
    <!-- ========================================================= -->
    <div class="sidebar-section-header" data-ui-style="sidebar-jsp-001">
        <i class="fa-solid fa-layer-group"></i> CHUỖI GIẢI (SERIES)
    </div>

    <div class="sidebar-subtourney-badge" data-ui-style="sidebar-jsp-002">
        <i class="fa-solid fa-chart-line text-gold"></i>
        <span><%= currentSeries.getName() %></span>
    </div>

    <ul class="sidebar-menu-list" data-ui-style="sidebar-jsp-003">
        <li class="sidebar-menu-item">
            <a href="${pageContext.request.contextPath}/rolling/dashboard?id=<%= currentSeries.getId() %>"
               class="sidebar-menu-link <%= "dashboard".equals(activeStep) ? "active" : "" %>">
                <i class="fa-solid fa-chart-line menu-icon text-gold"></i>
                <span>Dashboard Series</span>
            </a>
        </li>

        <li class="sidebar-menu-item">
            <a href="${pageContext.request.contextPath}/rolling/standings?id=<%= currentSeries.getId() %>"
               class="sidebar-menu-link <%= "standings".equals(activeStep) ? "active" : "" %>">
                <i class="fa-solid fa-list-ol menu-icon text-gold"></i>
                <span>Bảng Xếp Hạng Series</span>
            </a>
        </li>

        <li class="sidebar-menu-item">
            <a href="${pageContext.request.contextPath}/rolling-hof?id=<%= currentSeries.getId() %>"
               class="sidebar-menu-link <%= "hof".equals(activeStep) || "rolling-hof".equals(activeStep) ? "active" : "" %>">
                <i class="fa-solid fa-crown menu-icon text-gold"></i>
                <span>Bảng Vàng</span>
            </a>
        </li>

        <li class="sidebar-menu-item">
            <a href="${pageContext.request.contextPath}/rolling/team-list?id=<%= currentSeries.getId() %>"
               class="sidebar-menu-link <%= "team-list".equals(activeStep) ? "active" : "" %>">
                <i class="fa-solid fa-users menu-icon text-mint"></i>
                <span>Danh Sách Đội Partner</span>
            </a>
        </li>

        <li class="sidebar-menu-item">
            <a href="${pageContext.request.contextPath}/rolling/tournament-list?id=<%= currentSeries.getId() %>"
               class="sidebar-menu-link <%= "tournament-list".equals(activeStep) ? "active" : "" %>">
                <i class="fa-solid fa-trophy menu-icon text-gold"></i>
                <span>Danh Sách Giải Con (<%= subTourneyCount %>)</span>
            </a>
        </li>
    </ul>
    </nav>
    <% } %>

    <% if (hasTournament) { %>
    <nav class="sidebar-section" aria-label="Giải đấu">
    <!-- ========================================================= -->
    <!-- MỤC 2: QUẢN LÝ GIẢI ĐẤU (GIẢI ĐƠN HOẶC GIẢI CON)           -->
    <!-- ========================================================= -->
    <div class="sidebar-section-header">
        <i class="fa-solid fa-bolt"></i> <%= hasSeries && !leagueSeries ? ("GIẢI CON #" + currentTournament.getTournamentIndexInSeries()) : "CHI TIẾT GIẢI ĐẤU" %>
    </div>

    <div class="sidebar-subtourney-badge">
        <i class="fa-solid fa-trophy text-mint"></i>
        <span><%= tournamentName %></span>
        <% if (hasSeries && !leagueSeries && !eloSeriesSidebar) {
             String tTier = (currentTournament != null && currentTournament.getTierName() != null && !currentTournament.getTierName().trim().isEmpty())
                 ? currentTournament.getTierName().toUpperCase() : "S";
        %>
            <span class="tier-tag tier-<%= tTier.toLowerCase() %>" data-ui-style="sidebar-jsp-004">[<%= tTier %>]</span>
        <% } %>
    </div>

    <ul class="sidebar-menu-list">
        <!-- BƯỚC 2: QUẢN LÝ ĐỘI -->
        <% if (!leagueSeries && !eloLockedRoster) { %>
        <li class="sidebar-menu-item">
            <a href="<%= hasSeries ? (request.getContextPath() + "/rolling/tournament-teams?id=" + tournamentId + "&seriesId=" + seriesId) : (request.getContextPath() + "/common/configure-tournament-teams.jsp?id=" + tournamentId) %>"
               class="sidebar-menu-link <%= "teams".equals(activeStep) || "step2".equals(activeStep) || "tournament-teams".equals(activeStep) ? "active" : "" %>">
                <i class="fa-solid fa-user-plus menu-icon"></i>
                <span>Thêm Đội & Quản Lý</span>
            </a>
        </li>
        <% } %>

        <!-- MỤC RIÊNG CHO GROUP STAGE & GSL: QUẢN LÝ BẢNG ĐẤU -->
        <li class="sidebar-menu-item" id="sidebarMenuManageGroup" style="<%= ("GROUP_STAGE".equalsIgnoreCase(format) || "GSL".equalsIgnoreCase(format)) ? "" : "display: none;" %>">
            <a href="${pageContext.request.contextPath}/common/manage-group.jsp?id=<%= tournamentId %>&seriesId=<%= seriesId %>&format=<%= format %><%= eloGroupStageParam %>"
               class="sidebar-menu-link <%= "manage-group".equals(activeStep) ? "active" : "" %>">
                <i class="fa-solid fa-pen-to-square menu-icon text-mint"></i>
                <span>Quản Lý Bảng Đấu</span>
            </a>
        </li>

        <% if (hasSeries && !leagueSeries && !eloSeriesSidebar) { %>
        <!-- BƯỚC 3: SET ĐIỂM THƯỞNG GIẢI CON -->
        <li class="sidebar-menu-item">
            <a href="${pageContext.request.contextPath}/rolling/point-config?id=<%= tournamentId %>&seriesId=<%= seriesId %>"
               class="sidebar-menu-link <%= "point-config".equals(activeStep) || "points".equals(activeStep) ? "active" : "" %>">
                <i class="fa-solid fa-star menu-icon text-gold"></i>
                <span>Set Điểm Thưởng</span>
            </a>
        </li>
        <% } %>

        <!-- MỤC RIÊNG CHO ROUND ROBIN: BẢNG XẾP HẠNG (Single Stage) -->
        <li class="sidebar-menu-item" id="sidebarMenuRRStandings" style="<%= ("ROUND_ROBIN".equalsIgnoreCase(format) && !isMultiStage) ? "" : "display: none;" %>">
            <a id="sidebarLinkRRStandings" href="${pageContext.request.contextPath}/common/round-robin-standings.jsp?id=<%= tournamentId %>&format=<%= format %>"
               class="sidebar-menu-link <%= ("standings".equals(activeStep) || "standings1".equals(activeStep)) && !isMultiStage ? "active" : "" %>">
                <i class="fa-solid fa-ranking-star menu-icon text-gold"></i>
                <span id="sidebarTextRRStandings">Bảng Xếp Hạng</span>
            </a>
        </li>

        <!-- MULTI-STAGE: BXH VÒNG 1 (Khi Vòng 1 là Round Robin) -->
        <li class="sidebar-menu-item sidebar-multistage-item" id="sidebarMenuRRStandings1" style="display: none;">
            <a id="sidebarLinkRRStandings1" href="${pageContext.request.contextPath}/common/round-robin-standings.jsp?id=<%= tournamentId %>&format=ROUND_ROBIN&stage=1"
               class="sidebar-menu-link <%= "standings1".equals(activeStep) || ("standings".equals(activeStep) && !"2".equals(request.getParameter("stage"))) ? "active" : "" %>">
                <i class="fa-solid fa-ranking-star menu-icon text-gold"></i>
                <span>BXH Vòng 1</span>
            </a>
        </li>

        <!-- MULTI-STAGE: BXH VÒNG 2 (Khi Vòng 2 là Round Robin) -->
        <li class="sidebar-menu-item sidebar-multistage-item" id="sidebarMenuRRStandings2" style="display: none;">
            <a id="sidebarLinkRRStandings2" href="${pageContext.request.contextPath}/common/round-robin-standings.jsp?id=<%= tournamentId %>&format=ROUND_ROBIN&stage=2"
               class="sidebar-menu-link <%= "standings2".equals(activeStep) || ("standings".equals(activeStep) && "2".equals(request.getParameter("stage"))) ? "active" : "" %>">
                <i class="fa-solid fa-ranking-star menu-icon text-gold"></i>
                <span>BXH Vòng 2</span>
            </a>
        </li>

        <!-- MỤC RIÊNG CHO GROUP STAGE: BẢNG XẾP HẠNG VÒNG BẢNG -->
        <li class="sidebar-menu-item" id="sidebarMenuGroupStandings" style="<%= "GROUP_STAGE".equalsIgnoreCase(format) ? "" : "display: none;" %>">
            <a href="${pageContext.request.contextPath}/common/group-standing.jsp?id=<%= tournamentId %>&format=GROUP_STAGE"
               class="sidebar-menu-link <%= "group-standing".equals(activeStep) ? "active" : "" %>">
                <i class="fa-solid fa-ranking-star menu-icon text-gold"></i>
                <span>BXH Vòng Bảng</span>
            </a>
        </li>

        <!-- MULTI-STAGE: VÒNG 1 (Stage 1 - SƠ ĐỒ / LỊCH ĐẤU & TỈ SỐ) -->
        <li class="sidebar-menu-item sidebar-multistage-item" id="sidebarMenuStage1" style="<%= isMultiStage ? "" : "display: none;" %>">
            <a id="sidebarLinkStage1" href="${pageContext.request.contextPath}/common/<%= targetBracketUrlStage1 %>?id=<%= tournamentId %>&stage=1<%= (seriesId != null && !seriesId.isEmpty()) ? ("&seriesId=" + seriesId) : "" %>"
               class="sidebar-menu-link <%= "stage1".equals(activeStep) || ("bracket".equals(activeStep) && "1".equals(request.getParameter("stage"))) || ("bracket".equals(activeStep) && request.getParameter("stage") == null && isMultiStage) ? "active" : "" %>">
                <i class="fa-solid fa-diagram-project menu-icon text-mint"></i>
                <span id="sidebarTextStage1">Trận Đấu Vòng 1</span>
            </a>
        </li>

        <!-- MULTI-STAGE: VÒNG 2 (Stage 2 - SƠ ĐỒ / LỊCH ĐẤU & TỈ SỐ) -->
        <li class="sidebar-menu-item sidebar-multistage-item" id="sidebarMenuStage2" style="<%= isMultiStage ? "" : "display: none;" %>">
            <a id="sidebarLinkStage2" href="${pageContext.request.contextPath}/common/<%= targetBracketUrlStage2 %>?id=<%= tournamentId %>&stage=2<%= (seriesId != null && !seriesId.isEmpty()) ? ("&seriesId=" + seriesId) : "" %>"
               class="sidebar-menu-link <%= "stage2".equals(activeStep) || ("bracket".equals(activeStep) && "2".equals(request.getParameter("stage"))) ? "active" : "" %>">
                <i class="fa-solid fa-trophy menu-icon text-gold"></i>
                <span id="sidebarTextStage2">Trận Đấu Vòng 2</span>
            </a>
        </li>

        <!-- SINGLE-STAGE: SƠ ĐỒ NHÁNH / LỊCH ĐẤU & TỈ SỐ -->
        <li class="sidebar-menu-item" id="sidebarMenuSingleStage" style="<%= isMultiStage ? "display: none;" : "" %>">
            <a href="${pageContext.request.contextPath}/common/<%= targetBracketUrl %>?id=<%= tournamentId %>&format=<%= format %><%= (seriesId != null && !seriesId.isEmpty()) ? ("&seriesId=" + seriesId) : "" %>"
               class="sidebar-menu-link <%= ("bracket".equals(activeStep) || "step3".equals(activeStep) || "gsl".equals(activeStep)) && !isMultiStage ? "active" : "" %>">
                <i class="fa-solid <%= "ROUND_ROBIN".equalsIgnoreCase(format) ? "fa-calendar-days" : (("GROUP_STAGE".equalsIgnoreCase(format) || "GSL".equalsIgnoreCase(format)) ? "fa-layer-group" : ("SWISS_LITE".equalsIgnoreCase(format) || "SWISS".equalsIgnoreCase(format) ? "fa-diagram-project" : "fa-diagram-project")) %> menu-icon"></i>
                <span><%= "ROUND_ROBIN".equalsIgnoreCase(format) ? "Lịch Thi Đấu & Tỉ Số" : ("GROUP_STAGE".equalsIgnoreCase(format) ? "Vòng Bảng & Tỉ Số" : ("GSL".equalsIgnoreCase(format) ? "Bảng Đấu GSL & Tỉ Số" : ("SWISS_LITE".equalsIgnoreCase(format) || "SWISS".equalsIgnoreCase(format) ? "Vòng Swiss & Tỉ Số" : "Sơ Đồ Nhánh & Tỉ Số"))) %></span>
            </a>
        </li>

        <% if (hasSeries && !leagueSeries && !eloSeriesSidebar) { %>
        <!-- TỔNG KẾT GIẢI ĐẤU -->
        <li class="sidebar-menu-item" id="sidebarMenuSummary">
            <a href="${pageContext.request.contextPath}/rolling/tournament-summary?id=<%= tournamentId %>&seriesId=<%= seriesId %>"
               class="sidebar-menu-link <%= "summary".equals(activeStep) ? "active" : "" %>">
                <i class="fa-solid fa-medal menu-icon text-gold"></i>
                <span>Tổng Kết Giải Đấu</span>
            </a>
        </li>
        <% } %>
    </ul>
    </nav>
    <% } %>

</aside>

<script>
(function() {
    document.querySelectorAll('.tournament-sidebar .sidebar-menu-link.active').forEach(function(link) {
        link.setAttribute('aria-current', 'page');
    });
    var tid = '<%= tournamentId %>';
    if (!tid) return;
    try {
        var dbIsMulti = <%= isMultiStage ? "true" : "false" %>;
        var dbS1Format = '<%= stage1Format %>';
        var dbS2Format = '<%= stage2Format %>';

        var tType = localStorage.getItem('tourma_type_' + tid);
        var multiCfgRaw = localStorage.getItem('tourma_multi_config_' + tid);
        var hasSavedTournament = <%= hasTournament ? "true" : "false" %>;
        var isMulti = hasSavedTournament ? dbIsMulti : (tType === 'MULTI_STAGE');
        var m1 = document.getElementById('sidebarMenuStage1');
        var m2 = document.getElementById('sidebarMenuStage2');
        var sSingle = document.getElementById('sidebarMenuSingleStage');
        var link1 = document.getElementById('sidebarLinkStage1');
        var link2 = document.getElementById('sidebarLinkStage2');
        var menuRR = document.getElementById('sidebarMenuRRStandings');
        var menuRR1 = document.getElementById('sidebarMenuRRStandings1');
        var menuRR2 = document.getElementById('sidebarMenuRRStandings2');
        var menuMG = document.getElementById('sidebarMenuManageGroup');
        var menuGS = document.getElementById('sidebarMenuGroupStandings');

        if (isMulti) {
            if (m1) m1.style.display = '';
            if (m2) m2.style.display = '';
            if (sSingle) sSingle.style.display = 'none';
            if (menuRR) menuRR.style.display = 'none';

            var s1Format = dbS1Format || 'SINGLE_ELIMINATION';
            var s2Format = dbS2Format || 'SINGLE_ELIMINATION';

            if (!hasSavedTournament && multiCfgRaw) {
                try {
                    var mCfg = JSON.parse(multiCfgRaw);
                    if (mCfg.stage1Format) s1Format = mCfg.stage1Format;
                    if (mCfg.stage2Format) s2Format = mCfg.stage2Format;
                } catch(e) {}
            }

                var getPageForFormat = function(fmt) {
                    if (fmt === 'SINGLE_ELIMINATION') return 'single-elimination.jsp';
                    if (fmt === 'DOUBLE_ELIMINATION') return 'double-elimination.jsp';
                    if (fmt === 'ROUND_ROBIN') return 'round-robin.jsp';
                    if (fmt === 'GROUP_STAGE') return 'group-stage.jsp';
                    if (fmt === 'GSL') return 'gsl.jsp';
                    if (fmt === 'SWISS_LITE' || fmt === 'SWISS') return 'swiss-stage.jsp';
                    return 'single-elimination.jsp';
                };

                var seriesId = '<%= seriesId %>';
                var sParam = (seriesId && seriesId !== 'null' && seriesId !== '') ? ('&seriesId=' + seriesId) : '';
                if (link1) link1.href = '${pageContext.request.contextPath}/common/' + getPageForFormat(s1Format) + '?id=' + tid + '&stage=1' + sParam;
                if (link2) link2.href = '${pageContext.request.contextPath}/common/' + getPageForFormat(s2Format) + '?id=' + tid + '&stage=2' + sParam;

                // Display BXH Vong 1 if Stage 1 is Round Robin
                if (s1Format === 'ROUND_ROBIN' && menuRR1) {
                    menuRR1.style.display = '';
                } else if (menuRR1) {
                    menuRR1.style.display = 'none';
                }

                // Display BXH Vong 2 if Stage 2 is Round Robin
                if (s2Format === 'ROUND_ROBIN' && menuRR2) {
                    menuRR2.style.display = '';
                } else if (menuRR2) {
                    menuRR2.style.display = 'none';
                }

                // Display Group Stage / GSL items if Stage 1 is Group Stage or GSL
                if (s1Format === 'GROUP_STAGE' || s1Format === 'GSL') {
                    if (menuMG) menuMG.style.display = '';
                    if (menuGS) menuGS.style.display = (s1Format === 'GROUP_STAGE') ? '' : 'none';
                }
            }

        var localFmt = localStorage.getItem('tourma_format_' + tid);
        if (!hasSavedTournament && !isMulti && localFmt && sSingle) {
            localFmt = localFmt.toUpperCase();
            var page = 'single-elimination.jsp';
            if (localFmt === 'DOUBLE_ELIMINATION') page = 'double-elimination.jsp';
            else if (localFmt === 'ROUND_ROBIN') page = 'round-robin.jsp';
            else if (localFmt === 'GROUP_STAGE') page = 'group-stage.jsp';
            else if (localFmt === 'GSL') page = 'gsl.jsp';
            else if (localFmt === 'SWISS_LITE' || localFmt === 'SWISS') page = 'swiss-stage.jsp';

            var aLink = sSingle.querySelector('a');
            if (aLink) {
                var seriesId = '<%= seriesId %>';
                aLink.href = '${pageContext.request.contextPath}/common/' + page + '?id=' + tid + '&format=' + localFmt + (seriesId ? ('&seriesId=' + seriesId) : '');
            }
            if (menuMG) {
                menuMG.style.display = (localFmt === 'GROUP_STAGE' || localFmt === 'GSL') ? '' : 'none';
            }
        }
    } catch (e) {}
})();
</script>
