<%@page contentType="text/html" pageEncoding="UTF-8"%>
<%@taglib prefix="c" uri="http://java.sun.com/jsp/jstl/core"%>
<%@taglib prefix="fmt" uri="http://java.sun.com/jsp/jstl/fmt"%>
<%@taglib prefix="tourma" tagdir="/WEB-INF/tags"%>
<!DOCTYPE html>
<html lang="vi" data-theme="light">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <tourma:page-title label="Danh sách giải con" contextName="${eloSeries.name}"/>
    <script src="${pageContext.request.contextPath}/js/theme.js?v=20261125"></script>
    <link rel="stylesheet" href="${pageContext.request.contextPath}/css/design-tokens.css?v=20261125">
    <link rel="stylesheet" href="${pageContext.request.contextPath}/css/ui-base.css?v=18">
    <link rel="stylesheet" href="${pageContext.request.contextPath}/css/workspace.css?v=21">
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.4.0/css/all.min.css">
    <link rel="stylesheet" href="${pageContext.request.contextPath}/css/tournament-workspace.css?v=18">
    <link rel="stylesheet" href="${pageContext.request.contextPath}/css/elo-series.css?v=9">

</head>
<body class="ui-page workspace-page tournament-workspace series-page  elo-page">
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
        <header class="team-list-header-card elo-header">
            <h1 class="rolling-series-name">Danh sách giải con</h1>
            <c:if test="${eloSeries.status == 'ACTIVE'}">
                <a class="btn btn-mint" href="<c:out value='${createEvent}'/>"><i class="fa-solid fa-plus" aria-hidden="true"></i> Tạo giải</a>
            </c:if>
        </header>
        <section class="team-list-card" aria-label="Danh sách giải con">
            <fmt:setLocale value="vi_VN"/>
            <table class="team-list-table elo-event-table">
                <thead><tr><th scope="col">STT</th><th scope="col">Tên giải</th><th scope="col">Loại giải</th><th scope="col">Nhóm</th><th scope="col">Hệ số Elo</th><th scope="col">Số đội</th><th scope="col">Trạng thái</th></tr></thead>
                <tbody>
                    <c:forEach var="event" items="${eloTournaments}">
                        <tr id="elo-event-${event.index}">
                            <td>${event.index}</td>
                            <td>
                                <c:choose>
                                    <c:when test="${event.eventType == 'MAIN' and not empty event.importance or not empty event.mainId}">
                                        <c:url var="mainEventUrl" value="/elo/main">
                                            <c:param name="id" value="${eloSeries.id}"/>
                                            <c:param name="mainId" value="${empty event.mainId ? event.id : event.mainId}"/>
                                        </c:url>
                                        <c:choose>
                                            <c:when test="${empty event.mainId}"><a href="<c:out value='${mainEventUrl}'/>"><c:out value="${event.name}"/></a></c:when>
                                            <c:otherwise><c:out value="${event.name}"/><br><a class="text-muted" href="<c:out value='${mainEventUrl}'/>"><c:out value="${event.mainName}"/></a></c:otherwise>
                                        </c:choose>
                                    </c:when>
                                    <c:otherwise><c:out value="${event.name}"/></c:otherwise>
                                </c:choose>
                            </td>
                            <td>${event.eventType == 'MAIN' ? 'Giải chính' : (event.eventType == 'QUALIFIER' ? 'Vòng loại' : (empty event.importance ? '—' : 'Giải nội bộ'))}</td>
                            <td><c:out value="${empty event.groups ? '—' : event.groups}"/></td>
                            <td><c:choose><c:when test="${empty event.importance}">—</c:when><c:otherwise><fmt:formatNumber value="${event.importance}" maxFractionDigits="3"/></c:otherwise></c:choose></td>
                            <td>${event.teamCount}</td>
                            <td>${event.status == 'COMPLETED' ? 'Đã kết thúc' : (event.status == 'ONGOING' ? 'Đang diễn ra' : 'Nháp')}</td>
                        </tr>
                    </c:forEach>
                    <c:if test="${empty eloTournaments}"><tr><td colspan="7">Chưa có giải con.</td></tr></c:if>
                </tbody>
            </table>
        </section>
    </main>
</div>
</body>
</html>
