<%@page contentType="text/html" pageEncoding="UTF-8"%>
<%@taglib prefix="tourma" tagdir="/WEB-INF/tags"%>
<%@taglib prefix="c" uri="http://java.sun.com/jsp/jstl/core"%>
<%@page import="dao.TournamentDAO"%>
<%@page import="dao.ParticipantDAO"%>
<%@page import="model.Tournament"%>
<%@page import="model.Team"%>
<%@page import="java.util.List"%>
<%
    String tourneyId = request.getParameter("id");
    String safeTourneyId = (tourneyId != null) ? tourneyId : "";
    String tourneyName = "Giải Đấu Vòng Tròn Tính Điểm";
    String teamsJson = "[]";
    String dbMatchesJson = "[]";
    String dbTournamentStatus = "DRAFT";
    String stageParam = request.getParameter("stage");
    int currentStage = (stageParam != null && "2".equals(stageParam.trim())) ? 2 : 1;
    String activeStepVal = (currentStage == 2) ? "stage2" : "stage1";
    int cutTarget = 0;
    String tournamentType = "SINGLE_STAGE";
    String dbStage1Status = "PENDING";
    String dbStage2Teams = null;
    String dbMultiStageConfig = null;

    if (tourneyId != null && !tourneyId.trim().isEmpty()) {
        try {
                TournamentDAO tDao = new TournamentDAO();
                Tournament t = tDao.getTournamentById(tourneyId, false);
                if (t != null) {
                    if (t.getName() != null && !t.getName().trim().isEmpty()) {
                        tourneyName = t.getName();
                    }
                    if (t.getStatus() != null && !t.getStatus().trim().isEmpty()) {
                        dbTournamentStatus = t.getStatus().trim();
                    }
                    if (t.getStage1Status() != null && !t.getStage1Status().trim().isEmpty()) {
                        dbStage1Status = t.getStage1Status().trim();
                    }
                    if (t.getTournamentType() != null && !t.getTournamentType().trim().isEmpty()) {
                        tournamentType = t.getTournamentType();
                    }
                    if ("MULTI_STAGE".equals(tournamentType) && currentStage == 1) {
                        cutTarget = t.getAdvancingSeatsCount();
                    }
                    dbStage2Teams = t.getStage2Teams();
                    dbMultiStageConfig = t.getMultiStageConfig();
                }
            if (request.getAttribute("dbStage2Teams") != null) {
                dbStage2Teams = (String) request.getAttribute("dbStage2Teams");
            }
            if (request.getAttribute("dbMultiStageConfig") != null) {
                dbMultiStageConfig = (String) request.getAttribute("dbMultiStageConfig");
            }
            ParticipantDAO pDao = new ParticipantDAO();
            List<Team> plist = pDao.getTeamsByTournamentId(tourneyId);
            if (plist != null && !plist.isEmpty()) {
                StringBuilder sb = new StringBuilder("[");
                for (int i = 0; i < plist.size(); i++) {
                    if (i > 0) sb.append(",");
                    Team tm = plist.get(i);
                    String tName = tm != null ? tm.getName() : null;
                    if (tName == null || tName.trim().isEmpty()) {
                        tName = tm != null ? tm.getRawName() : null;
                    }
                    if (tName == null || tName.trim().isEmpty()) {
                        tName = "Đội #" + (i + 1);
                    }
                    sb.append("{\"id\":\"").append(tm.getId()).append("\",\"name\":\"").append(tName.replace("\"", "\\\"")).append("\",\"seed\":").append(tm.getOriginalSeed()).append("}");
                }
                sb.append("]");
                teamsJson = sb.toString();
            }

            dao.RoundRobinDAO rrDao = new dao.RoundRobinDAO();
            String jsonM = rrDao.getMatchesJsonForFrontend(tourneyId, currentStage);
            if (jsonM != null && !jsonM.trim().isEmpty() && !jsonM.trim().equals("[]")) {
                dbMatchesJson = jsonM;
            }
        } catch (Exception e) {}
    }
    if (request.getAttribute("dbMatchesJson") != null) {
        String reqJson = (String) request.getAttribute("dbMatchesJson");
        if (reqJson != null && !reqJson.trim().isEmpty() && !reqJson.trim().equals("[]")) {
            dbMatchesJson = reqJson;
        }
    }
    if (currentStage == 2 && !("LOCKED".equals(dbStage1Status) || "COMPLETED".equals(dbStage1Status))) {
        dbMatchesJson = "[]";
        dbStage2Teams = null;
    }
%>
<!DOCTYPE html>
<html lang="vi">
    <head>
        <!-- Favicon -->
        <link rel="icon" type="image/svg+xml" href="${pageContext.request.contextPath}/images/trophy-gradient-icon.svg">
        <link rel="alternate icon" href="${pageContext.request.contextPath}/images/trophy-gradient-icon.svg">
        <meta charset="UTF-8">
        <meta name="viewport" content="width=device-width, initial-scale=1.0">
        <tourma:page-title label="Lịch đấu vòng tròn" contextName="<%= tourneyName %>" />

        <!-- Google Font Readex Pro -->
        <link rel="preconnect" href="https://fonts.googleapis.com">
        <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
        <link href="https://fonts.googleapis.com/css2?family=Readex+Pro:wght@400;500;600;700&display=swap" rel="stylesheet">

        <!-- FontAwesome Icons -->
        <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.4.0/css/all.min.css">

        <!-- Main Stylesheets -->
        <link rel="stylesheet" href="${pageContext.request.contextPath}/css/style.css">
        <link rel="stylesheet" href="${pageContext.request.contextPath}/css/sidebar.css?v=18">
        <link rel="stylesheet" href="${pageContext.request.contextPath}/css/bracket-card.css">
        <link rel="stylesheet" href="${pageContext.request.contextPath}/css/bracket-viewport.css">
        <link rel="stylesheet" href="${pageContext.request.contextPath}/css/match-card.css">
        <link rel="stylesheet" href="${pageContext.request.contextPath}/css/popup.css?v=5">
        <link rel="stylesheet" href="${pageContext.request.contextPath}/css/round-robin.css">
        <link rel="stylesheet" href="${pageContext.request.contextPath}/css/final-stage-popup.css">
        <link rel="stylesheet" href="${pageContext.request.contextPath}/css/stage-end-popup.css">
        <link rel="stylesheet" href="${pageContext.request.contextPath}/css/empty-team-alert.css">
    <script src="${pageContext.request.contextPath}/js/theme.js?v=20261125"></script>
<link rel="stylesheet" href="${pageContext.request.contextPath}/css/design-tokens.css?v=20261125">
<link rel="stylesheet" href="${pageContext.request.contextPath}/css/ui-base.css?v=18">
<link rel="stylesheet" href="${pageContext.request.contextPath}/css/tournament-workspace.css?v=18">
<link rel="stylesheet" href="${pageContext.request.contextPath}/css/tournament-screen.css?v=4">
</head>
    <body class="ui-page tournament-workspace league-page">
        <!-- Empty Team Alert Component -->
        <jsp:include page="/common/component/empty-team-alert.jsp"/>

        <!-- Final Stage Popup Banner -->
        <jsp:include page="/common/component/final-stage-popup.jsp"/>

        <!-- Stage End Popup Component -->
        <jsp:include page="/common/component/stage-end-popup.jsp"/>

        <!-- Stage Finish Alert Component (Locked Stage 2) -->

        <!-- Header Component -->
        <jsp:include page="/common/component/header.jsp">
            <jsp:param name="active" value="tournaments"/><jsp:param name="themeToggle" value="true"/>
        </jsp:include>

        <!-- Sidebar Component -->
        <div class="tournament-shell"><details class="tournament-navigation" open><summary>Điều hướng giải đấu</summary><jsp:include page="/common/component/sidebar.jsp">
            <jsp:param name="activeStep" value="<%= activeStepVal %>"/>
            <jsp:param name="format" value="ROUND_ROBIN"/>
            <jsp:param name="id" value="<%= safeTourneyId %>"/>
        </jsp:include></details>

        <!-- Main Content Area -->
        <main class="se-main round-robin-container">

            <!-- Top Control Bar -->
            <div class="rr-control-bar">
                <div class="rr-info-group">
                    <h1 class="rr-tourney-title">
                        <i class="fa-solid fa-trophy text-gold"></i>
                        <span><%= tourneyName %></span>
                    </h1>
                    <span class="format-badge-rr" title="Round Robin"><%= (currentStage == 2) ? "S2 · RR" : "RR" %></span>
                    <span id="tournamentTeamCountBadge" class="team-count-badge">0 Đội</span>
                    <span id="rrAdvancingBadge" class="format-badge-pill" data-ui-style="round-robin-jsp-001" style="display: <%= (currentStage == 1 && cutTarget > 1) ? "inline-flex" : "none" %>;">
                        <i class="fa-solid fa-trophy" data-ui-style="round-robin-jsp-002"></i>
                        <span id="rrAdvancingText"><%= cutTarget %> Đội đi tiếp</span>
                    </span>
                </div>

                <div class="rr-actions-group" data-ui-style="round-robin-jsp-003" style="display: flex;">
                    <!-- Standalone Reset Bracket / Tournament Action Button -->
                    <button type="button" class="btn-reset-bracket-action" onclick="window.TourmaRoundRobin.openResetModal()" title="Xóa toàn bộ kết quả và thiết lập lại từ đầu">
                        <i class="fa-solid fa-rotate-right"></i> Reset
                    </button>

                    <!-- View Mode Segmented Toggle Buttons (Fixtures List ↔ Standings Table) -->
                    <div class="view-mode-toggle-group">
                        <a href="${pageContext.request.contextPath}/common/round-robin.jsp?id=<%= safeTourneyId %>&format=ROUND_ROBIN<%= (currentStage == 2) ? "&stage=2" : "" %>"
                           class="btn-view-toggle active" data-ui-style="round-robin-jsp-004">
                            <i class="fa-solid fa-calendar-days"></i> Lịch
                        </a>
                        <a href="${pageContext.request.contextPath}/common/round-robin-standings.jsp?id=<%= safeTourneyId %>&format=ROUND_ROBIN<%= (currentStage == 2) ? "&stage=2" : "" %>"
                           class="btn-view-toggle" data-ui-style="round-robin-jsp-005">
                            <i class="fa-solid fa-ranking-star"></i> BXH
                        </a>
                    </div>
                </div>
            </div>
            <jsp:include page="/common/component/stage-finish-alert.jsp" />
            <jsp:include page="/common/component/elo-qualifier-banner.jsp">
                <jsp:param name="eloQualifierTournament" value='<%= tourneyId == null ? "" : tourneyId %>'/>
                <jsp:param name="stage" value="<%= currentStage %>"/>
            </jsp:include>

            <!-- DIRECT EMPTY ALERT CONTAINER (Shown when team count < 2) -->
            <div id="rrEmptyAlertContainer" data-ui-style="round-robin-jsp-006" style="display: none;"></div>

            <!-- Horizontal Round Selector Bar (Pill Tabs) -->
            <div id="rrRoundSelectorBar" class="rr-round-selector-bar">
                <!-- Injected via JavaScript -->
            </div>

            <!-- Fixtures Match Grid Container -->
            <div id="rrFixturesContainer" class="rr-fixtures-container">
                <!-- Dynamic Round Sections Injected by JS -->
            </div>

            <!-- Confirmation Modal for Reset Tournament -->
            <div id="rrResetModalBackdrop" class="tourma-modal-backdrop" style="display: none;" onclick="if(event.target === this) window.TourmaRoundRobin.closeResetModal();">
                <div class="tourma-modal-card" data-ui-style="round-robin-jsp-007" onclick="event.stopPropagation();">
                    <div class="modal-header-bar" data-ui-style="round-robin-jsp-008">
                        <div class="modal-header-title" data-ui-style="round-robin-jsp-009" style="display: flex;">
                            <i class="fa-solid fa-rotate-right"></i>
                            <span>Xác Nhận Reset Toàn Bộ Giải</span>
                        </div>
                        <button type="button" class="modal-close-btn" onclick="window.TourmaRoundRobin.closeResetModal()" title="Đóng">
                            <i class="fa-solid fa-xmark"></i>
                        </button>
                    </div>

                    <div class="modal-body-content" data-ui-style="round-robin-jsp-010">
                        <div data-ui-style="round-robin-jsp-011">
                            <strong data-ui-style="round-robin-jsp-012">⚠️ Cảnh báo quan trọng:</strong><br>
                            Hành động này sẽ <strong data-ui-style="round-robin-jsp-013">XÓA TOÀN BỘ tỷ số và kết quả của tất cả các vòng</strong>, đưa Bảng Xếp Hạng về 0 điểm ban đầu.
                        </div>
                        <p data-ui-style="round-robin-jsp-014">
                            Bạn có chắc chắn muốn thiết lập lại toàn bộ giải đấu không?
                        </p>
                    </div>

                    <div class="modal-footer-bar" data-ui-style="round-robin-jsp-015" style="display: flex;">
                        <button type="button" class="btn btn-secondary" onclick="window.TourmaRoundRobin.closeResetModal()" data-ui-style="round-robin-jsp-016">Hủy Bỏ</button>
                        <button type="button" class="btn" data-ui-style="round-robin-jsp-017" onclick="window.TourmaRoundRobin.confirmResetTournament()">
                            <i class="fa-solid fa-rotate-right"></i> Xác Nhận Reset
                        </button>
                    </div>
                </div>
            </div>

        </main></div>

        <!-- Score Edit Popup Component -->
        <jsp:include page="/common/component/popup.jsp"/>

        <jsp:include page="/common/component/tournament-config-state.jsp"/>
        <!-- Scripts -->
        <script src="${pageContext.request.contextPath}/js/bracket-algorithm.js"></script>
        <script src="${pageContext.request.contextPath}/js/double-elimination-algorithm.js"></script>
        <script src="${pageContext.request.contextPath}/js/round-robin-algorithm.js"></script>
        <script src="${pageContext.request.contextPath}/js/match-card.js?v=fixture-actions-1"></script>
        <script src="${pageContext.request.contextPath}/js/popup.js"></script>
        <script src="${pageContext.request.contextPath}/js/final-stage-popup.js?v=elo-qualifier"></script>
        <script src="${pageContext.request.contextPath}/js/empty-team-alert.js"></script>
        <script src="${pageContext.request.contextPath}/js/stage-finish-alert.js"></script>
        <script src="${pageContext.request.contextPath}/js/round-control-helper.js"></script>
        <script src="${pageContext.request.contextPath}/js/round-robin.js?v=db-match-storage"></script>

        <script>
            window.TourmaContextPath = '${pageContext.request.contextPath}';
            window.TourmaDbStage1Status = window.TourmaDbStage1Status || {};
            window.TourmaDbStage1Status["<%= (tourneyId != null && !tourneyId.trim().isEmpty()) ? tourneyId : "demo" %>"] = "<%= dbStage1Status %>";
            window.TourmaDbTournamentStatus = window.TourmaDbTournamentStatus || {};
            window.TourmaDbTournamentStatus["<%= (tourneyId != null && !tourneyId.trim().isEmpty()) ? tourneyId : "demo" %>"] = "<%= dbTournamentStatus %>";
            window.addEventListener('DOMContentLoaded', function () {
                var tourneyId = "<%= (tourneyId != null && !tourneyId.trim().isEmpty()) ? tourneyId : "demo" %>";
                var dbTournamentStatus = "<%= dbTournamentStatus %>";
                // Sync DB status to localStorage so FinalStagePopup reads correct state
                if (dbTournamentStatus === 'COMPLETED') {
                    try { localStorage.setItem('tourma_final_locked_' + tourneyId, 'true'); } catch(e) {}
                } else {
                    try {
                        localStorage.removeItem('tourma_final_locked_' + tourneyId);
                        localStorage.removeItem('tourma_champion_' + tourneyId);
                        localStorage.removeItem('tourma_final_champion_' + tourneyId);
                    } catch(e) {}
                }
                var tType = "<%= tournamentType %>";
                try { localStorage.setItem('tourma_type_' + tourneyId, tType); } catch(e) {}
                var preloadedTeams = <%= teamsJson %>;
                var currentStage = <%= currentStage %>;
                var cutTarget = <%= cutTarget %>;

                if (currentStage === 2) {
                    var advCount = <%= cutTarget %>;
                    var dbMultiCfg = <%= (dbMultiStageConfig != null && !dbMultiStageConfig.trim().isEmpty() && !dbMultiStageConfig.trim().equals("{}")) ? dbMultiStageConfig : "null" %>;
                    var multiCfg = dbMultiCfg;
                    if (!multiCfg) {
                        try {
                            multiCfg = JSON.parse(localStorage.getItem('tourma_multi_config_' + tourneyId));
                        } catch(e) {}
                    }
                    if (multiCfg && multiCfg.stage1Config) {
                        advCount = multiCfg.stage1Config.advanceCount || multiCfg.stage1Config.totalAdvanceCount || 0;
                    }
                    if (!advCount || advCount <= 1) {
                        try {
                            var rawAdv = localStorage.getItem('tourma_advance_count_' + tourneyId) || localStorage.getItem('tourma_cut_target_' + tourneyId);
                            if (rawAdv) advCount = parseInt(rawAdv, 10);
                        } catch(e) {}
                    }

                    var s2TeamsRaw = <%= (dbStage2Teams != null && !dbStage2Teams.trim().isEmpty() && !dbStage2Teams.trim().equals("[]")) ? dbStage2Teams : "null" %>;
                    if (s2TeamsRaw && s2TeamsRaw.length > 0) {
                        preloadedTeams = s2TeamsRaw.filter(function(t) {
                            var n = (typeof t === 'object') ? (t.name || t.rawName || '') : String(t);
                            return n !== 'BYE' && n.trim() !== '';
                        });
                    } else preloadedTeams = [];
                    cutTarget = 0; // Stage 2 plays to find a champion!
                }
                window.TourmaRoundRobin.init(tourneyId, <%= dbMatchesJson %>, preloadedTeams, currentStage, cutTarget);
            });
        </script>
    </body>
</html>
