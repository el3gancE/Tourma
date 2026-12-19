<%@page contentType="text/html" pageEncoding="UTF-8"%>
<%@taglib prefix="c" uri="http://java.sun.com/jsp/jstl/core"%>
<%@taglib prefix="fmt" uri="http://java.sun.com/jsp/jstl/fmt"%>
<%@taglib prefix="tourma" tagdir="/WEB-INF/tags"%>
<!DOCTYPE html>
<html lang="vi" data-theme="light">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <tourma:page-title label="Tổng quan giải chính" contextName="${eloMain.name}"/>
    <script src="${pageContext.request.contextPath}/js/theme.js?v=20261125"></script>
    <link rel="stylesheet" href="${pageContext.request.contextPath}/css/design-tokens.css?v=20261125">
    <link rel="stylesheet" href="${pageContext.request.contextPath}/css/ui-base.css?v=18">
    <link rel="stylesheet" href="${pageContext.request.contextPath}/css/workspace.css?v=21">
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.4.0/css/all.min.css">
    <link rel="stylesheet" href="${pageContext.request.contextPath}/css/tournament-workspace.css?v=18">
    <link rel="stylesheet" href="${pageContext.request.contextPath}/css/rolling/rolling-create-tournament.css">
    <link rel="stylesheet" href="${pageContext.request.contextPath}/css/elo-series.css?v=10">
    <c:if test="${eloMainSetup}">
        <link rel="stylesheet" href="${pageContext.request.contextPath}/css/popup.css">
        <link rel="stylesheet" href="${pageContext.request.contextPath}/css/tournament-setup.css">
        <script defer src="${pageContext.request.contextPath}/js/standalone-format-layout.js?v=3"></script>
    </c:if>
    <script defer src="${pageContext.request.contextPath}/js/elo-qualifier.js?v=main-setup"></script>
</head>
<body class="ui-page workspace-page tournament-workspace series-page series-form-page subtournament-create-page elo-page ${eloMainSetup ? 'teams-page standalone-setup' : ''}">
<jsp:include page="/common/component/header.jsp">
    <jsp:param name="active" value="my-series"/><jsp:param name="themeToggle" value="true"/>
</jsp:include>
<c:url var="eventList" value="/elo/tournaments"><c:param name="id" value="${eloSeries.id}"/></c:url>
<c:url var="mainUrl" value="/elo/main"><c:param name="id" value="${eloSeries.id}"/><c:param name="mainId" value="${eloMain.id}"/></c:url>
<fmt:setLocale value="vi_VN"/>
<div class="tournament-shell">
    <details class="tournament-navigation" open>
        <summary>Điều hướng chuỗi giải</summary>
        <jsp:include page="/common/component/sidebar.jsp"><jsp:param name="seriesId" value="${eloSeries.id}"/></jsp:include>
    </details>
    <main class="${eloMainSetup ? 'teams-main' : 'series-main'}">
    <c:choose>
    <c:when test="${eloMainSetup}">
        <header class="teams-page-header">
            <h1 class="page-main-title">Thể thức &amp; đội tham gia</h1>
            <div class="teams-page-actions">
                <a class="btn btn-secondary" href="<c:out value='${mainUrl}'/>">Quay lại</a>
                <button class="btn btn-mint" type="submit" form="eloMainSetupForm">Tiếp tục</button>
            </div>
        </header>
        <c:if test="${not empty eloError}"><p class="elo-error" role="alert"><c:out value="${eloError}"/></p></c:if>
        <c:set var="standaloneFormatEmbedded" value="${true}" scope="request"/>
        <jsp:include page="/common/configure-tournament-format.jsp">
            <jsp:param name="id" value="${eloMain.id}"/>
        </jsp:include>
        <c:remove var="standaloneFormatEmbedded" scope="request"/>
        <section class="team-panel-card">
            <div class="team-panel-header">
                <h2 class="team-panel-title">Đội đã giành suất</h2>
                <span class="count-badge">${eloMain.seats.size()} đội</span>
            </div>
            <div class="table-scroll-wrapper" tabindex="0" role="region" aria-label="Danh sách đội đã giành suất">
                <table class="table">
                    <thead><tr><th scope="col">Seed</th><th scope="col">Đội</th><th scope="col">Nhóm vòng loại</th></tr></thead>
                    <tbody><c:forEach items="${eloMain.seats}" var="seat" varStatus="row">
                        <tr><td>${row.count}</td><td><c:out value="${seat.name}"/></td><td><c:out value="${seat.group}"/></td></tr>
                    </c:forEach></tbody>
                </table>
            </div>
        </section>
        <form id="eloMainSetupForm" method="post" action="<c:out value='${mainUrl}'/>" data-team-count="${eloMain.seats.size()}">
            <input type="hidden" name="action" value="openMain">
        </form>
    </c:when>
    <c:otherwise>
        <div data-ui-style="rolling-create-tournament-jsp-002">
            <a class="text-muted" href="<c:out value='${eventList}'/>"><i class="fa-solid fa-arrow-left" aria-hidden="true"></i> Danh sách giải con</a>
        </div>
        <header class="team-list-header-card elo-header">
            <div>
                <h1 class="rolling-series-name"><c:out value="${eloMain.name}"/></h1>
                <p class="text-muted">Giải chính · Hệ số Elo <fmt:formatNumber value="${eloMain.importance}" maxFractionDigits="3"/> · ${eloMain.status == 'DRAFT' ? 'Nháp' : (eloMain.status == 'COMPLETED' ? 'Đã kết thúc' : 'Đang diễn ra')}</p>
            </div>
            <c:if test="${eloMain.status != 'DRAFT'}">
                <c:url var="mainPlay" value="/my-tournaments"><c:param name="action" value="matches"/><c:param name="id" value="${eloMain.id}"/></c:url>
                <c:if test="${eloMain.needsGroups}">
                    <c:url var="mainPlay" value="/common/manage-group.jsp"><c:param name="id" value="${eloMain.id}"/><c:param name="seriesId" value="${eloSeries.id}"/><c:param name="format" value="${eloMain.groupFormat}"/></c:url>
                </c:if>
                <a class="btn btn-mint" href="<c:out value='${mainPlay}'/>">${eloMain.needsGroups ? 'Chia bảng' : 'Xem lịch đấu'}</a>
            </c:if>
        </header>
        <c:if test="${not empty eloError}"><p class="elo-error" role="alert"><c:out value="${eloError}"/></p></c:if>
        <c:choose>
            <c:when test="${not empty eloQualifierGroup}">
                <div class="form-container-box">
                    <h2 class="form-header-title">Tạo vòng loại · <c:out value="${eloQualifierGroup.name}"/></h2>
                    <form id="eloQualifierForm" method="post" action="<c:out value='${mainUrl}'/>">
                        <input type="hidden" name="action" value="createQualifier">
                        <input type="hidden" name="group" value="${eloQualifierGroup.id}">
                        <div class="form-group"><label class="form-label" for="qualifierName">Tên vòng loại</label>
                            <input class="form-control" id="qualifierName" name="name" required maxlength="255" value="<c:out value='${param.name}'/>">
                        </div>
                        <div class="form-group"><label class="form-label" for="qualifierImportance">Hệ số Elo (I)</label>
                            <input class="form-control" id="qualifierImportance" name="importance" inputmode="decimal" maxlength="10" required value="<c:out value='${param.importance}'/>">
                        </div>
                        <div class="form-group"><label class="form-label" for="qualifierSeats">Số suất vào giải chính</label>
                            <input class="form-control" id="qualifierSeats" type="number" min="1" name="seats" required value="<c:out value='${param.seats}'/>">
                        </div>
                        <div class="form-group"><label class="form-label" for="firstFormat">Thể thức giai đoạn đầu</label>
                            <select id="firstFormat" name="firstFormat" class="form-control">
                                <option value="SINGLE_ELIMINATION" ${param.firstFormat == 'SINGLE_ELIMINATION' ? 'selected' : ''}>Single Elimination</option>
                                <option value="DOUBLE_ELIMINATION" ${param.firstFormat == 'DOUBLE_ELIMINATION' ? 'selected' : ''}>Double Elimination</option>
                                <option value="ROUND_ROBIN" ${param.firstFormat == 'ROUND_ROBIN' ? 'selected' : ''}>Round Robin</option>
                                <option value="GROUP_STAGE" ${empty param.firstFormat or param.firstFormat == 'GROUP_STAGE' ? 'selected' : ''}>Group Stage</option><option value="GSL" ${param.firstFormat == 'GSL' ? 'selected' : ''}>GSL</option>
                                <option value="SWISS_LITE" ${param.firstFormat == 'SWISS_LITE' ? 'selected' : ''}>Swiss</option>
                            </select>
                        </div>
                        <div class="form-group"><label class="form-label" for="qualifierFinal">Giai đoạn 2</label>
                            <select id="qualifierFinal" name="finalFormat" class="form-control">
                                <option value="">Một giai đoạn</option>
                                <option value="SINGLE_ELIMINATION" ${param.finalFormat == 'SINGLE_ELIMINATION' ? 'selected' : ''}>Single Elimination</option>
                                <option value="DOUBLE_ELIMINATION" ${param.finalFormat == 'DOUBLE_ELIMINATION' ? 'selected' : ''}>Double Elimination</option>
                                <option value="ROUND_ROBIN" ${param.finalFormat == 'ROUND_ROBIN' ? 'selected' : ''}>Round Robin</option>
                                <option value="GROUP_STAGE" ${param.finalFormat == 'GROUP_STAGE' ? 'selected' : ''}>Group Stage</option>
                                <option value="GSL" ${param.finalFormat == 'GSL' ? 'selected' : ''}>GSL</option>
                                <option value="SWISS_LITE" ${param.finalFormat == 'SWISS_LITE' ? 'selected' : ''}>Swiss</option>
                            </select>
                        </div>
                        <div class="form-group" id="qualifierCutField" ${empty param.finalFormat ? 'hidden' : ''}>
                            <label class="form-label" for="qualifierCut">Số đội vào giai đoạn 2</label>
                            <input class="form-control" id="qualifierCut" type="number" name="stageCut" min="2" value="<c:out value='${param.stageCut}'/>" ${empty param.finalFormat ? 'disabled' : 'required'}>
                        </div>
                        <fieldset class="elo-event-fields">
                            <legend class="form-label">Đội tham dự</legend>
                            <c:if test="${not empty eloQualifierTeams}"><label><input type="checkbox" id="eloAllQualifierTeams"> Chọn tất cả</label></c:if>
                            <div class="elo-event-options">
                                <c:forEach var="team" items="${eloQualifierTeams}">
                                    <label><input type="checkbox" name="partnerId" value="<c:out value='${team.id}'/>" ${selectedQualifierPartners.contains(team.id) ? 'checked' : ''}> <span><c:out value="${team.name}"/></span></label>
                                </c:forEach>
                                <c:if test="${empty eloQualifierTeams}"><p>Nhóm này chưa có đội.</p></c:if>
                            </div>
                        </fieldset>
                        <div class="elo-event-actions">
                            <a class="btn" href="<c:out value='${mainUrl}'/>">Hủy</a>
                            <button class="btn btn-mint" type="submit" ${eloQualifierTeams.size() < 2 ? 'disabled' : ''}>Tạo vòng loại</button>
                        </div>
                    </form>
                </div>
            </c:when>
            <c:otherwise>
                <section class="team-list-card" aria-label="Vòng loại">
                    <table class="team-list-table">
                        <thead><tr><th scope="col">Nhóm</th><th scope="col">Vòng loại</th><th scope="col">Số suất</th><th scope="col">Trạng thái</th><th scope="col">Thao tác</th></tr></thead>
                        <tbody>
                            <c:forEach var="group" items="${eloMain.groups}">
                                <tr>
                                    <td><c:out value="${group.name}"/></td><td><c:out value="${empty group.qualifierName ? '—' : group.qualifierName}"/></td>
                                    <td>${group.seats > 0 ? group.seats : '—'}</td>
                                    <td>${group.closed ? 'Giải đã kết thúc' : (empty group.qualifierId ? 'Chưa tạo' : 'Chưa chốt')}</td>
                                    <td>
                                        <c:choose>
                                            <c:when test="${empty group.qualifierId and eloMain.status == 'DRAFT'}">
                                                <a class="btn" href="<c:out value='${mainUrl}'/>&amp;action=createQualifier&amp;group=${group.id}">Tạo vòng loại</a>
                                            </c:when>
                                            <c:when test="${not empty group.qualifierId}">
                                                <c:url var="play" value="/my-tournaments"><c:param name="action" value="matches"/><c:param name="id" value="${group.qualifierId}"/></c:url>
                                                <c:if test="${group.needsGroups}">
                                                    <c:url var="play" value="/common/manage-group.jsp"><c:param name="id" value="${group.qualifierId}"/><c:param name="stage" value="${group.stage}"/><c:param name="seriesId" value="${eloSeries.id}"/><c:param name="format" value="${group.format}"/></c:url>
                                                </c:if>
                                                <a class="btn" href="<c:out value='${play}'/>">${group.needsGroups ? 'Chia bảng' : 'Xem vòng loại'}</a>
                                                <c:if test="${not group.closed}">
                                                    <form class="elo-qualifier-inline" method="post" action="<c:out value='${mainUrl}'/>" data-close-qualifier>
                                                        <input type="hidden" name="action" value="closeQualifier">
                                                        <input type="hidden" name="qualifierId" value="<c:out value='${group.qualifierId}'/>">
                                                        <button class="btn" type="submit">Chốt vòng loại</button>
                                                    </form>
                                                </c:if>
                                            </c:when>
                                        </c:choose>
                                    </td>
                                </tr>
                            </c:forEach>
                        </tbody>
                    </table>
                </section>
                <section class="elo-main-seats" aria-labelledby="eloSeatsHeading">
                    <h2 id="eloSeatsHeading">Đội giành vé (${eloMain.seats.size()})</h2>
                    <c:choose>
                        <c:when test="${empty eloMain.seats}"><p class="text-muted">Chưa có suất được chốt.</p></c:when>
                        <c:otherwise>
                            <div class="team-list-card"><table class="team-list-table">
                                <thead><tr><th scope="col">STT</th><th scope="col">Tên đội</th><th scope="col">Nhóm</th></tr></thead>
                                <tbody><c:forEach var="seat" items="${eloMain.seats}" varStatus="row">
                                    <tr><td>${row.count}</td><td><c:out value="${seat.name}"/></td><td><c:out value="${seat.group}"/></td></tr>
                                </c:forEach></tbody>
                            </table></div>
                        </c:otherwise>
                    </c:choose>
                </section>
                <c:if test="${eloMain.status == 'DRAFT'}">
                    <c:choose>
                        <c:when test="${eloMain.ready}">
                            <a class="btn btn-mint" href="<c:out value='${mainUrl}'/>&amp;action=setup">Thiết lập giải chính</a>
                        </c:when>
                        <c:otherwise><p class="text-muted">Cần đủ đội từ các vòng loại đã chốt.</p></c:otherwise>
                    </c:choose>
                </c:if>
            </c:otherwise>
        </c:choose>
    </c:otherwise>
    </c:choose>
    </main>
</div>
</body>
</html>
