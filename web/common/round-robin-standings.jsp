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
    String tourneyName = "Bảng Xếp Hạng Giải Đấu";
    String teamsJson = "[]";
    String dbMatchesJson = "[]";
    String stageParam = request.getParameter("stage");
    int currentStage = (stageParam != null && "2".equals(stageParam.trim())) ? 2 : 1;
    String activeStepVal = (currentStage == 2) ? "standings2" : "standings1";
    String currentStageStr = (currentStage == 2) ? "2" : "1";
    int cutTarget = 0;
    String dbStage1Status = "PENDING";
    String dbTournamentStatus = "DRAFT";
    String dbStage2Teams = null;
    String dbMultiStageConfig = null;
    dao.LeagueSeasonDAO.StandingZones leagueZones = null;

    if (tourneyId != null && !tourneyId.trim().isEmpty()) {
        try {
            TournamentDAO tDao = new TournamentDAO();
            Tournament t = tDao.getTournamentById(tourneyId, false);
            if (t != null) {
                if (currentStage == 1 && t.getSeriesId() != null) {
                    model.Series series = new dao.SeriesDAO().getSeriesById(t.getSeriesId());
                    if (series != null && "LEAGUE_SYSTEM".equals(series.getRankingModel())) {
                        try {
                            leagueZones = new dao.LeagueSeasonDAO().getStandingZones(t.getId());
                        } catch (Exception e) {
                            application.log("Không thể tải vùng chuyển hạng League.", e);
                        }
                    }
                }
                if (t.getName() != null && !t.getName().trim().isEmpty()) {
                    tourneyName = t.getName();
                }
                if ("MULTI_STAGE".equals(t.getTournamentType()) && currentStage == 1) {
                    cutTarget = t.getAdvancingSeatsCount();
                }
                dbStage1Status = t.getStage1Status() == null ? "PENDING" : t.getStage1Status();
                dbTournamentStatus = t.getStatus() == null ? "DRAFT" : t.getStatus();
                dbStage2Teams = t.getStage2Teams();
                dbMultiStageConfig = t.getMultiStageConfig();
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
%>
<!DOCTYPE html>
<html lang="vi">
    <head>
        <!-- Favicon -->
        <link rel="icon" type="image/svg+xml" href="${pageContext.request.contextPath}/images/trophy-gradient-icon.svg">
        <link rel="alternate icon" href="${pageContext.request.contextPath}/images/trophy-gradient-icon.svg">
        <meta charset="UTF-8">
        <meta name="viewport" content="width=device-width, initial-scale=1.0">
        <tourma:page-title label="BXH vòng tròn" contextName="<%= tourneyName %>" />

        <!-- Google Font Readex Pro -->
        <link rel="preconnect" href="https://fonts.googleapis.com">
        <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
        <link href="https://fonts.googleapis.com/css2?family=Readex+Pro:wght@400;500;600;700&display=swap" rel="stylesheet">

        <!-- FontAwesome Icons -->
        <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.4.0/css/all.min.css">

        <!-- Main Stylesheets -->
        <link rel="stylesheet" href="${pageContext.request.contextPath}/css/style.css">
        <link rel="stylesheet" href="${pageContext.request.contextPath}/css/sidebar.css?v=18">
        <link rel="stylesheet" href="${pageContext.request.contextPath}/css/popup.css?v=5">
        <link rel="stylesheet" href="${pageContext.request.contextPath}/css/round-robin.css">
        <link rel="stylesheet" href="${pageContext.request.contextPath}/css/round-robin-standings.css?v=league-form-2">
        <link rel="stylesheet" href="${pageContext.request.contextPath}/css/final-stage-popup.css">
        <link rel="stylesheet" href="${pageContext.request.contextPath}/css/stage-finish-alert.css">
        <link rel="stylesheet" href="${pageContext.request.contextPath}/css/empty-team-alert.css">
    <script src="${pageContext.request.contextPath}/js/theme.js?v=20261125"></script>
<link rel="stylesheet" href="${pageContext.request.contextPath}/css/design-tokens.css?v=league-form-3">
<link rel="stylesheet" href="${pageContext.request.contextPath}/css/ui-base.css?v=18">
<link rel="stylesheet" href="${pageContext.request.contextPath}/css/tournament-workspace.css?v=18">
<link rel="stylesheet" href="${pageContext.request.contextPath}/css/tournament-screen.css?v=4">
</head>
    <body class="ui-page tournament-workspace league-page">
        <!-- Empty Team Alert Component -->
        <jsp:include page="/common/component/empty-team-alert.jsp"/>

        <!-- Stage Finish Alert Component (Locked Stage 2) -->
        <jsp:include page="/common/component/stage-finish-alert.jsp"/>
            <jsp:include page="/common/component/elo-qualifier-banner.jsp">
                <jsp:param name="eloQualifierTournament" value='<%= tourneyId == null ? "" : tourneyId %>'/>
                <jsp:param name="stage" value="<%= currentStage %>"/>
            </jsp:include>

        <jsp:include page="/common/component/stage-end-popup.jsp"/>
        <!-- Final Stage Popup Banner -->
        <jsp:include page="/common/component/final-stage-popup.jsp"/>

        <!-- Header Component -->
        <jsp:include page="/common/component/header.jsp">
            <jsp:param name="active" value="tournaments"/><jsp:param name="themeToggle" value="true"/>
        </jsp:include>

        <!-- Sidebar Component (Active: standings) -->
        <div class="tournament-shell"><details class="tournament-navigation" open><summary>Điều hướng giải đấu</summary><jsp:include page="/common/component/sidebar.jsp">
            <jsp:param name="activeStep" value="<%= activeStepVal %>"/>
            <jsp:param name="format" value="ROUND_ROBIN"/>
            <jsp:param name="id" value="<%= safeTourneyId %>"/>
            <jsp:param name="stage" value="<%= currentStageStr %>"/>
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
                    <span id="rrAdvancingBadge" class="format-badge-pill" data-ui-style="round-robin-standings-jsp-001" style="display: <%= (currentStage == 1 && cutTarget > 1) ? "inline-flex" : "none" %>;">
                        <i class="fa-solid fa-trophy" data-ui-style="round-robin-standings-jsp-002"></i>
                        <span id="rrAdvancingText"><%= cutTarget %> Đội đi tiếp</span>
                    </span>
                </div>

                <div class="rr-actions-group" data-ui-style="round-robin-standings-jsp-003" style="display: flex;">
                    <!-- Standalone Reset Bracket / Tournament Action Button -->
                    <button type="button" class="btn-reset-bracket-action" onclick="window.TourmaRoundRobinStandings.openResetModal()" title="Xóa toàn bộ kết quả và thiết lập lại từ đầu">
                        <i class="fa-solid fa-rotate-right"></i> Reset
                    </button>

                    <!-- View Mode Segmented Toggle Buttons (Fixtures List ↔ Standings Table) -->
                    <div class="view-mode-toggle-group">
                        <a href="${pageContext.request.contextPath}/common/round-robin.jsp?id=<%= safeTourneyId %>&format=ROUND_ROBIN<%= (currentStage == 2) ? "&stage=2" : "" %>"
                           class="btn-view-toggle" data-ui-style="round-robin-standings-jsp-004">
                            <i class="fa-solid fa-calendar-days"></i> Lịch
                        </a>
                        <a href="${pageContext.request.contextPath}/common/round-robin-standings.jsp?id=<%= safeTourneyId %>&format=ROUND_ROBIN<%= (currentStage == 2) ? "&stage=2" : "" %>"
                           class="btn-view-toggle active" data-ui-style="round-robin-standings-jsp-005">
                            <i class="fa-solid fa-ranking-star"></i> BXH
                        </a>
                    </div>
                </div>
            </div>

            <!-- Confirmation Modal for Reset Tournament -->
            <div id="rrResetModalBackdrop" class="tourma-modal-backdrop" style="display: none;" onclick="if(event.target === this) window.TourmaRoundRobinStandings.closeResetModal();">
                <div class="tourma-modal-card" data-ui-style="round-robin-standings-jsp-006" onclick="event.stopPropagation();">
                    <div class="modal-header-bar" data-ui-style="round-robin-standings-jsp-007">
                        <div class="modal-header-title" data-ui-style="round-robin-standings-jsp-008" style="display: flex;">
                            <i class="fa-solid fa-rotate-right"></i>
                            <span>Xác Nhận Reset Toàn Bộ Giải</span>
                        </div>
                        <button type="button" class="modal-close-btn" onclick="window.TourmaRoundRobinStandings.closeResetModal()" title="Đóng">
                            <i class="fa-solid fa-xmark"></i>
                        </button>
                    </div>

                    <div class="modal-body-content" data-ui-style="round-robin-standings-jsp-009">
                        <div data-ui-style="round-robin-standings-jsp-010">
                            <strong data-ui-style="round-robin-standings-jsp-011">⚠️ Cảnh báo quan trọng:</strong><br>
                            Hành động này sẽ <strong data-ui-style="round-robin-standings-jsp-012">XÓA TOÀN BỘ tỷ số và kết quả của tất cả các vòng</strong>, đưa Bảng Xếp Hạng về 0 điểm ban đầu.
                        </div>
                        <p data-ui-style="round-robin-standings-jsp-013">
                            Bạn có chắc chắn muốn thiết lập lại toàn bộ giải đấu không?
                        </p>
                    </div>

                    <div class="modal-footer-bar" data-ui-style="round-robin-standings-jsp-014" style="display: flex;">
                        <button type="button" class="btn btn-secondary" onclick="window.TourmaRoundRobinStandings.closeResetModal()" data-ui-style="round-robin-standings-jsp-015">Hủy Bỏ</button>
                        <button type="button" class="btn" data-ui-style="round-robin-standings-jsp-016" onclick="window.TourmaRoundRobinStandings.confirmResetTournament()">
                            <i class="fa-solid fa-rotate-right"></i> Xác Nhận Reset
                        </button>
                    </div>
                </div>
            </div>

            <!-- Standings Table Card -->
            <div class="rr-standings-card">
                <div class="rr-standings-header-bar">
                    <div class="rr-standings-title-left">
                        <i class="fa-solid fa-table-list text-mint"></i>
                        <span>Bảng Điểm Chi Tiết</span>
                    </div>
                    <div class="rr-points-rule-legend">
                        <span class="legend-item"><strong class="text-win">T</strong>: Thắng (3đ)</span>
                        <span class="legend-item"><strong class="text-draw">H</strong>: Hòa (1đ)</span>
                        <span class="legend-item"><strong class="text-loss">B</strong>: Bại (0đ)</span>
                    </div>
                </div>

                <div class="table-responsive">
                    <table class="rr-table">
                        <thead>
                            <tr>
                                <th class="th-rank">#</th>
                                <th class="th-team">Đội Tuyển</th>
                                <th class="th-num" title="Số trận đã đấu">Trận</th>
                                <th class="th-num" title="Thắng">T</th>
                                <th class="th-num" title="Hòa">H</th>
                                <th class="th-num" title="Bại">B</th>
                                <th class="th-num" title="Bàn thắng / Điểm ghi được">BT</th>
                                <th class="th-num" title="Bàn thua / Điểm bị ghi">BB</th>
                                <th class="th-num" title="Hiệu số (BT - BB)">HS</th>
                                <th class="th-pts" title="Tổng điểm">Điểm</th>
                                <th class="th-form" title="Phong độ 5 trận gần nhất">Phong Độ</th>
                            </tr>
                        </thead>
                        <tbody id="rrStandingsTableBody" <%= leagueZones == null ? "" :
                            ("data-league-promotion=\"" + leagueZones.promotion() + "\" data-league-relegation=\"" + leagueZones.relegation() + "\"") %>>
                            <!-- Dynamic Rows Rendered by JS -->
                        </tbody>
                    </table>
                </div>
            </div>

        </main></div>

        <jsp:include page="/common/component/tournament-config-state.jsp"/>
        <!-- Scripts -->
        <script src="${pageContext.request.contextPath}/js/bracket-algorithm.js"></script>
        <script src="${pageContext.request.contextPath}/js/round-robin-algorithm.js?v=20261101-rr-ranking"></script>
        <script src="${pageContext.request.contextPath}/js/final-stage-popup.js?v=elo-qualifier"></script>
        <script src="${pageContext.request.contextPath}/js/empty-team-alert.js"></script>
        <script src="${pageContext.request.contextPath}/js/stage-finish-alert.js"></script>
        <script src="${pageContext.request.contextPath}/js/round-robin-standings.js?v=league-zones-2"></script>

        <script>
            window.TourmaContextPath = '${pageContext.request.contextPath}';
            window.TourmaDbStage1Status = window.TourmaDbStage1Status || {};
            window.TourmaDbStage1Status['<%= safeTourneyId %>'] = '<%= dbStage1Status %>';
            window.TourmaDbTournamentStatus = window.TourmaDbTournamentStatus || {};
            window.TourmaDbTournamentStatus['<%= safeTourneyId %>'] = '<%= dbTournamentStatus %>';
            window.addEventListener('DOMContentLoaded', function () {
                var tourneyId = "<%= (tourneyId != null && !tourneyId.trim().isEmpty()) ? tourneyId : "demo" %>";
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
                var dbMatches = <%= dbMatchesJson %>;
                window.TourmaRoundRobinStandings.init(tourneyId, preloadedTeams, null, currentStage, cutTarget, dbMatches);
            });
        </script>
    </body>
</html>
