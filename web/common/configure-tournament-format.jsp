<%@page contentType="text/html" pageEncoding="UTF-8" %>
<%@taglib prefix="tourma" tagdir="/WEB-INF/tags"%>
<%@taglib prefix="c" uri="http://java.sun.com/jsp/jstl/core"%>
<%@page import="dao.TournamentDAO, model.Tournament" %>
<%
    boolean embeddedFormat = Boolean.TRUE.equals(request.getAttribute("standaloneFormatEmbedded"));
    boolean eloMainSetup = embeddedFormat && Boolean.TRUE.equals(request.getAttribute("eloMainSetup"));
    String tournamentId = request.getParameter("id");
    String currentFormat = request.getParameter("format");
    String currentType = request.getParameter("type"); // SINGLE_STAGE or MULTI_STAGE
    String seriesIdParam = request.getParameter("seriesId");
    String targetTeamCountParam = request.getParameter("targetTeamCount");
    String copiedFromParam = request.getParameter("copiedFrom");
    String copiedSourceTourneyNameParam = request.getParameter("copiedSourceTourneyName");
    Tournament currentTournament = null;
    String currentTierVal = "S";

    TournamentDAO tDao = new TournamentDAO();
    if (tournamentId != null && !tournamentId.trim().isEmpty()) {
        try {
            currentTournament = (Tournament) request.getAttribute("setupTournament");
            if (currentTournament == null || !tournamentId.equals(currentTournament.getId())) {
                currentTournament = tDao.getTournamentById(tournamentId, false);
            }
            if (currentTournament != null) {
                if ((currentFormat == null || currentFormat.trim().isEmpty()) && currentTournament.getFormat() != null) {
                    currentFormat = currentTournament.getFormat();
                }
                if ((currentType == null || currentType.trim().isEmpty()) && currentTournament.getTournamentType() != null) {
                    currentType = currentTournament.getTournamentType();
                }
                if ((seriesIdParam == null || seriesIdParam.trim().isEmpty()) && currentTournament.getSeriesId() != null) {
                    seriesIdParam = currentTournament.getSeriesId();
                }
                if (currentTournament.getTierName() != null && !currentTournament.getTierName().trim().isEmpty()) {
                    currentTierVal = currentTournament.getTierName().trim().toUpperCase();
                }
            }
        } catch (Exception e) {
            // Keep empty
        }
    }
    // The persisted target owns the Series scope, regardless of the URL parameter.
    if (currentTournament != null) seriesIdParam = currentTournament.getSeriesId();
    if (copiedFromParam != null && !copiedFromParam.trim().isEmpty()
            && !tDao.canCopyTournamentConfig(copiedFromParam, tournamentId)) {
        response.sendError(400, "Nguồn sao chép không hợp lệ. Giải con chỉ được sao chép trong cùng Series.");
        return;
    }
    if (copiedFromParam != null && !copiedFromParam.trim().isEmpty() && (copiedSourceTourneyNameParam == null || copiedSourceTourneyNameParam.trim().isEmpty())) {
        try {
            Tournament srcT = tDao.getTournamentById(copiedFromParam.trim());
            if (srcT != null) {
                if (copiedSourceTourneyNameParam == null || copiedSourceTourneyNameParam.trim().isEmpty()) {
                    copiedSourceTourneyNameParam = srcT.getName();
                }
                if ((targetTeamCountParam == null || targetTeamCountParam.trim().isEmpty()) && srcT.getTeamCount() > 0) {
                    targetTeamCountParam = String.valueOf(srcT.getTeamCount());
                }
            }
        } catch (Exception ignore) {}
    }

    if (currentFormat == null || currentFormat.trim().isEmpty()) {
        currentFormat = "SINGLE_ELIMINATION";
    }
    if (currentType == null || currentType.trim().isEmpty()) {
        currentType = "SINGLE_STAGE";
    }

    boolean isRollingSubTournament = !eloMainSetup && (seriesIdParam != null && !seriesIdParam.trim().isEmpty());

    if (!embeddedFormat) {
        String query = request.getQueryString();
        response.sendRedirect(request.getContextPath() + (isRollingSubTournament ? "/rolling/tournament-teams" : "/common/configure-tournament-teams.jsp") + (query == null ? "" : "?" + query));
        return;
    }
    String formActionUrl = isRollingSubTournament
        ? (request.getContextPath() + "/rolling/tournament-teams")
        : (request.getContextPath() + "/common/configure-tournament-teams.jsp");
%>
                    <% if (!embeddedFormat) { %>
                    <!DOCTYPE html>
                    <html lang="vi" data-theme="light">

                    <head>
                        <!-- Favicon -->
                        <link rel="icon" type="image/svg+xml"
                            href="${pageContext.request.contextPath}/images/trophy-gradient-icon.svg">
                        <link rel="alternate icon"
                            href="${pageContext.request.contextPath}/images/trophy-gradient-icon.svg">
                        <meta charset="UTF-8">
                        <meta name="viewport" content="width=device-width, initial-scale=1.0">
                        <tourma:page-title label="Cấu hình thể thức thi đấu" />

                        <!-- Google Font Readex Pro -->
                        <link rel="preconnect" href="https://fonts.googleapis.com">
                        <link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
                        <link
                            href="https://fonts.googleapis.com/css2?family=Readex+Pro:wght@400;500;600;700&display=swap"
                            rel="stylesheet">

                        <!-- FontAwesome Icons -->
                        <link rel="stylesheet"
                            href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.4.0/css/all.min.css">

                        <script src="${pageContext.request.contextPath}/js/theme.js?v=20261125"></script>
                        <link rel="stylesheet" href="${pageContext.request.contextPath}/css/design-tokens.css?v=20261125">
                        <link rel="stylesheet" href="${pageContext.request.contextPath}/css/ui-base.css?v=18">
                        <link rel="stylesheet" href="${pageContext.request.contextPath}/css/workspace.css?v=18">
                        <link rel="stylesheet" href="${pageContext.request.contextPath}/css/tournament-workspace.css?v=18">
                        <!-- Format workspace -->
                        <link rel="stylesheet" href="${pageContext.request.contextPath}/css/style.css">

                        <link rel="stylesheet"
                            href="${pageContext.request.contextPath}/css/configure-tournament-format.css?v=4">
                        <link rel="stylesheet" href="${pageContext.request.contextPath}/css/popup.css?v=5">
                        <link rel="stylesheet" href="${pageContext.request.contextPath}/css/sidebar.css?v=18">
                    </head>

                    <body class="ui-page workspace-page tournament-workspace format-page">
                        <!-- Include Shared Navigation Header Component -->
                        <jsp:include page="/common/component/header.jsp">
                            <jsp:param name="active" value="create-tournament" />
                            <jsp:param name="themeToggle" value="true" />
                        </jsp:include>

                        <div class="tournament-shell">
                        <details class="tournament-navigation" open><summary>Điều hướng giải đấu <i class="fa-solid fa-chevron-down" aria-hidden="true"></i></summary>
                        <!-- Include Shared Tournament Sidebar Component -->
                        <jsp:include page="/common/component/sidebar.jsp">
                            <jsp:param name="activeStep" value="format" />
                            <jsp:param name="id" value="${param.id}" />
                            <jsp:param name="seriesId" value="${param.seriesId}" />
                        </jsp:include>

                        </details>
                        <!-- Main Content -->
                        <main class="format-main">
                            <header class="format-page-heading"><h1>Cấu hình thể thức</h1><% if (currentTournament != null) { request.setAttribute("formatTournamentName", currentTournament.getName()); %><p><c:out value="${formatTournamentName}" /></p><% } %></header>

                    <% } else { %>
                        <section class="format-page standalone-format-panel" aria-label="Thể thức và cấu hình">
                    <% } %>
                            <!-- Top Stage Model Toggle Bar (Single Stage ↔ Multi-Stage) & Copy Config Button -->
                            <div
                                class="format-toolbar" data-ui-style="configure-tournament-format-jsp-001" style="display: flex;">
                                <div class="stage-toggle-bar" data-ui-style="configure-tournament-format-jsp-002">
                                    <button type="button" id="btnToggleSingleStage" class="stage-toggle-btn active"
                                        onclick="selectStageType('SINGLE_STAGE', true)">
                                        <i class="fa-solid fa-trophy text-mint"></i> Một giai đoạn
                                    </button>
                                    <button type="button" id="btnToggleMultiStage" class="stage-toggle-btn"
                                        onclick="selectStageType('MULTI_STAGE', true)">
                                        <i class="fa-solid fa-layer-group"></i> Hai giai đoạn
                                    </button>
                                </div>

                                <!-- Copy Configuration from Existing Tournament Button -->
                                <% if (!eloMainSetup) { %>
                                <button type="button" class="btn btn-secondary" onclick="openCopyConfigModal()"
                                    data-ui-style="configure-tournament-format-jsp-003" style="display: inline-flex;">
                                    <i class="fa-solid fa-copy"></i> <%= isRollingSubTournament ? "Sao chép điểm &amp; cấu hình" : "Sao chép cấu hình" %>
                                </button>
                                <% } %>
                                <c:if test="${setupTemplatesAvailable}">
                                    <button type="button" class="btn btn-secondary" id="setup-template-open" aria-haspopup="dialog">
                                        <i class="fa-solid fa-bookmark" aria-hidden="true"></i> Mẫu cấu hình
                                    </button>
                                </c:if>
                            </div>

                            <!-- Main Config Card Box -->
                            <div class="form-container-box" data-ui-style="configure-tournament-format-jsp-004">
                                <c:if test="${not empty setupAppliedTemplate}">
                                    <p id="setup-applied-template" class="setup-template-status" data-team-count="${setupAppliedTemplate.teamCount}">
                                        Mẫu <strong><c:out value="${setupAppliedTemplate.name}" /></strong> · Yêu cầu ${setupAppliedTemplate.teamCount} đội
                                    </p>
                                </c:if>

                                <!-- Active Copied Config Banner (Shown when a config is cloned / copied) -->
                                <div id="copiedConfigBanner"
                                    data-ui-style="configure-tournament-format-jsp-005" style="display: none;">
                                    <div class="setup-copy-source">
                                        <span class="setup-copy-label"><i class="fa-solid fa-copy" aria-hidden="true"></i> Sao chép từ</span>
                                        <strong id="copiedTourneyNameDisplay">...</strong>
                                    </div>
                                    <span class="setup-copy-requirement">Yêu cầu <strong id="copiedTourneyTeamCountDisplay">...</strong> đội</span>
                                    <span id="setupCopyProgress" class="setup-copy-progress" role="status"></span>
                                    <button type="button" onclick="clearCopiedConfig()" class="setup-copy-unlink" title="Bỏ liên kết nguồn và ràng buộc số đội; giữ các giá trị cấu hình hiện tại">Bỏ liên kết</button>
                                </div>

                                <!-- Top Controls Row: Stage Badge & Tier Switcher (Tier only for Rolling Series child tournaments) -->
                                <div
                                    class="format-context" data-ui-style="configure-tournament-format-jsp-010" style="display: flex;">
                                    <span id="stageBadgeDisplay" class="stage-badge"
                                        data-ui-style="configure-tournament-format-jsp-011">SINGLE STAGE</span>

                                    <% if (isRollingSubTournament) { %>
                                        <!-- TIER CHANGER WIDGET (ONLY FOR ROLLING SUB-TOURNAMENTS) -->
                                        <div class="tier-switcher-box">
                                            <span
                                                data-ui-style="configure-tournament-format-jsp-012" style="display: flex;">
                                                <i class="fa-solid fa-layer-group text-gold"></i> Cấp Độ (Tier):
                                            </span>
                                            <div class="tier-pills-row">
                                                <button type="button" class="tier-pill-btn <%= "S".equals(currentTierVal) ? "active tier-s" : "" %>" data-tier="S"
                                                    onclick="changeTournamentTier('S')">
                                                    Tier S
                                                </button>
                                                <button type="button" class="tier-pill-btn <%= "A".equals(currentTierVal) ? "active tier-a" : "" %>" data-tier="A"
                                                    onclick="changeTournamentTier('A')">
                                                    Tier A
                                                </button>
                                                <button type="button" class="tier-pill-btn <%= "B".equals(currentTierVal) ? "active tier-b" : "" %>" data-tier="B"
                                                    onclick="changeTournamentTier('B')">
                                                    Tier B
                                                </button>
                                                <button type="button" class="tier-pill-btn <%= "C".equals(currentTierVal) ? "active tier-c" : "" %>" data-tier="C"
                                                    onclick="changeTournamentTier('C')">
                                                    Tier C
                                                </button>
                                                <button type="button" class="tier-pill-btn <%= "D".equals(currentTierVal) ? "active tier-d" : "" %>" data-tier="D"
                                                    onclick="changeTournamentTier('D')">
                                                    Tier D
                                                </button>
                                            </div>
                                            <span id="tierSaveIndicator"
                                                data-ui-style="configure-tournament-format-jsp-013" style="display: none;">
                                                <i class="fa-solid fa-circle-check"></i> Đã lưu
                                            </span>
                                        </div>
                                        <% } %>
                                </div>

                                <!-- Main Card Title -->
                                <h2 class="form-header-title" data-ui-style="configure-tournament-format-jsp-014">Thể thức thi đấu</h2>

                                <% if (embeddedFormat) { %>
                                <div id="configureFormatForm">
                                <% } else { %>
                                <form id="configureFormatForm" action="<%= formActionUrl %>" method="GET"
                                    onsubmit="return validateAndSubmitFormat(event)">
                                <% } %>
                                    <input type="hidden" name="id"
                                        value="<%= (tournamentId != null) ? tournamentId : "" %>">
                                    <input type="hidden" name="seriesId"
                                        value="<%= (seriesIdParam != null) ? seriesIdParam : "" %>">
                                    <input type="hidden" id="selectedTournamentType" name="tournamentType"
                                        value="<%= currentType %>">
                                    <input type="hidden" id="selectedFormat" name="format" value="<%= currentFormat %>">
                                    <% if (isRollingSubTournament) { %>
                                        <input type="hidden" id="selectedTierName" name="tierName"
                                            value="<%= currentTierVal %>">
                                        <% } %>

                                            <!-- Target Team Count constraint from copied tournament -->
                                            <input type="hidden" id="targetTeamCount" name="targetTeamCount"
                                                value="<%= (targetTeamCountParam != null) ? targetTeamCountParam : "" %>">
                                            <input type="hidden" id="copiedSourceTourneyName"
                                                name="copiedSourceTourneyName"
                                                value="<%= (copiedSourceTourneyNameParam != null) ? copiedSourceTourneyNameParam : "" %>">
                                            <input type="hidden" id="copiedFrom" name="copiedFrom"
                                                value="<%= (copiedFromParam != null) ? copiedFromParam : "" %>">

                                            <!-- Multi-stage specific hidden values -->
                                            <input type="hidden" id="stage1Format" name="stage1Format"
                                                value="ROUND_ROBIN">
                                            <input type="hidden" id="stage2Format" name="stage2Format"
                                                value="SINGLE_ELIMINATION">
                                            <!-- advancingSeatsCount: populated by JS before form submit -->
                                            <input type="hidden" id="detailConfig" name="multiConfig" value="">
                                            <input type="hidden" id="advancingSeatsCount" name="advancingSeatsCount"
                                                value="0">

                                            <!-- ════════════════════════════════════════════════════════════════ -->
                                            <!-- 1. SINGLE STAGE PANEL                                            -->
                                            <!-- ════════════════════════════════════════════════════════════════ -->
                                            <div id="singleStagePanel">
                                                <div class="form-group">
                                                    <label class="form-label"
                                                        data-ui-style="configure-tournament-format-jsp-015">
                                                        Thể thức
                                                    </label>
                                                    <div class="format-pill-grid">
                                                        <button type="button" class="format-pill-btn"
                                                            id="pillSingleElim"
                                                            onclick="selectFormat('SINGLE_ELIMINATION', true)"><span class="format-option-name">Single Elimination</span><span class="format-option-hint">Thua một trận là loại</span></button>
                                                        <button type="button" class="format-pill-btn"
                                                            id="pillDoubleElim"
                                                            onclick="selectFormat('DOUBLE_ELIMINATION', true)"><span class="format-option-name">Double Elimination</span><span class="format-option-hint">Nhánh thắng và nhánh thua</span></button>
                                                        <button type="button" class="format-pill-btn"
                                                            id="pillRoundRobin"
                                                            onclick="selectFormat('ROUND_ROBIN', true)"><span class="format-option-name">Round Robin</span><span class="format-option-hint">Các đội lần lượt gặp nhau</span></button>
                                                        <% if (eloMainSetup) { %>
                                                            <button type="button" class="format-pill-btn" id="pillSingleGroup"
                                                                onclick="selectFormat('GROUP_STAGE', true)">Group Stage</button>
                                                            <button type="button" class="format-pill-btn" id="pillSingleSwiss"
                                                                onclick="selectFormat('SWISS_LITE', true)">Swiss</button>
                                                        <% } %>
                                                    </div>
                                                </div>

                                                <!-- CHI TIẾT CẤU HÌNH ĐIỂM (Round Robin Single Stage) -->
                                                <div id="wdlPointsPanel"
                                                    data-ui-style="configure-tournament-format-jsp-016" style="display: none;">
                                                    <div class="section-label-uppercase"
                                                        data-ui-style="configure-tournament-format-jsp-017">
                                                        <i class="fa-solid fa-sliders"></i> QUY TẮC CỘNG ĐIỂM & SỐ LẦN
                                                        GẶP NHAU
                                                    </div>
                                                    <div
                                                        class="format-points-grid" data-ui-style="configure-tournament-format-jsp-018" style="display: grid;">
                                                        <div>
                                                            <label class="form-label"
                                                                data-ui-style="configure-tournament-format-jsp-019">Điểm
                                                                Thắng</label>
                                                            <input type="number" name="winPoints" class="form-control"
                                                                value="3" min="0" max="10">
                                                        </div>
                                                        <div>
                                                            <label class="form-label"
                                                                data-ui-style="configure-tournament-format-jsp-020">Điểm
                                                                Hòa</label>
                                                            <input type="number" name="drawPoints" class="form-control"
                                                                value="1" min="0" max="10">
                                                        </div>
                                                        <div>
                                                            <label class="form-label"
                                                                data-ui-style="configure-tournament-format-jsp-021">Điểm
                                                                Thua</label>
                                                            <input type="number" name="lossPoints" class="form-control"
                                                                value="0" min="0" max="10">
                                                        </div>
                                                        <div>
                                                            <label class="form-label"
                                                                data-ui-style="configure-tournament-format-jsp-022">Số
                                                                Lần Gặp
                                                                Nhau</label>
                                                            <input type="number" name="legsCount" class="form-control"
                                                                value="1" min="1" max="10">
                                                        </div>
                                                    </div>
                                                </div>
                                            </div>

                                            <!-- ════════════════════════════════════════════════════════════════ -->
                                            <!-- 2. MULTI-STAGE PANEL                                             -->
                                            <!-- ════════════════════════════════════════════════════════════════ -->
                                            <div id="multiStagePanel" style="display: none;">
                                                <% if (embeddedFormat) { %><div class="standalone-stage-columns"><% } %>

                                                <!-- STAGE 1 -->
                                                <div
                                                    class="format-stage-section" data-ui-style="configure-tournament-format-jsp-023">
                                                    <div
                                                        class="format-stage-heading" data-ui-style="configure-tournament-format-jsp-024" style="display: flex;">
                                                        <i class="fa-solid fa-layer-group"></i> Giai đoạn 1
                                                    </div>

                                                    <label class="form-label"
                                                        data-ui-style="configure-tournament-format-jsp-025">
                                                        Thể thức:
                                                    </label>
                                                    <div class="format-pill-grid" data-ui-style="configure-tournament-format-jsp-026">
                                                        <button type="button" class="format-pill-btn active"
                                                            id="pillStage1RR"
                                                            onclick="selectStage1Format('ROUND_ROBIN', true)">
                                                            Round Robin
                                                        </button>
                                                        <button type="button" class="format-pill-btn" id="pillStage1GR"
                                                            onclick="selectStage1Format('GROUP_STAGE', true)">
                                                            Group Stage
                                                        </button>
                                                        <button type="button" class="format-pill-btn" id="pillStage1SE"
                                                            onclick="selectStage1Format('SINGLE_ELIMINATION', true)">
                                                            Single Elimination
                                                        </button>
                                                        <button type="button" class="format-pill-btn" id="pillStage1DE"
                                                            onclick="selectStage1Format('DOUBLE_ELIMINATION', true)">
                                                            Double Elimination
                                                        </button>
                                                        <button type="button" class="format-pill-btn" id="pillStage1GSL"
                                                            onclick="selectStage1Format('GSL', true)">
                                                            GSL Format
                                                        </button>
                                                        <button type="button" class="format-pill-btn"
                                                            id="pillStage1Swiss"
                                                            onclick="selectStage1Format('SWISS_LITE', true)">
                                                            Swiss System
                                                        </button>
                                                    </div>

                                                    <!-- DYNAMIC SUB-PANEL FOR STAGE 1 FORMAT CONFIG -->
                                                    <div id="stage1ConfigContainer"
                                                        data-ui-style="configure-tournament-format-jsp-027">

                                                        <!-- 1. Round Robin Fields -->
                                                        <div id="stage1FieldsRR">
                                                            <div data-ui-style="configure-tournament-format-jsp-028">
                                                                <label class="form-label"
                                                                    data-ui-style="configure-tournament-format-jsp-029">Số
                                                                    Đội Đi Tiếp
                                                                    <span data-ui-style="configure-tournament-format-jsp-030">*</span> (Tối thiểu 4 đội)</label>
                                                                <input type="number" id="stage1AdvanceRR"
                                                                    name="stage1AdvanceRR" class="form-control"
                                                                    data-ui-style="configure-tournament-format-jsp-031"
                                                                    value="" min="4"
                                                                    placeholder="Nhập số đội đi tiếp (tối thiểu 4)...">
                                                            </div>
                                                            <div
                                                                data-ui-style="configure-tournament-format-jsp-032">
                                                                <div
                                                                    data-ui-style="configure-tournament-format-jsp-033">
                                                                    <i class="fa-solid fa-sliders"></i> QUY TẮC CỘNG
                                                                    ĐIỂM & SỐ LẦN GẶP
                                                                    NHAU
                                                                </div>
                                                                <div
                                                                    class="format-points-grid" data-ui-style="configure-tournament-format-jsp-034" style="display: grid;">
                                                                    <div>
                                                                        <label class="form-label"
                                                                            data-ui-style="configure-tournament-format-jsp-035">Điểm
                                                                            Thắng</label>
                                                                        <input type="number" id="stage1WinPointsRR"
                                                                            name="stage1WinPointsRR"
                                                                            class="form-control"
                                                                            data-ui-style="configure-tournament-format-jsp-036"
                                                                            value="3" min="0" max="10">
                                                                    </div>
                                                                    <div>
                                                                        <label class="form-label"
                                                                            data-ui-style="configure-tournament-format-jsp-037">Điểm
                                                                            Hòa</label>
                                                                        <input type="number" id="stage1DrawPointsRR"
                                                                            name="stage1DrawPointsRR"
                                                                            class="form-control"
                                                                            data-ui-style="configure-tournament-format-jsp-038"
                                                                            value="1" min="0" max="10">
                                                                    </div>
                                                                    <div>
                                                                        <label class="form-label"
                                                                            data-ui-style="configure-tournament-format-jsp-039">Điểm
                                                                            Thua</label>
                                                                        <input type="number" id="stage1LossPointsRR"
                                                                            name="stage1LossPointsRR"
                                                                            class="form-control"
                                                                            data-ui-style="configure-tournament-format-jsp-040"
                                                                            value="0" min="0" max="10">
                                                                    </div>
                                                                    <div>
                                                                        <label class="form-label"
                                                                            data-ui-style="configure-tournament-format-jsp-041">Số
                                                                            Lượt Gặp Nhau</label>
                                                                        <input type="number" id="stage1LegsCountRR"
                                                                            name="stage1LegsCountRR"
                                                                            class="form-control"
                                                                            data-ui-style="configure-tournament-format-jsp-042"
                                                                            value="1" min="1" max="10">
                                                                    </div>
                                                                </div>
                                                            </div>
                                                        </div>

                                                        <!-- 2. Group Stage Fields -->
                                                        <div id="stage1FieldsGR" style="display: none;">
                                                            <div data-ui-style="configure-tournament-format-jsp-043">
                                                                <label class="form-label"
                                                                    data-ui-style="configure-tournament-format-jsp-044">Tổng
                                                                    Số Đội Đi
                                                                    Tiếp <span data-ui-style="configure-tournament-format-jsp-045">*</span> (Tối thiểu 4 đội)</label>
                                                                <input type="number" id="stage1AdvanceGR"
                                                                    name="stage1AdvanceGR" class="form-control"
                                                                    data-ui-style="configure-tournament-format-jsp-046"
                                                                    value="" min="4"
                                                                    placeholder="Nhập tổng số đội đi tiếp (tối thiểu 4)...">
                                                            </div>
                                                            <div
                                                                data-ui-style="configure-tournament-format-jsp-047">
                                                                <div
                                                                    data-ui-style="configure-tournament-format-jsp-048">
                                                                    <i class="fa-solid fa-sliders"></i> QUY TẮC CỘNG
                                                                    ĐIỂM & SỐ LẦN GẶP
                                                                    NHAU
                                                                </div>
                                                                <div
                                                                    class="format-points-grid" data-ui-style="configure-tournament-format-jsp-049" style="display: grid;">
                                                                    <div>
                                                                        <label class="form-label"
                                                                            data-ui-style="configure-tournament-format-jsp-050">Điểm
                                                                            Thắng</label>
                                                                        <input type="number" id="stage1WinPointsGR"
                                                                            name="stage1WinPointsGR"
                                                                            class="form-control"
                                                                            data-ui-style="configure-tournament-format-jsp-051"
                                                                            value="3" min="0" max="10">
                                                                    </div>
                                                                    <div>
                                                                        <label class="form-label"
                                                                            data-ui-style="configure-tournament-format-jsp-052">Điểm
                                                                            Hòa</label>
                                                                        <input type="number" id="stage1DrawPointsGR"
                                                                            name="stage1DrawPointsGR"
                                                                            class="form-control"
                                                                            data-ui-style="configure-tournament-format-jsp-053"
                                                                            value="1" min="0" max="10">
                                                                    </div>
                                                                    <div>
                                                                        <label class="form-label"
                                                                            data-ui-style="configure-tournament-format-jsp-054">Điểm
                                                                            Thua</label>
                                                                        <input type="number" id="stage1LossPointsGR"
                                                                            name="stage1LossPointsGR"
                                                                            class="form-control"
                                                                            data-ui-style="configure-tournament-format-jsp-055"
                                                                            value="0" min="0" max="10">
                                                                    </div>
                                                                    <div>
                                                                        <label class="form-label"
                                                                            data-ui-style="configure-tournament-format-jsp-056">Số
                                                                            Lượt Gặp Nhau</label>
                                                                        <input type="number" id="stage1LegsCountGR"
                                                                            name="stage1LegsCountGR"
                                                                            class="form-control"
                                                                            data-ui-style="configure-tournament-format-jsp-057"
                                                                            value="1" min="1" max="10">
                                                                    </div>
                                                                </div>
                                                            </div>
                                                        </div>

                                                        <!-- 3. Single Elimination Fields -->
                                                        <div id="stage1FieldsSE" style="display: none;">
                                                            <label class="form-label"
                                                                data-ui-style="configure-tournament-format-jsp-058">Số
                                                                Đội Đi Tiếp
                                                                <span data-ui-style="configure-tournament-format-jsp-059">*</span> (Tối thiểu 4 đội)</label>
                                                            <input type="number" id="stage1AdvanceSE"
                                                                name="stage1AdvanceSE" class="form-control"
                                                                data-ui-style="configure-tournament-format-jsp-060"
                                                                value="" min="4" placeholder="Nhập số đội đi tiếp (tối thiểu 4)...">
                                                        </div>

                                                        <!-- 4. Double Elimination Fields (Must be Power of 2, Min 4) -->
                                                        <div id="stage1FieldsDE" style="display: none;">
                                                            <label class="form-label"
                                                                data-ui-style="configure-tournament-format-jsp-061">Số
                                                                Đội Đi Tiếp
                                                                <span data-ui-style="configure-tournament-format-jsp-062">*</span> <span
                                                                    data-ui-style="configure-tournament-format-jsp-063">Bắt buộc
                                                                    là số mũ của 2 (tối thiểu 4): 4, 8, 16</span></label>
                                                            <input type="number" id="stage1AdvanceDE"
                                                                name="stage1AdvanceDE" class="form-control"
                                                                data-ui-style="configure-tournament-format-jsp-064"
                                                                value="" min="4" step="2"
                                                                placeholder="Ví dụ: 4, 8, 16"
                                                                onchange="validatePowerOfTwoInput(this)">
                                                            <div id="dePowerErrorMsg1"
                                                                data-ui-style="configure-tournament-format-jsp-065" style="display: none;">
                                                                Số đội đi tiếp của Double Elimination bắt buộc phải là
                                                                số mũ của 2 và tối thiểu là 4: 4, 8, 16
                                                            </div>
                                                        </div>

                                                        <!-- 5. Swiss System Fields (Fixed 16 in / 8 advance) -->
                                                        <div id="stage1FieldsSwiss" style="display: none;">
                                                            <div
                                                                data-ui-style="configure-tournament-format-jsp-066" style="display: flex;">
                                                                <div
                                                                    data-ui-style="configure-tournament-format-jsp-067">
                                                                    <i class="fa-solid fa-lock"
                                                                        data-ui-style="configure-tournament-format-jsp-068"></i>
                                                                    Cấu hình cố định Swiss System:
                                                                </div>
                                                                <div data-ui-style="configure-tournament-format-jsp-069" style="display: flex;">
                                                                    <span class="stage-badge"
                                                                        data-ui-style="configure-tournament-format-jsp-070">16
                                                                        Đội Tham Gia</span>
                                                                    <span class="stage-badge"
                                                                        data-ui-style="configure-tournament-format-jsp-071">8
                                                                        Đội Đi Tiếp</span>
                                                                </div>
                                                            </div>
                                                        </div>

                                                        <!-- 6. GSL Format Fields (Stage 1) -->
                                                        <div id="stage1FieldsGSL" style="display: none;">
                                                            <label class="form-label"
                                                                data-ui-style="configure-tournament-format-jsp-072">Tổng
                                                                Số Đội Đi Tiếp
                                                                <span data-ui-style="configure-tournament-format-jsp-073">*</span> <span
                                                                    data-ui-style="configure-tournament-format-jsp-074">Bắt buộc
                                                                    là số mũ của 2 (tối thiểu 4): 4, 8, 16</span></label>
                                                            <input type="number" id="stage1AdvanceGSL"
                                                                name="stage1AdvanceGSL" class="form-control"
                                                                data-ui-style="configure-tournament-format-jsp-075"
                                                                value="" min="4" step="2"
                                                                placeholder="Ví dụ: 4, 8, 16..."
                                                                onchange="validatePowerOfTwoInput(this)">
                                                            <div id="gslStage1PowerErrorMsg"
                                                                data-ui-style="configure-tournament-format-jsp-076" style="display: none;">
                                                                Tổng số đội đi tiếp của GSL bắt buộc phải là số mũ của
                                                                2 và tối thiểu là 4: 4, 8, 16
                                                            </div>
                                                        </div>

                                                    </div>
                                                </div>

                                                <!-- STAGE 2 -->
                                                <div
                                                    class="format-stage-section" data-ui-style="configure-tournament-format-jsp-077">
                                                    <div
                                                        class="format-stage-heading" data-ui-style="configure-tournament-format-jsp-078" style="display: flex;">
                                                        <i class="fa-solid fa-trophy"></i> Giai đoạn 2
                                                    </div>

                                                    <label class="form-label"
                                                        data-ui-style="configure-tournament-format-jsp-079">
                                                        Thể thức:
                                                    </label>
                                                    <div class="format-pill-grid" data-ui-style="configure-tournament-format-jsp-080">
                                                        <button type="button" class="format-pill-btn active"
                                                            id="pillStage2SE"
                                                            onclick="selectStage2Format('SINGLE_ELIMINATION', true)">
                                                            Single Elimination
                                                        </button>
                                                        <button type="button" class="format-pill-btn" id="pillStage2DE"
                                                            onclick="selectStage2Format('DOUBLE_ELIMINATION', true)">
                                                            Double Elimination
                                                        </button>
                                                        <button type="button" class="format-pill-btn" id="pillStage2RR"
                                                            onclick="selectStage2Format('ROUND_ROBIN', true)">
                                                            Round Robin
                                                        </button>
                                                    </div>

                                                    <!-- DYNAMIC SUB-PANEL FOR STAGE 2 FORMAT CONFIG -->
                                                    <div id="stage2ConfigContainer"
                                                        data-ui-style="configure-tournament-format-jsp-081" style="display: none;">
                                                        <!-- Round Robin Fields (Stage 2) -->
                                                        <div id="stage2FieldsRR">
                                                            <div
                                                                data-ui-style="configure-tournament-format-jsp-082">
                                                                <div
                                                                    data-ui-style="configure-tournament-format-jsp-083">
                                                                    <i class="fa-solid fa-sliders"></i> QUY TẮC CỘNG
                                                                    ĐIỂM & SỐ LẦN GẶP
                                                                    NHAU (STAGE 2)
                                                                </div>
                                                                <div
                                                                    class="format-points-grid" data-ui-style="configure-tournament-format-jsp-084" style="display: grid;">
                                                                    <div>
                                                                        <label class="form-label"
                                                                            data-ui-style="configure-tournament-format-jsp-085">Điểm
                                                                            Thắng</label>
                                                                        <input type="number" id="stage2WinPointsRR"
                                                                            name="stage2WinPointsRR"
                                                                            class="form-control"
                                                                            data-ui-style="configure-tournament-format-jsp-086"
                                                                            value="3" min="0" max="10">
                                                                    </div>
                                                                    <div>
                                                                        <label class="form-label"
                                                                            data-ui-style="configure-tournament-format-jsp-087">Điểm
                                                                            Hòa</label>
                                                                        <input type="number" id="stage2DrawPointsRR"
                                                                            name="stage2DrawPointsRR"
                                                                            class="form-control"
                                                                            data-ui-style="configure-tournament-format-jsp-088"
                                                                            value="1" min="0" max="10">
                                                                    </div>
                                                                    <div>
                                                                        <label class="form-label"
                                                                            data-ui-style="configure-tournament-format-jsp-089">Điểm
                                                                            Thua</label>
                                                                        <input type="number" id="stage2LossPointsRR"
                                                                            name="stage2LossPointsRR"
                                                                            class="form-control"
                                                                            data-ui-style="configure-tournament-format-jsp-090"
                                                                            value="0" min="0" max="10">
                                                                    </div>
                                                                    <div>
                                                                        <label class="form-label"
                                                                            data-ui-style="configure-tournament-format-jsp-091">Số
                                                                            Lượt Gặp Nhau</label>
                                                                        <input type="number" id="stage2LegsCountRR"
                                                                            name="stage2LegsCountRR"
                                                                            class="form-control"
                                                                            data-ui-style="configure-tournament-format-jsp-092"
                                                                            value="1" min="1" max="10">
                                                                    </div>
                                                                </div>
                                                            </div>
                                                        </div>
                                                    </div>
                                                </div>
                                                <% if (embeddedFormat) { %></div><% } %>
                                            </div>

                                            <% if (!embeddedFormat) { %>
                                            <!-- SUBMIT BUTTONS -->
                                            <div
                                                class="format-submit-row" data-ui-style="configure-tournament-format-jsp-093" style="display: flex;">
                                                <a href="<%= isRollingSubTournament ? request.getContextPath() + "/rolling/tournament-list?id=" + seriesIdParam : request.getContextPath() + "/my-tournaments" %>"
                                                    class="btn btn-secondary">Quay Lại</a>
                                                <button type="submit" class="btn btn-mint">
                                                    Tiếp tục <i class="fa-solid fa-arrow-right" aria-hidden="true"></i>
                                                </button>
                                            </div>
                                            <% } %>
                                <% if (embeddedFormat) { %></div><% } else { %></form><% } %>
                            </div>
                        <% if (!embeddedFormat) { %>
                        </main>
                        </div>
                        <% } %>

                        <!-- ONGOING TOURNAMENT CANNOT CHANGE FORMAT WARNING MODAL -->
                        <div id="formatLockedModalBackdrop" class="tourma-modal-backdrop"
                            onclick="if(event.target === this) closeFormatLockedModal();">
                            <div class="tourma-modal-card"
                                data-ui-style="configure-tournament-format-jsp-094"
                                onclick="event.stopPropagation();">
                                <div class="modal-header-bar" data-ui-style="configure-tournament-format-jsp-095">
                                    <div class="modal-header-title"
                                        data-ui-style="configure-tournament-format-jsp-096" style="display: flex;">
                                        <i class="fa-solid fa-triangle-exclamation"></i>
                                        <span>Đang Diễn Ra, Không Thể Đổi</span>
                                    </div>
                                    <button type="button" class="modal-close-btn" onclick="closeFormatLockedModal()"
                                        title="Đóng">
                                        <i class="fa-solid fa-xmark"></i>
                                    </button>
                                </div>

                                <div class="modal-body-content" data-ui-style="configure-tournament-format-jsp-097">
                                    <div
                                        data-ui-style="configure-tournament-format-jsp-098">
                                        <strong data-ui-style="configure-tournament-format-jsp-099">⚠️ Thể thức đã cố định:</strong><br>
                                        Giải đấu này đang diễn ra (đã có trận đấu có kết quả). Bạn không thể thay đổi
                                        thể thức
                                        thi đấu khi giải đấu đang diễn ra.
                                    </div>
                                    <p data-ui-style="configure-tournament-format-jsp-100">
                                        Vui lòng giữ nguyên thể thức hiện tại để tiếp tục quản lý giải đấu.
                                    </p>
                                </div>

                                <div class="modal-footer-bar"
                                    data-ui-style="configure-tournament-format-jsp-101" style="display: flex;">
                                    <button type="button" class="btn btn-mint" onclick="closeFormatLockedModal()"
                                        data-ui-style="configure-tournament-format-jsp-102">
                                        Đã Hiểu & Đóng
                                    </button>
                                </div>
                            </div>
                        </div>

                        <!-- LEGS CHANGE / RR CONFIG RESET WARNING MODAL -->
                        <div id="legsChangeModalBackdrop" class="tourma-modal-backdrop"
                            onclick="if(event.target === this) closeLegsChangeModal();">
                            <div class="tourma-modal-card"
                                data-ui-style="configure-tournament-format-jsp-103"
                                onclick="event.stopPropagation();">
                                <div class="modal-header-bar" data-ui-style="configure-tournament-format-jsp-104">
                                    <div class="modal-header-title"
                                        data-ui-style="configure-tournament-format-jsp-105" style="display: flex;">
                                        <i class="fa-solid fa-triangle-exclamation"></i>
                                        <span>Xác Nhận Đổi Số Lượt & Reset Lịch Đấu</span>
                                    </div>
                                    <button type="button" class="modal-close-btn" onclick="closeLegsChangeModal()"
                                        title="Hủy bỏ">
                                        <i class="fa-solid fa-xmark"></i>
                                    </button>
                                </div>

                                <div class="modal-body-content" data-ui-style="configure-tournament-format-jsp-106">
                                    <div
                                        data-ui-style="configure-tournament-format-jsp-107">
                                        <strong data-ui-style="configure-tournament-format-jsp-108">⚠️ Cảnh báo quan trọng:</strong><br>
                                        Việc thay đổi <strong>Số lần gặp nhau</strong> sẽ tạo lại cấu trúc giải và
                                        <strong data-ui-style="configure-tournament-format-jsp-109">RESET toàn bộ lịch thi đấu cùng kết quả các
                                            trận</strong>
                                        của bạn.
                                    </div>
                                    <p data-ui-style="configure-tournament-format-jsp-110">
                                        Bạn có chắc chắn muốn áp dụng thay đổi này không?
                                    </p>
                                </div>

                                <div class="modal-footer-bar"
                                    data-ui-style="configure-tournament-format-jsp-111" style="display: flex;">
                                    <button type="button" class="btn btn-secondary" onclick="closeLegsChangeModal()"
                                        data-ui-style="configure-tournament-format-jsp-112">Hủy Bỏ</button>
                                    <button type="button" class="btn"
                                        data-ui-style="configure-tournament-format-jsp-113"
                                        onclick="confirmLegsChangeAndSubmit()">
                                        <i class="fa-solid fa-rotate-right"></i> Xác Nhận Đổi
                                    </button>
                                </div>
                            </div>
                        </div>

                        <!-- COPY CONFIGURATION FROM EXISTING TOURNAMENT MODAL -->
                        <c:if test="${setupTemplatesAvailable}">
                            <c:url var="templateEndpoint" value="/rolling/config-templates">
                                <c:param name="id" value="${setupTournament.id}" />
                            </c:url>
                            <dialog id="setup-template-dialog" class="tourma-modal-card setup-template-dialog"
                                    aria-labelledby="setup-template-title" data-endpoint="<c:out value='${templateEndpoint}' />">
                                <header class="modal-header-bar">
                                    <h2 id="setup-template-title">Mẫu cấu hình</h2>
                                    <button type="button" id="setup-template-close" class="modal-close-btn" aria-label="Đóng">×</button>
                                </header>
                                <div class="modal-body-content">
                                    <form id="setup-template-save" class="setup-template-form">
                                        <label>Tên mẫu <input class="form-control" name="templateName" required maxlength="120"></label>
                                        <label>Số đội <input class="form-control" name="teamCount" type="number" min="2" required
                                            value="${not empty setupAppliedTemplate ? setupAppliedTemplate.teamCount : (setupTemplateTeamDefault ge 2 ? setupTemplateTeamDefault : '')}"></label>
                                        <button type="submit" class="btn-modal-save">Lưu làm mẫu</button>
                                    </form>
                                    <p id="setup-template-status" role="status"></p>
                                    <ul id="setup-template-list" class="setup-template-list" aria-label="Mẫu đã lưu"></ul>
                                    <c:if test="${not empty setupAppliedTemplate}">
                                        <button type="button" id="setup-template-clear">Bỏ yêu cầu số đội của mẫu</button>
                                    </c:if>
                                </div>
                            </dialog>
                        </c:if>
                        <div id="copyConfigModalBackdrop" class="tourma-modal-backdrop" style="display: none;"
                            onclick="if(event.target === this) closeCopyConfigModal();">
                            <div class="tourma-modal-card"
                                data-ui-style="configure-tournament-format-jsp-114"
                                onclick="event.stopPropagation();">
                                <div class="modal-header-bar"
                                    data-ui-style="configure-tournament-format-jsp-115">
                                    <div class="modal-header-title"
                                        data-ui-style="configure-tournament-format-jsp-116" style="display: flex;">
                                        <i class="fa-solid fa-copy"></i>
                                        <span>Sao Chép Cấu Hình Từ Giải Đấu Khác</span>
                                    </div>
                                    <button type="button" class="modal-close-btn" onclick="closeCopyConfigModal()"
                                        title="Đóng">
                                        <i class="fa-solid fa-xmark"></i>
                                    </button>
                                </div>

                                <div class="modal-body-content"
                                    data-ui-style="configure-tournament-format-jsp-117">
                                    <div
                                        data-ui-style="configure-tournament-format-jsp-118">
                                        <i class="fa-solid fa-circle-info text-mint"></i>
                                        Cấu hình thể thức, điểm số và số lượng đội sẽ được sao chép vào giải này. Danh
                                        sách đội cụ thể <strong>không sao chép</strong>; ở bước tiếp theo bạn sẽ tự chọn
                                        hoặc nhập danh sách đội với <strong>đúng số lượng đội</strong> của giải được sao
                                        chép.
                                    </div>

                                    <!-- SEARCH BAR -->
                                    <div data-ui-style="configure-tournament-format-jsp-119">
                                        <i class="fa-solid fa-magnifying-glass"
                                            data-ui-style="configure-tournament-format-jsp-120"></i>
                                        <input type="text" id="copyTourneySearchInput" class="form-control"
                                            placeholder="Tìm kiếm theo tên giải đấu..."
                                            oninput="filterCopyTournaments(this.value)"
                                            data-ui-style="configure-tournament-format-jsp-121">
                                    </div>

                                    <!-- TOURNAMENT LIST -->
                                    <div id="copyTourneyListContainer"
                                        data-ui-style="configure-tournament-format-jsp-122" style="display: flex;">
                                        <p id="copyTourneyStatus" role="status"></p>
                                    </div>
                                    <div id="noCopyTourneyMatchMsg"
                                        data-ui-style="configure-tournament-format-jsp-133" style="display: none;">
                                        Không tìm thấy giải đấu nào phù hợp với từ khóa tìm kiếm.
                                    </div>
                                </div>

                                <div class="modal-footer-bar"
                                    data-ui-style="configure-tournament-format-jsp-134" style="display: flex;">
                                    <button type="button" class="btn btn-secondary" onclick="closeCopyConfigModal()"
                                        data-ui-style="configure-tournament-format-jsp-135">Đóng</button>
                                </div>
                            </div>
                        </div>

                        <script>
                            var copySourcesRequest;

                            var isRollingSubTournament = <%= isRollingSubTournament %>;
                            var tournamentId = "<%= (tournamentId != null) ? tournamentId : "" %>";
                            var storageKeyFormat = "tourma_format_" + tournamentId;
                            var originalFormat = "<%= currentFormat %>";
                            var originalType = "<%= currentType %>";
                            var currentTier = "<%= currentTierVal %>";
                            var hasOngoingMatches = false;
                            var formatBypassWarning = false;
                            var initialLegsCount = 1;

                            function storeSetupItem(key, value) {
                                try {
                                    localStorage.setItem(key, value);
                                } catch (error) {
                                    try { sessionStorage.setItem(key, value); } catch (ignored) {}
                                    return;
                                }
                                try { sessionStorage.removeItem(key); } catch (ignored) {}
                            }

                            function readSetupItem(key) {
                                try {
                                    var override = sessionStorage.getItem(key);
                                    if (override !== null) return override;
                                } catch (ignored) {}
                                try { return localStorage.getItem(key); } catch (ignored) { return null; }
                            }

                            function removeSetupItem(key) {
                                try { sessionStorage.removeItem(key); } catch (ignored) {}
                                try { localStorage.removeItem(key); } catch (ignored) {}
                            }

                            function loadCopySources() {
                                if (copySourcesRequest) return;
                                var list = document.getElementById('copyTourneyListContainer');
                                var status = document.getElementById('copyTourneyStatus');
                                status.textContent = 'Đang tải danh sách giải…';
                                var url = '${pageContext.request.contextPath}/setup/copy-sources?id=' + encodeURIComponent(tournamentId);
                                copySourcesRequest = fetch(url).then(function (response) {
                                    if (!response.ok) throw new Error('Không tải được danh sách giải');
                                    return response.text();
                                }).then(function (html) {
                                    var fragment = document.createElement('template');
                                    fragment.innerHTML = html;
                                    var data = fragment.content.querySelector('#copySourcesData');
                                    var sources = JSON.parse(data.textContent);
                                    sources.forEach(function (source) {
                                        ['multiStageConfig', 'pointsConfig'].forEach(function (key) {
                                            try { source[key] = JSON.parse(source[key]); }
                                            catch (error) { source[key] = null; }
                                        });
                                    });
                                    data.remove();
                                    fragment.content.querySelectorAll('[data-copy-apply]').forEach(function (button) {
                                        var id = button.closest('.copy-tourney-item-card').dataset.tourneyId;
                                        button.addEventListener('click', function () { applyTournamentConfig(id); });
                                    });
                                    window.availableTournamentsToCopy = sources;
                                    var copiedFrom = document.getElementById('copiedFrom').value;
                                    if (isRollingSubTournament && copiedFrom && !sources.some(function (source) {
                                        return source.id === copiedFrom;
                                    })) clearCopiedConfig();
                                    list.replaceChildren(fragment.content);
                                    filterCopyTournaments(document.getElementById('copyTourneySearchInput').value);
                                }).catch(function () {
                                    copySourcesRequest = null;
                                    status.textContent = 'Không tải được danh sách giải. Đóng và mở lại để thử lại.';
                                });
                            }

                            function openCopyConfigModal() {
                                loadCopySources();
                                var modal = document.getElementById('copyConfigModalBackdrop');
                                if (modal) {
                                    modal.style.display = 'flex';
                                    modal.classList.add('show');
                                    document.body.style.overflow = 'hidden';
                                    var searchInp = document.getElementById('copyTourneySearchInput');
                                    if (searchInp) {
                                        searchInp.value = '';
                                        filterCopyTournaments('');
                                        setTimeout(function () { searchInp.focus(); }, 150);
                                    }
                                }
                            }

                            function closeCopyConfigModal() {
                                var modal = document.getElementById('copyConfigModalBackdrop');
                                if (modal) {
                                    modal.style.display = 'none';
                                    modal.classList.remove('show');
                                    document.body.style.overflow = '';
                                }
                            }

                            function filterCopyTournaments(query) {
                                var q = (query || '').trim().toLowerCase();
                                var cards = document.querySelectorAll('.copy-tourney-item-card');
                                var visibleCount = 0;
                                cards.forEach(function (card) {
                                    var name = card.getAttribute('data-tourney-name') || '';
                                    if (!q || name.indexOf(q) !== -1) {
                                        card.style.display = 'flex';
                                        visibleCount++;
                                    } else {
                                        card.style.display = 'none';
                                    }
                                });
                                var noMatchMsg = document.getElementById('noCopyTourneyMatchMsg');
                                if (noMatchMsg) {
                                    noMatchMsg.style.display = (visibleCount === 0 && cards.length > 0) ? 'block' : 'none';
                                }
                            }

                            async function applyTournamentConfig(sourceTourneyId) {
                                if (!sourceTourneyId) return;
                                var tourney = (window.availableTournamentsToCopy || []).find(function (t) { return t.id === sourceTourneyId; });
                                if (!tourney) return;

                                var copyCard = Array.from(document.querySelectorAll('.copy-tourney-item-card')).find(function (card) {
                                    return card.dataset.tourneyId === sourceTourneyId;
                                });
                                var copyButton = copyCard && copyCard.querySelector('button');
                                if (copyButton && copyButton.disabled) return;
                                if (copyButton) copyButton.disabled = true;
                                try {
                                // 1. Apply Type (SINGLE_STAGE vs MULTI_STAGE)
                                var type = tourney.tournamentType || 'SINGLE_STAGE';
                                selectStageType(type, false);

                                // 2. Apply Formats & Configurations
                                if (type === 'MULTI_STAGE') {
                                    var mCfg = tourney.multiStageConfig || {};
                                    if (typeof mCfg === 'string') {
                                        try { mCfg = JSON.parse(mCfg) || {}; } catch (e) { mCfg = {}; }
                                    }
                                    var s1F = mCfg.stage1Format || tourney.format || 'ROUND_ROBIN';
                                    var s2F = mCfg.stage2Format || tourney.stage2Format || 'SINGLE_ELIMINATION';

                                    selectStage1Format(s1F, false);
                                    selectStage2Format(s2F, false);

                                    var s1C = mCfg.stage1Config || {};
                                    var advVal = s1C.totalAdvanceCount || s1C.advanceCount || s1C.cutTarget || tourney.advancingSeatsCount || 0;
                                    if (s1F === 'ROUND_ROBIN') {
                                        var advRR = document.getElementById('stage1AdvanceRR');
                                        var winRR = document.getElementById('stage1WinPointsRR');
                                        var drawRR = document.getElementById('stage1DrawPointsRR');
                                        var lossRR = document.getElementById('stage1LossPointsRR');
                                        var legsRR = document.getElementById('stage1LegsCountRR');
                                        if (advRR && advVal > 0) advRR.value = advVal;
                                        if (winRR && s1C.winPoints !== undefined) winRR.value = s1C.winPoints;
                                        if (drawRR && s1C.drawPoints !== undefined) drawRR.value = s1C.drawPoints;
                                        if (lossRR && s1C.lossPoints !== undefined) lossRR.value = s1C.lossPoints;
                                        if (legsRR && s1C.legsCount !== undefined) legsRR.value = s1C.legsCount;
                                    } else if (s1F === 'GROUP_STAGE') {
                                        var advGR = document.getElementById('stage1AdvanceGR');
                                        var winGR = document.getElementById('stage1WinPointsGR');
                                        var drawGR = document.getElementById('stage1DrawPointsGR');
                                        var lossGR = document.getElementById('stage1LossPointsGR');
                                        var legsGR = document.getElementById('stage1LegsCountGR');
                                        if (advGR && advVal > 0) advGR.value = advVal;
                                        if (winGR && s1C.winPoints !== undefined) winGR.value = s1C.winPoints;
                                        if (drawGR && s1C.drawPoints !== undefined) drawGR.value = s1C.drawPoints;
                                        if (lossGR && s1C.lossPoints !== undefined) lossGR.value = s1C.lossPoints;
                                        if (legsGR && s1C.legsCount !== undefined) legsGR.value = s1C.legsCount;
                                    } else if (s1F === 'SINGLE_ELIMINATION') {
                                        var advSE = document.getElementById('stage1AdvanceSE');
                                        if (advSE && advVal > 0) advSE.value = advVal;
                                    } else if (s1F === 'DOUBLE_ELIMINATION') {
                                        var advDE = document.getElementById('stage1AdvanceDE');
                                        if (advDE && advVal > 0) advDE.value = advVal;
                                    } else if (s1F === 'GSL') {
                                        var advGSL = document.getElementById('stage1AdvanceGSL');
                                        if (advGSL && advVal > 0) advGSL.value = advVal;
                                    }
                                    var advHidden = document.getElementById('advancingSeatsCount');
                                    if (advHidden && advVal > 0) advHidden.value = advVal;
                                    if (tournamentId && advVal > 0) {
                                        storeSetupItem('tourma_advance_count_' + tournamentId, String(advVal));
                                        storeSetupItem('tourma_cut_target_' + tournamentId, String(advVal));
                                        if (s1F === 'GSL') storeSetupItem('tourma_gsl_advance_count_' + tournamentId, String(advVal));
                                    }
                                    if (mCfg.stage2Config && s2F === 'ROUND_ROBIN') {
                                        var s2C = mCfg.stage2Config;
                                        var win2 = document.getElementById('stage2WinPointsRR');
                                        var draw2 = document.getElementById('stage2DrawPointsRR');
                                        var loss2 = document.getElementById('stage2LossPointsRR');
                                        var legs2 = document.getElementById('stage2LegsCountRR');
                                        if (win2 && s2C.winPoints !== undefined) win2.value = s2C.winPoints;
                                        if (draw2 && s2C.drawPoints !== undefined) draw2.value = s2C.drawPoints;
                                        if (loss2 && s2C.lossPoints !== undefined) loss2.value = s2C.lossPoints;
                                        if (legs2 && s2C.legsCount !== undefined) legs2.value = s2C.legsCount;
                                    }
                                } else {
                                    var fmt = tourney.format || 'SINGLE_ELIMINATION';
                                    selectFormat(fmt, false);
                                    if (fmt === 'ROUND_ROBIN') {
                                        var winInp = document.querySelector('input[name="winPoints"]');
                                        var drawInp = document.querySelector('input[name="drawPoints"]');
                                        var lossInp = document.querySelector('input[name="lossPoints"]');
                                        var legsInp = document.querySelector('input[name="legsCount"]');
                                        if (tourney.multiStageConfig && tourney.multiStageConfig.stage1Config) {
                                            var cfg = tourney.multiStageConfig.stage1Config;
                                            if (winInp && cfg.winPoints !== undefined) winInp.value = cfg.winPoints;
                                            if (drawInp && cfg.drawPoints !== undefined) drawInp.value = cfg.drawPoints;
                                            if (lossInp && cfg.lossPoints !== undefined) lossInp.value = cfg.lossPoints;
                                            if (legsInp && cfg.legsCount !== undefined) legsInp.value = cfg.legsCount;
                                        }
                                    }
                                }

                                // 3. Apply Tier if Rolling sub-tourney
                                if (!isRollingSubTournament && tourney.tierName) {
                                    changeTournamentTier(tourney.tierName);
                                }

                                // Copy points configuration
                                if (tourney.pointsConfig) {
                                    var ptsStr = (typeof tourney.pointsConfig === 'string') ? tourney.pointsConfig : JSON.stringify(tourney.pointsConfig);
                                    if (tournamentId) {
                                        try {
                                            storeSetupItem('tourma_points_config_' + tournamentId, ptsStr);
                                            storeSetupItem('tourma_series_points_' + tournamentId, ptsStr);
                                        } catch (e) { }
                                    }
                                }

                                // Persist the Series copy now; a later roster submit must not be required.
                                persistFormatSelection();
                                if (isRollingSubTournament) {
                                    var copyResponse = await fetch("${pageContext.request.contextPath}/rolling/tournament-teams", {
                                        method: 'POST',
                                        headers: {'Content-Type': 'application/x-www-form-urlencoded;charset=UTF-8'},
                                        body: new URLSearchParams({action: 'copyConfiguration', tournamentId: tournamentId,
                                            sourceTournamentId: tourney.id,
                                            advancingSeatsCount: document.getElementById('advancingSeatsCount').value,
                                            multiConfig: document.getElementById('detailConfig').value}).toString()
                                    });
                                    var copyResult = await copyResponse.json();
                                    if (!copyResponse.ok || copyResult.status !== 'success') {
                                        throw new Error(copyResult.message || 'Không lưu được điểm và cấu hình.');
                                    }
                                    var appliedTemplate = document.getElementById('setup-applied-template');
                                    if (appliedTemplate) appliedTemplate.remove();
                                    var clearTemplate = document.getElementById('setup-template-clear');
                                    if (clearTemplate) clearTemplate.remove();
                                    if (tourney.tierName) changeTournamentTier(tourney.tierName);
                                }

                                // 4. Capture Target Team Count & Source Name constraint
                                var requiredTeams = tourney.teamCount || 0;
                                window.targetTeamCount = requiredTeams;
                                var inpTarget = document.getElementById('targetTeamCount');
                                if (inpTarget) inpTarget.value = requiredTeams;
                                var inpCopiedName = document.getElementById('copiedSourceTourneyName');
                                if (inpCopiedName) inpCopiedName.value = tourney.name;
                                var inpCopiedFrom = document.getElementById('copiedFrom');
                                if (inpCopiedFrom) inpCopiedFrom.value = tourney.id;

                                if (tournamentId) {
                                    storeSetupItem('tourma_target_team_count_' + tournamentId, requiredTeams);
                                    storeSetupItem('tourma_copied_source_name_' + tournamentId, tourney.name);
                                    storeSetupItem('tourma_copied_from_' + tournamentId, tourney.id);
                                }

                                // 5. Update UI Banner
                                updateCopiedConfigBanner(tourney.name, requiredTeams);

                                // 6. Close modal
                                closeCopyConfigModal();
                                } catch (error) {
                                    alert(error.message || "Không lưu được điểm và cấu hình.");
                                } finally {
                                    if (copyButton) copyButton.disabled = false;
                                }
                            }

                            function updateCopiedConfigBanner(sourceName, teamCount) {
                                var banner = document.getElementById('copiedConfigBanner');
                                var nameEl = document.getElementById('copiedTourneyNameDisplay');
                                var countEl = document.getElementById('copiedTourneyTeamCountDisplay');
                                if (!banner || !sourceName) return;

                                if (nameEl) nameEl.textContent = sourceName;
                                if (countEl) countEl.textContent = (teamCount > 0 ? teamCount : '0');
                                banner.style.display = 'flex';
                            }

                            function clearCopiedConfig() {
                                var banner = document.getElementById('copiedConfigBanner');
                                if (banner) banner.style.display = 'none';

                                var inpTarget = document.getElementById('targetTeamCount');
                                if (inpTarget) inpTarget.value = '';
                                var inpCopiedName = document.getElementById('copiedSourceTourneyName');
                                if (inpCopiedName) inpCopiedName.value = '';
                                var inpCopiedFrom = document.getElementById('copiedFrom');
                                if (inpCopiedFrom) inpCopiedFrom.value = '';
                                window.targetTeamCount = 0;

                                if (tournamentId) {
                                    removeSetupItem('tourma_target_team_count_' + tournamentId);
                                    removeSetupItem('tourma_copied_source_name_' + tournamentId);
                                    removeSetupItem('tourma_copied_from_' + tournamentId);
                                }
                            }

                            function changeTournamentTier(tier) {
                                if (!isRollingSubTournament || !tier) return;
                                tier = tier.toUpperCase();
                                currentTier = tier;
                                var inp = document.getElementById('selectedTierName');
                                if (inp) inp.value = tier;

                                // Update UI buttons
                                var btns = document.querySelectorAll('.tier-pill-btn');
                                btns.forEach(function (btn) {
                                    var t = btn.getAttribute('data-tier');
                                    btn.classList.remove('active', 'tier-s', 'tier-a', 'tier-b', 'tier-c', 'tier-d');
                                    if (t === tier) {
                                        btn.classList.add('active', 'tier-' + tier.toLowerCase());
                                    }
                                });

                                // Update sidebar tier badge dynamically if present
                                var sidebarBadge = document.querySelector('.sidebar-subtourney-badge');
                                if (sidebarBadge) {
                                    var sidebarTierTag = sidebarBadge.querySelector('.tier-tag');
                                    if (!sidebarTierTag) {
                                        sidebarTierTag = document.createElement('span');
                                        sidebarTierTag.style.marginLeft = '0.55rem';
                                        sidebarTierTag.style.fontWeight = '800';
                                        sidebarBadge.appendChild(sidebarTierTag);
                                    }
                                    sidebarTierTag.className = 'tier-tag tier-' + tier.toLowerCase();
                                    sidebarTierTag.textContent = '[' + tier + ']';
                                }

                                // Save to localStorage & AJAX persist to database
                                if (tournamentId) {
                                    storeSetupItem('tourma_tier_' + tournamentId, tier);

                                    var ctx = "${pageContext.request.contextPath}";
                                    fetch(ctx + "/rolling/update-tier?tournamentId=" + encodeURIComponent(tournamentId) + "&tierName=" + encodeURIComponent(tier), {
                                        method: "POST"
                                    }).then(function (res) {
                                        return res.json();
                                    }).then(function (data) {
                                        if (data && data.status === 'success') {
                                            var ind = document.getElementById('tierSaveIndicator');
                                            if (ind) {
                                                ind.style.display = 'inline-flex';
                                                setTimeout(function () { ind.style.display = 'none'; }, 2000);
                                            }
                                        }
                                    }).catch(function (err) {
                                        console.log("Tier updated locally, will sync on form submit.");
                                    });
                                }
                            }

                            function isPowerOfTwo(n) {
                                var val = Number(n);
                                return val > 0 && (val & (val - 1)) === 0;
                            }

                            function validatePowerOfTwoInput(inputEl) {
                                var val = Number(inputEl.value);
                                var isErr = inputEl && inputEl.value.trim() !== '' && (!isPowerOfTwo(val) || val < 4);
                                var err1 = document.getElementById('dePowerErrorMsg1');
                                var err2 = document.getElementById('dePowerErrorMsg2');
                                var errGsl = document.getElementById('gslStage1PowerErrorMsg');
                                if (err1) err1.style.display = isErr ? 'block' : 'none';
                                if (err2) err2.style.display = isErr ? 'block' : 'none';
                                if (errGsl) errGsl.style.display = isErr ? 'block' : 'none';
                                return !isErr;
                            }

                            var hasDbStage1Matches = <%= tDao.hasStageMatches(tournamentId, 1) %>;
                            var hasStage1Matches = hasDbStage1Matches;
                            var hasStage2Matches = <%= tDao.hasStageMatches(tournamentId, 2) %>;

                            // Check if bracket already has completed / scored matches for Stage 1 vs Stage 2
                            if (tournamentId) {
                                try {
                                    var gObj = JSON.parse(readSetupItem("tourma_group_matches_" + tournamentId));
                                    var rrObj = JSON.parse(readSetupItem("tourma_rr_matches_" + tournamentId));
                                    var uObj = JSON.parse(readSetupItem("tourma_matches_" + tournamentId));
                                    var deObj = JSON.parse(readSetupItem("tourma_de_matches_" + tournamentId));

                                    function checkMatchesPlayed(mObj) {
                                        if (!mObj) return false;
                                        var matchesMap = mObj.matchesMap || mObj;
                                        if (typeof matchesMap !== 'object') return false;
                                        var keys = Object.keys(matchesMap);
                                        for (var i = 0; i < keys.length; i++) {
                                            var m = matchesMap[keys[i]];
                                            if (m && (m.status === 'COMPLETED' || m.status === 'done' ||
                                                (m.team1 && m.team1.score !== undefined && String(m.team1.score).trim() !== '') ||
                                                (m.team2 && m.team2.score !== undefined && String(m.team2.score).trim() !== ''))) {
                                                return true;
                                            }
                                        }
                                        return false;
                                    }

                                    if (checkMatchesPlayed(gObj) || checkMatchesPlayed(rrObj)) {
                                        hasStage1Matches = true;
                                    }

                                    if (checkMatchesPlayed(uObj) || checkMatchesPlayed(deObj)) {
                                        var mCfgRaw = readSetupItem("tourma_multi_config_" + tournamentId);
                                        if (mCfgRaw) {
                                            try {
                                                var mCfg = JSON.parse(mCfgRaw);
                                                if (mCfg && mCfg.stage2MatchesCreated) {
                                                    hasStage2Matches = true;
                                                } else {
                                                    hasStage1Matches = true;
                                                }
                                            } catch (e) { hasStage1Matches = true; }
                                        } else {
                                            hasStage1Matches = true;
                                        }
                                    }
                                } catch (e) { }
                            }

                            hasOngoingMatches = hasStage1Matches || hasStage2Matches;

                            // Select Stage Model (SINGLE_STAGE vs MULTI_STAGE)
                            function selectStageType(typeValue, isUserClick) {
                                if (isUserClick && hasStage1Matches) {
                                    alert('🔒 Stage 1 đã có trận đấu diễn ra. Không thể thay đổi mô hình giải đấu!');
                                    return;
                                }
                                document.getElementById('selectedTournamentType').value = typeValue;

                                var btnSingle = document.getElementById('btnToggleSingleStage');
                                var btnMulti = document.getElementById('btnToggleMultiStage');
                                var singlePanel = document.getElementById('singleStagePanel');
                                var multiPanel = document.getElementById('multiStagePanel');
                                var badgeDisplay = document.getElementById('stageBadgeDisplay');

                                if (typeValue === 'MULTI_STAGE') {
                                    if (btnSingle) btnSingle.classList.remove('active');
                                    if (btnMulti) btnMulti.classList.add('active');
                                    if (singlePanel) singlePanel.style.display = 'none';
                                    if (multiPanel) multiPanel.style.display = 'block';
                                    if (badgeDisplay) {
                                        badgeDisplay.innerText = 'MULTI STAGE';
                                        badgeDisplay.style.background = 'rgba(45, 212, 191, 0.12)';
                                        badgeDisplay.style.color = '#2dd4bf';
                                        badgeDisplay.style.borderColor = 'rgba(45, 212, 191, 0.3)';
                                    }
                                } else {
                                    if (btnSingle) btnSingle.classList.add('active');
                                    if (btnMulti) btnMulti.classList.remove('active');
                                    if (singlePanel) singlePanel.style.display = 'block';
                                    if (multiPanel) multiPanel.style.display = 'none';
                                    if (badgeDisplay) {
                                        badgeDisplay.innerText = 'SINGLE STAGE';
                                        badgeDisplay.style.background = 'rgba(251, 191, 36, 0.12)';
                                        badgeDisplay.style.color = '#fbbf24';
                                        badgeDisplay.style.borderColor = 'rgba(251, 191, 36, 0.3)';
                                    }
                                }
                            }

                            // Single Stage format selection
                            function selectFormat(formatValue, isUserClick) {
                                if (isUserClick && hasStage1Matches) {
                                    alert('🔒 Stage 1 đã có trận đấu diễn ra. Thể thức Stage 1 đã bị khóa!');
                                    return;
                                }
                                document.getElementById('selectedFormat').value = formatValue;
                                const isRoundRobin = formatValue === 'ROUND_ROBIN';

                                var wdlPanel = document.getElementById('wdlPointsPanel');
                                if (wdlPanel) wdlPanel.style.display = isRoundRobin ? 'block' : 'none';

                                var btnSingle = document.getElementById('pillSingleElim');
                                var btnDouble = document.getElementById('pillDoubleElim');
                                var btnRound = document.getElementById('pillRoundRobin');

                                if (btnSingle) btnSingle.classList.toggle('active', formatValue === 'SINGLE_ELIMINATION');
                                if (btnDouble) btnDouble.classList.toggle('active', formatValue === 'DOUBLE_ELIMINATION');
                                if (btnRound) btnRound.classList.toggle('active', isRoundRobin);
                                var btnGroup = document.getElementById('pillSingleGroup');
                                var btnSwiss = document.getElementById('pillSingleSwiss');
                                if (btnGroup) btnGroup.classList.toggle('active', formatValue === 'GROUP_STAGE');
                                if (btnSwiss) btnSwiss.classList.toggle('active', formatValue === 'SWISS_LITE');
                            }

                            // Multi Stage: Stage 1 format selection
                            function selectStage1Format(formatVal, isUserClick) {
                                if (isUserClick && hasStage1Matches) {
                                    alert('🔒 Stage 1 đã có trận đấu diễn ra. Thể thức Stage 1 đã bị khóa!');
                                    return;
                                }
                                document.getElementById('stage1Format').value = formatVal;
                                document.getElementById('selectedFormat').value = formatVal;
                                var ids = ['pillStage1RR', 'pillStage1GR', 'pillStage1SE', 'pillStage1DE', 'pillStage1GSL', 'pillStage1Swiss'];
                                var vals = ['ROUND_ROBIN', 'GROUP_STAGE', 'SINGLE_ELIMINATION', 'DOUBLE_ELIMINATION', 'GSL', 'SWISS_LITE'];
                                for (var i = 0; i < ids.length; i++) {
                                    var btn = document.getElementById(ids[i]);
                                    if (btn) btn.classList.toggle('active', vals[i] === formatVal);
                                }

                                // Toggle sub-panels for dynamic input fields
                                var pRR = document.getElementById('stage1FieldsRR');
                                var pGR = document.getElementById('stage1FieldsGR');
                                var pSE = document.getElementById('stage1FieldsSE');
                                var pDE = document.getElementById('stage1FieldsDE');
                                var pGSL = document.getElementById('stage1FieldsGSL');
                                var pSwiss = document.getElementById('stage1FieldsSwiss');

                                if (pRR) pRR.style.display = (formatVal === 'ROUND_ROBIN') ? 'block' : 'none';
                                if (pGR) pGR.style.display = (formatVal === 'GROUP_STAGE') ? 'block' : 'none';
                                if (pSE) pSE.style.display = (formatVal === 'SINGLE_ELIMINATION') ? 'block' : 'none';
                                if (pDE) pDE.style.display = (formatVal === 'DOUBLE_ELIMINATION') ? 'block' : 'none';
                                if (pGSL) pGSL.style.display = (formatVal === 'GSL') ? 'block' : 'none';
                                if (pSwiss) pSwiss.style.display = (formatVal === 'SWISS_LITE') ? 'block' : 'none';
                            }

                            // Multi Stage: Stage 2 format selection (Can still be changed if Stage 2 has not started!)
                            function selectStage2Format(formatVal, isUserClick) {
                                if (isUserClick && hasStage2Matches) {
                                    alert('🔒 Stage 2 đã có trận đấu diễn ra. Thể thức Stage 2 đã bị khóa!');
                                    return;
                                }
                                document.getElementById('stage2Format').value = formatVal;
                                var btnSE = document.getElementById('pillStage2SE');
                                var btnDE = document.getElementById('pillStage2DE');
                                var btnRR = document.getElementById('pillStage2RR');

                                if (btnSE) btnSE.classList.toggle('active', formatVal === 'SINGLE_ELIMINATION');
                                if (btnDE) btnDE.classList.toggle('active', formatVal === 'DOUBLE_ELIMINATION');
                                if (btnRR) btnRR.classList.toggle('active', formatVal === 'ROUND_ROBIN');

                                var s2ConfigContainer = document.getElementById('stage2ConfigContainer');
                                if (s2ConfigContainer) {
                                    s2ConfigContainer.style.display = (formatVal === 'ROUND_ROBIN') ? 'block' : 'none';
                                }

                                updateStage1AdvanceConstraints(formatVal);
                            }

                            function updateStage1AdvanceConstraints(s2Format) {
                                var isStage2RR = (s2Format === 'ROUND_ROBIN');
                                var s1Inputs = [
                                    document.getElementById('stage1AdvanceRR'),
                                    document.getElementById('stage1AdvanceGR'),
                                    document.getElementById('stage1AdvanceSE'),
                                    document.getElementById('stage1AdvanceDE'),
                                    document.getElementById('stage1AdvanceGSL')
                                ];

                                s1Inputs.forEach(function (inp) {
                                    if (!inp) return;
                                    inp.setAttribute('min', '4');
                                    if (isStage2RR) {
                                        inp.setAttribute('max', '24');
                                        inp.title = 'Stage 2 là Vòng Tròn: Từ 4 đến 24 đội đi tiếp';
                                    } else {
                                        inp.removeAttribute('max');
                                        inp.title = 'Tối thiểu 4 đội đi tiếp';
                                    }
                                });
                            }

                            function readConfigNumber(input, fallback) {
                                var value = input ? parseInt(input.value, 10) : NaN;
                                return isNaN(value) ? fallback : value;
                            }

                            function persistFormatSelection() {
                                var selectedType = document.getElementById('selectedTournamentType').value;
                                var selectedVal = document.getElementById('selectedFormat').value;

                                if (selectedType === 'MULTI_STAGE') {
                                    var s1F = document.getElementById('stage1Format').value;
                                    selectedVal = s1F;
                                    document.getElementById('selectedFormat').value = s1F;
                                }

                                if (tournamentId) {
                                    storeSetupItem("tourma_type_" + tournamentId, selectedType);
                                    storeSetupItem(storageKeyFormat, selectedVal);

                                    var advanceCountToSave = 0;
                                    var detailConfig;
                                    if (selectedType === 'MULTI_STAGE') {
                                        var s1F = document.getElementById('stage1Format').value;
                                        var s2F = document.getElementById('stage2Format').value;
                                        var s1Cfg = getStageConfigValues(1, s1F);
                                        var s2Cfg = getStageConfigValues(2, s2F);

                                        var multiConfig = {
                                            stage1Format: s1F,
                                            stage2Format: s2F,
                                            stage1Config: s1Cfg,
                                            stage2Config: s2Cfg
                                        };
                                        multiConfig.tournamentType = selectedType;
                                        detailConfig = multiConfig;
                                        storeSetupItem('tourma_multi_config_' + tournamentId, JSON.stringify(multiConfig));
                                        if (s1Cfg) advanceCountToSave = s1Cfg.totalAdvanceCount || s1Cfg.advanceCount || 0;
                                    } else {
                                        var sSingleCfg = getStageConfigValues(1, selectedVal);
                                        detailConfig = { tournamentType: selectedType, stage1Format: selectedVal, stage1Config: sSingleCfg };
                                        if (sSingleCfg) advanceCountToSave = sSingleCfg.totalAdvanceCount || sSingleCfg.advanceCount || 0;

                                        if (selectedVal === 'ROUND_ROBIN') {
                                            var winInp = document.querySelector('input[name="winPoints"]');
                                            var drawInp = document.querySelector('input[name="drawPoints"]');
                                            var lossInp = document.querySelector('input[name="lossPoints"]');
                                            var legsInp = document.querySelector('input[name="legsCount"]');
                                            var rrConfig = {
                                                winPoints: winInp ? (readConfigNumber(winInp, 3)) : 3,
                                                drawPoints: drawInp ? (readConfigNumber(drawInp, 1)) : 1,
                                                lossPoints: lossInp ? (readConfigNumber(lossInp, 0)) : 0,
                                                legsCount: legsInp ? (readConfigNumber(legsInp, 1)) : 1
                                            };
                                            detailConfig.stage1Config = rrConfig;
                                            storeSetupItem('tourma_rr_config_' + tournamentId, JSON.stringify(rrConfig));
                                        }
                                    }

                                    document.getElementById("detailConfig").value = JSON.stringify(detailConfig);
                                    if (advanceCountToSave > 0) {
                                        storeSetupItem('tourma_advance_count_' + tournamentId, advanceCountToSave);
                                        storeSetupItem('tourma_cut_target_' + tournamentId, advanceCountToSave);
                                        // Also write to hidden form field so it gets saved to DB on next page
                                        var hiddenAdv = document.getElementById('advancingSeatsCount');
                                        if (hiddenAdv) hiddenAdv.value = advanceCountToSave;
                                    }
                                }
                            }

                            function getStageConfigValues(stageNum, formatVal) {
                                var prefix = 'stage' + stageNum;
                                if (formatVal === 'ROUND_ROBIN') {
                                    var adv = document.getElementById(prefix + 'AdvanceRR');
                                    var win = document.getElementById(prefix + 'WinPointsRR');
                                    var draw = document.getElementById(prefix + 'DrawPointsRR');
                                    var loss = document.getElementById(prefix + 'LossPointsRR');
                                    var legs = document.getElementById(prefix + 'LegsCountRR');
                                    return {
                                        advanceCount: adv ? (readConfigNumber(adv, 0)) : 0,
                                        winPoints: win ? (readConfigNumber(win, 3)) : 3,
                                        drawPoints: draw ? (readConfigNumber(draw, 1)) : 1,
                                        lossPoints: loss ? (readConfigNumber(loss, 0)) : 0,
                                        legsCount: legs ? (readConfigNumber(legs, 1)) : 1
                                    };
                                } else if (formatVal === 'GROUP_STAGE') {
                                    var adv = document.getElementById(prefix + 'AdvanceGR');
                                    var win = document.getElementById(prefix + 'WinPointsGR');
                                    var draw = document.getElementById(prefix + 'DrawPointsGR');
                                    var loss = document.getElementById(prefix + 'LossPointsGR');
                                    var legs = document.getElementById(prefix + 'LegsCountGR');
                                    return {
                                        totalAdvanceCount: adv ? (readConfigNumber(adv, 0)) : 0,
                                        winPoints: win ? (readConfigNumber(win, 3)) : 3,
                                        drawPoints: draw ? (readConfigNumber(draw, 1)) : 1,
                                        lossPoints: loss ? (readConfigNumber(loss, 0)) : 0,
                                        legsCount: legs ? (readConfigNumber(legs, 1)) : 1
                                    };
                                } else if (formatVal === 'SINGLE_ELIMINATION') {
                                    var adv = document.getElementById(prefix + 'AdvanceSE');
                                    return { advanceCount: adv ? (readConfigNumber(adv, 0)) : 0 };
                                } else if (formatVal === 'DOUBLE_ELIMINATION') {
                                    var adv = document.getElementById(prefix + 'AdvanceDE');
                                    return { advanceCount: adv ? (readConfigNumber(adv, 0)) : 0 };
                                } else if (formatVal === 'GSL') {
                                    var adv = document.getElementById(prefix + 'AdvanceGSL');
                                    var cnt = adv ? (parseInt(adv.value, 10) || 0) : 0;
                                    return { advanceCount: cnt, cutTarget: cnt };
                                } else if (formatVal === 'SWISS_LITE') {
                                    return { numTeams: 16, advanceCount: 8 };
                                }
                                return {};
                            }

                            function openFormatLockedModal() {
                                var modal = document.getElementById('formatLockedModalBackdrop');
                                if (modal) {
                                    modal.classList.add('show');
                                    document.body.style.overflow = 'hidden';
                                }
                            }

                            function closeFormatLockedModal() {
                                var modal = document.getElementById('formatLockedModalBackdrop');
                                if (modal) {
                                    modal.classList.remove('show');
                                    document.body.style.overflow = '';
                                }
                                selectStageType(originalType);
                                selectFormat(originalFormat);
                            }

                            function openLegsChangeModal() {
                                var modal = document.getElementById('legsChangeModalBackdrop');
                                if (modal) {
                                    modal.classList.add('show');
                                    document.body.style.overflow = 'hidden';
                                }
                            }

                            function closeLegsChangeModal() {
                                var modal = document.getElementById('legsChangeModalBackdrop');
                                if (modal) {
                                    modal.classList.remove('show');
                                    document.body.style.overflow = '';
                                }
                                var legsInp = document.querySelector('input[name="legsCount"]');
                                if (legsInp) legsInp.value = initialLegsCount;
                            }

                            function confirmLegsChangeAndSubmit() {
                                if (tournamentId) {
                                    try {
                                        removeSetupItem('tourma_rr_matches_' + tournamentId);
                                        removeSetupItem('tourma_rr_round_inputs_' + tournamentId);
                                        removeSetupItem('tourma_matches_' + tournamentId);
                                    } catch (e) { }
                                }
                                persistFormatSelection();
                                formatBypassWarning = true;
                                var modal = document.getElementById('legsChangeModalBackdrop');
                                if (modal) {
                                    modal.classList.remove('show');
                                    document.body.style.overflow = '';
                                }
                                if (window.submitStandaloneSetup) window.submitStandaloneSetup();
                                else document.getElementById('configureFormatForm').submit();
                            }

                            function getTotalTeamsCount() {
                                var confirmedRoster = document.getElementById('eloMainSetupForm');
                                if (confirmedRoster) return Number(confirmedRoster.dataset.teamCount);
                                if (tournamentId) {
                                    var rawTeams = readSetupItem('tourma_teams_' + tournamentId);
                                    if (rawTeams) {
                                        try {
                                            var parsed = JSON.parse(rawTeams);
                                            if (Array.isArray(parsed) && parsed.length > 0) return parsed.length;
                                        } catch (e) { }
                                    }
                                    var gRaw = readSetupItem('tourma_group_assignments_' + tournamentId);
                                    if (gRaw) {
                                        try {
                                            var gObj = JSON.parse(gRaw);
                                            var total = 0;
                                            Object.keys(gObj).forEach(function (k) { if (Array.isArray(gObj[k])) total += gObj[k].length; });
                                            if (total > 0) return total;
                                        } catch (e) { }
                                    }
                                }
                                if (window.serverTeams && window.serverTeams.length > 0) return window.serverTeams.length;
                                return 0;
                            }

                            function validateAdvCountLessThanTotal(advVal, inputEl, e, label) {
                                var numAdv = Number(advVal);
                                var totalTeams = getTotalTeamsCount();
                                if (totalTeams > 0 && numAdv >= totalTeams) {
                                    if (e && e.preventDefault) e.preventDefault();
                                    alert('⚠️ Số đội đi tiếp (' + numAdv + ' đội) phải luôn NHỎ HƠN tổng số đội hiện có của giải đấu (' + totalTeams + ' đội)!\n\nVui lòng nhập số đội đi tiếp nhỏ hơn ' + totalTeams + '.');
                                    if (inputEl) inputEl.focus();
                                    return false;
                                }
                                return true;
                            }

                            function validateStageInputs(stageNum, formatVal, e) {
                                var prefix = 'stage' + stageNum;
                                var stageName = 'Stage ' + stageNum;

                                if (formatVal === 'ROUND_ROBIN') {
                                    var el = document.getElementById(prefix + 'AdvanceRR');
                                    var val = el ? el.value.trim() : '';
                                    if (!val || Number(val) < 4) {
                                        if (e && e.preventDefault) e.preventDefault();
                                        alert('Số đội đi tiếp ở ' + stageName + ' tối thiểu là 4 đội!');
                                        if (el) el.focus();
                                        return false;
                                    }
                                    if (!validateAdvCountLessThanTotal(val, el, e, stageName)) return false;
                                } else if (formatVal === 'GROUP_STAGE') {
                                    var advG = document.getElementById(prefix + 'AdvanceGR');
                                    var advGVal = advG ? advG.value.trim() : '';

                                    if (!advGVal || Number(advGVal) < 4) {
                                        if (e && e.preventDefault) e.preventDefault();
                                        alert('Tổng số đội đi tiếp ở ' + stageName + ' tối thiểu là 4 đội!');
                                        if (advG) advG.focus();
                                        return false;
                                    }
                                    if (!validateAdvCountLessThanTotal(advGVal, advG, e, stageName)) return false;
                                } else if (formatVal === 'SINGLE_ELIMINATION') {
                                    var el = document.getElementById(prefix + 'AdvanceSE');
                                    var val = el ? el.value.trim() : '';
                                    if (!val || Number(val) < 4) {
                                        if (e && e.preventDefault) e.preventDefault();
                                        alert('Số đội đi tiếp ở ' + stageName + ' tối thiểu là 4 đội!');
                                        if (el) el.focus();
                                        return false;
                                    }
                                    if (!validateAdvCountLessThanTotal(val, el, e, stageName)) return false;
                                } else if (formatVal === 'DOUBLE_ELIMINATION') {
                                    var deInp = document.getElementById(prefix + 'AdvanceDE');
                                    var val = deInp ? deInp.value.trim() : '';
                                    if (!val || Number(val) < 4) {
                                        if (e && e.preventDefault) e.preventDefault();
                                        alert('Số đội đi tiếp ở ' + stageName + ' tối thiểu là 4 đội!');
                                        if (deInp) deInp.focus();
                                        return false;
                                    }
                                    if (!validateAdvCountLessThanTotal(val, deInp, e, stageName)) return false;
                                    if (!validatePowerOfTwoInput(deInp)) {
                                        if (e && e.preventDefault) e.preventDefault();
                                        alert('Số đội đi tiếp của thể thức Double Elimination ở ' + stageName + ' bắt buộc phải là số mũ của 2 và tối thiểu là 4 (ví dụ: 4, 8, 16...)');
                                        if (deInp) deInp.focus();
                                        return false;
                                    }
                                } else if (formatVal === 'GSL') {
                                    var gslInp = document.getElementById(prefix + 'AdvanceGSL');
                                    var val = gslInp ? gslInp.value.trim() : '';
                                    if (!val || Number(val) < 4) {
                                        if (e && e.preventDefault) e.preventDefault();
                                        alert('Tổng số đội đi tiếp ở ' + stageName + ' tối thiểu là 4 đội!');
                                        if (gslInp) gslInp.focus();
                                        return false;
                                    }
                                    if (!validateAdvCountLessThanTotal(val, gslInp, e, stageName)) return false;
                                    if (!validatePowerOfTwoInput(gslInp)) {
                                        if (e && e.preventDefault) e.preventDefault();
                                        alert('Tổng số đội đi tiếp của thể thức GSL ở ' + stageName + ' bắt buộc phải là số mũ của 2 và tối thiểu là 4 (ví dụ: 4, 8, 16...)');
                                        if (gslInp) gslInp.focus();
                                        return false;
                                    }
                                }
                                return true;
                            }

                            function validateAndSubmitFormat(e) {
                                if (formatBypassWarning) return true;

                                var currentType = document.getElementById('selectedTournamentType').value;
                                var currentSelected = document.getElementById('selectedFormat').value;

                                // Validate Multi Stage required fields for Stage 1
                                if (currentType === 'MULTI_STAGE') {
                                    var s1F = document.getElementById('stage1Format').value;
                                    var s2F = document.getElementById('stage2Format').value;
                                    if (!validateStageInputs(1, s1F, e)) return false;

                                    // If Stage 2 is ROUND_ROBIN, advancing teams from Stage 1 MUST be <= 24 and >= 4!
                                    if (s2F === 'ROUND_ROBIN') {
                                        var s1AdvCount = 0;
                                        var advInputEl = null;
                                        if (s1F === 'ROUND_ROBIN') advInputEl = document.getElementById('stage1AdvanceRR');
                                        else if (s1F === 'GROUP_STAGE') advInputEl = document.getElementById('stage1AdvanceGR');
                                        else if (s1F === 'SINGLE_ELIMINATION') advInputEl = document.getElementById('stage1AdvanceSE');
                                        else if (s1F === 'DOUBLE_ELIMINATION') advInputEl = document.getElementById('stage1AdvanceDE');
                                        else if (s1F === 'GSL') advInputEl = document.getElementById('stage1AdvanceGSL');
                                        else if (s1F === 'SWISS_LITE') s1AdvCount = 8;

                                        if (advInputEl && advInputEl.value) {
                                            s1AdvCount = parseInt(advInputEl.value.trim(), 10) || 0;
                                        }

                                        if (s1AdvCount > 24) {
                                            if (e && e.preventDefault) e.preventDefault();
                                            alert('⚠️ Thể thức Vòng Tròn (Round Robin) ở Stage 2 chỉ hỗ trợ tối đa 24 đội tham gia!\n\nVui lòng nhập số đội đi tiếp từ Stage 1 tối đa là 24 đội (Hiện tại bạn đang nhập: ' + s1AdvCount + ' đội).');
                                            if (advInputEl) advInputEl.focus();
                                            return false;
                                        }
                                        if (s1AdvCount < 4 && s1F !== 'SWISS_LITE') {
                                            if (e && e.preventDefault) e.preventDefault();
                                            alert('⚠️ Số đội đi tiếp từ Stage 1 tối thiểu là 4 đội!');
                                            if (advInputEl) advInputEl.focus();
                                            return false;
                                        }
                                    }
                                }

                                // If Stage 1 has started and Stage 1 format or type changed, block and show popup!
                                if (hasStage1Matches && (currentSelected !== originalFormat || currentType !== originalType)) {
                                    if (e && e.preventDefault) e.preventDefault();
                                    openFormatLockedModal();
                                    return false;
                                }

                                // If Round Robin and existing schedule exists, check if legsCount changed
                                if (currentType === 'SINGLE_STAGE' && currentSelected === 'ROUND_ROBIN' && tournamentId) {
                                    var hasPriorRRSchedule = (originalFormat === 'ROUND_ROBIN' && hasDbStage1Matches)
                                            || !!readSetupItem('tourma_rr_matches_' + tournamentId);
                                    var legsInp = document.querySelector('input[name="legsCount"]');
                                    var newLegsCount = legsInp ? (parseInt(legsInp.value) || 1) : 1;

                                    if (hasPriorRRSchedule && newLegsCount !== initialLegsCount) {
                                        if (e && e.preventDefault) e.preventDefault();
                                        openLegsChangeModal();
                                        return false;
                                    }
                                }

                                persistFormatSelection();
                                return true;
                            }

                            // Restore format state on page load
                            window.addEventListener('DOMContentLoaded', function () {
                                var savedType = "<%= currentType %>";
                                var savedFormat = "<%= currentFormat %>";
                                var appliedTemplate = document.getElementById('setup-applied-template');
                                if (tournamentId && !appliedTemplate) {
                                    if (readSetupItem("tourma_type_" + tournamentId)) {
                                        savedType = readSetupItem("tourma_type_" + tournamentId);
                                    }
                                    if (readSetupItem(storageKeyFormat)) {
                                        savedFormat = readSetupItem(storageKeyFormat);
                                    }
                                }
                                originalType = savedType || 'SINGLE_STAGE';
                                originalFormat = savedFormat || 'SINGLE_ELIMINATION';

                                selectStageType(originalType);
                                selectFormat(originalFormat);

                                // Restore Multi Stage config if exists
                                var cachedMultiConfig = appliedTemplate ? null : readSetupItem('tourma_multi_config_' + tournamentId);
                                if (originalType === 'MULTI_STAGE' && tournamentId && (window.TourmaMultiStageConfig || cachedMultiConfig)) {
                                    try {
                                        var mCfg = appliedTemplate ? window.TourmaMultiStageConfig
                                            : (cachedMultiConfig ? JSON.parse(cachedMultiConfig) : window.TourmaMultiStageConfig);
                                        if (mCfg) {
                                            if (mCfg.stage1Format) selectStage1Format(mCfg.stage1Format);
                                            if (mCfg.stage2Format) selectStage2Format(mCfg.stage2Format);

                                            var restoreStage = function (stageNum, sFormat, cfg) {
                                                var prefix = 'stage' + stageNum;
                                                cfg = cfg || {};
                                                var fallbackAdv = stageNum === 1 ? parseInt(readSetupItem('tourma_advance_count_' + tournamentId) || '0', 10) : 0;
                                                if (sFormat === 'ROUND_ROBIN') {
                                                    var el = document.getElementById(prefix + 'AdvanceRR');
                                                    var win = document.getElementById(prefix + 'WinPointsRR');
                                                    var draw = document.getElementById(prefix + 'DrawPointsRR');
                                                    var loss = document.getElementById(prefix + 'LossPointsRR');
                                                    var legs = document.getElementById(prefix + 'LegsCountRR');
                                                    var rrAdv = cfg.advanceCount || fallbackAdv;
                                                    if (el && rrAdv > 0) el.value = rrAdv;
                                                    if (win && cfg.winPoints !== undefined) win.value = cfg.winPoints;
                                                    if (draw && cfg.drawPoints !== undefined) draw.value = cfg.drawPoints;
                                                    if (loss && cfg.lossPoints !== undefined) loss.value = cfg.lossPoints;
                                                    if (legs && cfg.legsCount !== undefined) legs.value = cfg.legsCount;
                                                } else if (sFormat === 'GROUP_STAGE') {
                                                    var advEl = document.getElementById(prefix + 'AdvanceGR');
                                                    var winEl = document.getElementById(prefix + 'WinPointsGR');
                                                    var drawEl = document.getElementById(prefix + 'DrawPointsGR');
                                                    var lossEl = document.getElementById(prefix + 'LossPointsGR');
                                                    var legsEl = document.getElementById(prefix + 'LegsCountGR');
                                                    var grAdv = cfg.totalAdvanceCount || cfg.advanceCount || fallbackAdv;
                                                    if (advEl && grAdv > 0) advEl.value = grAdv;
                                                    if (winEl && cfg.winPoints !== undefined) winEl.value = cfg.winPoints;
                                                    if (drawEl && cfg.drawPoints !== undefined) drawEl.value = cfg.drawPoints;
                                                    if (lossEl && cfg.lossPoints !== undefined) lossEl.value = cfg.lossPoints;
                                                    if (legsEl && cfg.legsCount !== undefined) legsEl.value = cfg.legsCount;
                                                } else if (sFormat === 'SINGLE_ELIMINATION') {
                                                    var el = document.getElementById(prefix + 'AdvanceSE');
                                                    var cnt = cfg.advanceCount || fallbackAdv;
                                                    if (el && cnt > 0) el.value = cnt;
                                                } else if (sFormat === 'DOUBLE_ELIMINATION') {
                                                    var el = document.getElementById(prefix + 'AdvanceDE');
                                                    var cnt = cfg.advanceCount || fallbackAdv;
                                                    if (el && cnt > 0) el.value = cnt;
                                                } else if (sFormat === 'GSL') {
                                                    var el = document.getElementById(prefix + 'AdvanceGSL');
                                                    var cnt = cfg.advanceCount || parseInt(readSetupItem('tourma_gsl_advance_count_' + tournamentId) || '0', 10) || fallbackAdv;
                                                    if (el && cnt > 0) el.value = cnt;
                                                }
                                            };

                                            restoreStage(1, mCfg.stage1Format, mCfg.stage1Config);
                                            restoreStage(2, mCfg.stage2Format, mCfg.stage2Config);
                                        }
                                    } catch (e) { }
                                }

                                // Restore single-stage rules from the database-backed configuration.
                                if (originalType === 'SINGLE_STAGE' && window.TourmaMultiStageConfig) {
                                    var rules = window.TourmaMultiStageConfig.stage1Config || {};
                                    ['winPoints', 'drawPoints', 'lossPoints', 'legsCount'].forEach(function (name) {
                                        var input = document.querySelector('input[name="' + name + '"]');
                                        if (input && rules[name] !== undefined) input.value = rules[name];
                                    });
                                    initialLegsCount = Number(rules.legsCount) || 1;
                                }

                                // Apply Stage Locks UI
                                if (hasStage1Matches) {
                                    var btnSingle = document.getElementById('btnToggleSingleStage');
                                    var btnMulti = document.getElementById('btnToggleMultiStage');
                                    if (btnSingle) { btnSingle.disabled = true; btnSingle.style.opacity = '0.55'; btnSingle.title = '🔒 Stage 1 đã có trận đấu diễn ra, không thể thay đổi mô hình giải!'; }
                                    if (btnMulti) { btnMulti.disabled = true; btnMulti.style.opacity = '0.55'; btnMulti.title = '🔒 Stage 1 đã có trận đấu diễn ra, không thể thay đổi mô hình giải!'; }

                                    var s1Pills = ['pillStage1RR', 'pillStage1GR', 'pillStage1SE', 'pillStage1DE', 'pillStage1GSL', 'pillStage1Swiss', 'pillSingleElim', 'pillDoubleElim', 'pillRoundRobin'];
                                    s1Pills.forEach(function (id) {
                                        var btn = document.getElementById(id);
                                        if (btn) {
                                            btn.disabled = true;
                                            btn.style.opacity = '0.55';
                                            btn.style.cursor = 'not-allowed';
                                            btn.title = '🔒 Stage 1 đã có trận đấu diễn ra, thể thức Stage 1 đã bị khóa!';
                                        }
                                    });
                                }

                                if (hasStage2Matches) {
                                    var s2Pills = ['pillStage2SE', 'pillStage2DE', 'pillStage2RR'];
                                    s2Pills.forEach(function (id) {
                                        var btn = document.getElementById(id);
                                        if (btn) {
                                            btn.disabled = true;
                                            btn.style.opacity = '0.55';
                                            btn.style.cursor = 'not-allowed';
                                            btn.title = '🔒 Stage 2 đã có trận đấu diễn ra, thể thức Stage 2 đã bị khóa!';
                                        }
                                    });
                                }

                                // Restore Tier if saved in localStorage (only for Rolling Sub-tournaments)
                                if (isRollingSubTournament && tournamentId && !appliedTemplate) {
                                    var savedTier = readSetupItem('tourma_tier_' + tournamentId);
                                    if (savedTier && savedTier !== currentTier) {
                                        changeTournamentTier(savedTier);
                                    }
                                }

                                // Restore Copied Config state if present from URL params or localStorage
                                if (appliedTemplate) {
                                    var teamCount = appliedTemplate.dataset.teamCount;
                                    window.targetTeamCount = Number(teamCount);
                                    document.getElementById('targetTeamCount').value = teamCount;
                                    document.getElementById('copiedFrom').value = '';
                                    document.getElementById('copiedSourceTourneyName').value = '';
                                    return;
                                }
                                var paramTargetTeams = "<%= (targetTeamCountParam != null) ? targetTeamCountParam : "" %>";
                                var paramCopiedName = "<%= (copiedSourceTourneyNameParam != null) ? copiedSourceTourneyNameParam.replace("\"", "\\\"") : "" %>";
                            var paramCopiedFrom = "<%= (copiedFromParam != null) ? copiedFromParam : "" %>";

                            if (!paramTargetTeams && tournamentId) {
                                paramTargetTeams = readSetupItem('tourma_target_team_count_' + tournamentId) || '';
                            }
                            if (!paramCopiedName && tournamentId) {
                                paramCopiedName = readSetupItem('tourma_copied_source_name_' + tournamentId) || '';
                            }
                            if (!paramCopiedFrom && tournamentId) {
                                paramCopiedFrom = readSetupItem('tourma_copied_from_' + tournamentId) || '';
                            }

                            if (paramTargetTeams && Number(paramTargetTeams) > 0) {
                                window.targetTeamCount = Number(paramTargetTeams);
                                var inpT = document.getElementById('targetTeamCount');
                                if (inpT) inpT.value = paramTargetTeams;
                                var inpN = document.getElementById('copiedSourceTourneyName');
                                if (inpN) inpN.value = paramCopiedName;
                                var inpF = document.getElementById('copiedFrom');
                                if (inpF) inpF.value = paramCopiedFrom;
                                updateCopiedConfigBanner(paramCopiedName || 'Giải đấu đã sao chép', Number(paramTargetTeams));
                            }
                    });
                        </script>
                        <script src="${pageContext.request.contextPath}/js/format-presentation.js?v=2"></script>
                        <c:if test="${setupTemplatesAvailable}">
                            <script src="${pageContext.request.contextPath}/js/rolling/config-templates.js?v=2"></script>
                        </c:if>
                        <% if (embeddedFormat) { %></section><% } else { %>
                    </body>

                    </html>
                    <% } %>
