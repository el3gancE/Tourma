<%@page contentType="text/html" pageEncoding="UTF-8"%>
<%@taglib prefix="c" uri="http://java.sun.com/jsp/jstl/core"%>
<%@taglib prefix="fmt" uri="http://java.sun.com/jsp/jstl/fmt"%>
<%@taglib prefix="tourma" tagdir="/WEB-INF/tags"%>
<!DOCTYPE html>
<html lang="vi" data-theme="light">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <tourma:page-title label="Danh sách đội Partner" contextName="${eloSeries.name}" />
    <script src="${pageContext.request.contextPath}/js/theme.js?v=20261125"></script>
    <link rel="stylesheet" href="${pageContext.request.contextPath}/css/design-tokens.css?v=20261125">
    <link rel="stylesheet" href="${pageContext.request.contextPath}/css/ui-base.css?v=18">
    <link rel="stylesheet" href="${pageContext.request.contextPath}/css/workspace.css?v=18">
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.4.0/css/all.min.css">
    <link rel="stylesheet" href="${pageContext.request.contextPath}/css/tournament-workspace.css?v=18">
    <link rel="stylesheet" href="${pageContext.request.contextPath}/css/sidebar.css?v=20261031-tabs">
    <link rel="stylesheet" href="${pageContext.request.contextPath}/css/elo-series.css?v=8">
</head>
<body class="ui-page workspace-page tournament-workspace series-page elo-page">
<jsp:include page="/common/component/header.jsp"><jsp:param name="active" value="my-series"/><jsp:param name="themeToggle" value="true"/></jsp:include>
<fmt:setLocale value="vi_VN"/>
<div class="tournament-shell">
    <details class="tournament-navigation" open>
        <summary>Điều hướng chuỗi giải</summary>
        <jsp:include page="/common/component/sidebar.jsp">
            <jsp:param name="seriesId" value="${eloSeries.id}"/>
        </jsp:include>
    </details>
        <main class="series-main elo-content">
            <header class="team-list-header-card elo-header">
                <div>
                    <h1 class="rolling-series-name">Danh sách đội tuyển</h1>
                    <p class="text-muted">${eloTeamCount} đội đăng ký tham gia chuỗi giải <c:out value="${eloSeries.name}"/>.</p>
                </div>
                <c:if test="${eloSeries.status == 'ACTIVE'}">
                    <button type="button" class="btn btn-mint" onclick="openAddTeamPopup()">
                        <i class="fa-solid fa-user-plus" aria-hidden="true"></i> Đăng ký đội
                    </button>
                </c:if>
            </header>
            <section class="team-list-card" aria-label="Danh sách đội Partner">
                <table class="team-list-table">
                    <thead><tr><th scope="col">STT</th><th scope="col">Tên đội</th><th scope="col">Nhóm</th><th scope="col">Elo</th></tr></thead>
                    <tbody>
                        <c:forEach var="team" items="${eloTeams}" varStatus="row">
                            <tr><td>${row.count}</td><td><c:out value="${team.name}"/></td>
                                <td><c:out value="${team.group}"/></td>
                                <td><fmt:formatNumber value="${team.elo}" maxFractionDigits="2"/></td></tr>
                        </c:forEach>
                        <c:if test="${empty eloTeams}"><tr><td colspan="4">Chưa có đội đăng ký.</td></tr></c:if>
                    </tbody>
                </table>
            </section>
            <c:if test="${eloSeries.status == 'ACTIVE'}"><jsp:include page="/common/component/add-team-popup.jsp"/></c:if>
        </main>
</div>
</body>
</html>
