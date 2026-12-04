<%@page contentType="text/html" pageEncoding="UTF-8"%>
<%@taglib prefix="c" uri="http://java.sun.com/jsp/jstl/core"%>
<%@taglib prefix="fmt" uri="http://java.sun.com/jsp/jstl/fmt"%>
<%@taglib prefix="tourma" tagdir="/WEB-INF/tags"%>
<!DOCTYPE html>
<html lang="vi" data-theme="light">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <tourma:page-title label="Tạo giải con" contextName="${eloSeries.name}"/>
    <script src="${pageContext.request.contextPath}/js/theme.js?v=20261125"></script>
    <link rel="stylesheet" href="${pageContext.request.contextPath}/css/design-tokens.css?v=20261125">
    <link rel="stylesheet" href="${pageContext.request.contextPath}/css/ui-base.css?v=18">
    <link rel="stylesheet" href="${pageContext.request.contextPath}/css/workspace.css?v=21">
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.4.0/css/all.min.css">
    <link rel="stylesheet" href="${pageContext.request.contextPath}/css/tournament-workspace.css?v=18">
    <link rel="stylesheet" href="${pageContext.request.contextPath}/css/elo-series.css?v=9">
    <link rel="stylesheet" href="${pageContext.request.contextPath}/css/rolling/rolling-create-tournament.css">
    <script defer src="${pageContext.request.contextPath}/js/elo-create-tournament.js?v=2"></script>
</head>
<body class="ui-page workspace-page tournament-workspace series-page series-form-page subtournament-create-page elo-page">
<jsp:include page="/common/component/header.jsp">
    <jsp:param name="active" value="my-series"/><jsp:param name="themeToggle" value="true"/>
</jsp:include>
<c:url var="eventList" value="/elo/tournaments"><c:param name="id" value="${eloSeries.id}"/></c:url>
<c:url var="createEvent" value="/elo/create-tournament"><c:param name="id" value="${eloSeries.id}"/></c:url>
<c:url var="eloDashboard" value="/elo/dashboard"><c:param name="id" value="${eloSeries.id}"/></c:url>
<div class="tournament-shell">
    <details class="tournament-navigation" open>
        <summary>Điều hướng chuỗi giải</summary>
        <jsp:include page="/common/component/sidebar.jsp"><jsp:param name="seriesId" value="${eloSeries.id}"/></jsp:include>
    </details>
    <main class="series-main">
        <div data-ui-style="rolling-create-tournament-jsp-002">
            <a class="text-muted" href="<c:out value='${eventList}'/>"><i class="fa-solid fa-arrow-left" aria-hidden="true"></i> Danh sách giải con</a>
        </div>
        <div class="form-container-box">
            <h1 class="form-header-title"><i class="fa-solid fa-trophy" aria-hidden="true"></i> Tạo giải con · <c:out value="${eloSeries.name}"/></h1>
            <c:if test="${not empty eloError}"><p class="elo-error" role="alert"><c:out value="${eloError}"/></p></c:if>
            <c:choose>
                <c:when test="${eloSeries.status != 'ACTIVE'}"><p>Chuỗi đã đóng.</p></c:when>
                <c:when test="${empty eloGroups}">
                    <p>Tạo nhóm trước để xác định phạm vi đội của giải.</p>
                    <a class="btn btn-mint" href="<c:out value='${eloDashboard}'/>">Quản lý nhóm</a>
                </c:when>
                <c:otherwise>
                    <form method="post" action="<c:out value='${createEvent}'/>" id="eloEventForm">
                        <div class="form-group">
                            <label class="form-label" for="eloEventName">Tên giải</label>
                            <input class="form-control" id="eloEventName" name="name" maxlength="255" value="<c:out value='${param.name}'/>" required>
                        </div>
                        <div class="form-group">
                            <label class="form-label" for="eloEventType">Loại giải</label>
                            <select class="form-control" id="eloEventType" name="eventType">
                                <option value="INTERNAL">Giải nội bộ</option>
                                <option value="MAIN" ${param.eventType == 'MAIN' ? 'selected' : ''}>Giải chính</option>
                            </select>
                        </div>
                        <div class="form-group">
                            <label class="form-label" for="eloImportance">Hệ số Elo (I)</label>
                            <input class="form-control" id="eloImportance" name="importance" inputmode="decimal" maxlength="10" value="<c:out value='${param.importance}'/>" required>
                        </div>
                        <fieldset class="elo-event-fields" id="eloInternal" ${param.eventType == 'MAIN' ? 'hidden disabled' : ''}>
                            <legend class="form-label">Phạm vi giải nội bộ</legend>
                            <div class="form-group">
                                <label class="form-label" for="eloInternalGroup">Nhóm</label>
                                <select class="form-control" id="eloInternalGroup" name="internalGroupId" required>
                                    <option value="">Chọn nhóm</option>
                                    <c:forEach var="group" items="${eloGroups}">
                                        <option value="${group.id}" ${param.internalGroupId == group.id ? 'selected' : ''}><c:out value="${group.name}"/></option>
                                    </c:forEach>
                                </select>
                            </div>
                            <fieldset class="elo-event-fields">
                                <legend class="form-label">Đội tham dự</legend>
                                <div class="elo-event-options"><label><input type="checkbox" id="eloAllTeams" disabled> Chọn tất cả</label></div>
                                <div class="elo-event-options">
                                    <c:forEach var="team" items="${eloTeams}">
                                        <c:if test="${team.groupId > 0}">
                                            <label data-elo-team-group="${team.groupId}" ${param.internalGroupId == team.groupId ? '' : 'hidden'}>
                                                <input type="checkbox" name="partnerId" value="<c:out value='${team.id}'/>"
                                                       ${selectedPartners.contains(team.id) ? 'checked' : ''} ${param.internalGroupId == team.groupId ? '' : 'disabled'}>
                                                <span><c:out value="${team.name}"/></span>
                                            </label>
                                        </c:if>
                                    </c:forEach>
                                    <p id="eloTeamHint">Chọn nhóm để xem đội.</p>
                                </div>
                            </fieldset>
                        </fieldset>
                        <fieldset class="elo-event-fields" id="eloMain" ${param.eventType == 'MAIN' ? '' : 'hidden disabled'}>
                            <legend class="form-label">Nhóm tham dự</legend>
                            <div class="elo-event-options"><label><input type="checkbox" id="eloAllGroups" disabled> Chọn tất cả</label></div>
                            <div class="elo-event-options">
                                <c:forEach var="group" items="${eloGroups}">
                                    <label><input type="checkbox" name="mainGroupId" value="${group.id}"
                                                  ${selectedGroups.contains(group.id.toString()) ? 'checked' : ''}>
                                        <span><c:out value="${group.name}"/></span></label>
                                </c:forEach>
                            </div>
                            <p class="text-muted">Giải chính sẽ nhận đội từ các vòng loại liên kết.</p>
                        </fieldset>
                        <div class="elo-event-actions">
                            <a class="btn" href="<c:out value='${eventList}'/>">Hủy</a>
                            <button class="btn btn-mint" type="submit">Lưu giải nháp</button>
                        </div>
                    </form>
                </c:otherwise>
            </c:choose>
        </div>
    </main>
</div>
</body>
</html>
