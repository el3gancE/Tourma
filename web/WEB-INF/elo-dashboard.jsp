<%@page contentType="text/html" pageEncoding="UTF-8"%>
<%@taglib prefix="c" uri="http://java.sun.com/jsp/jstl/core"%>
<%@taglib prefix="fmt" uri="http://java.sun.com/jsp/jstl/fmt"%>
<%@taglib prefix="tourma" tagdir="/WEB-INF/tags"%>
<!DOCTYPE html>
<html lang="vi" data-theme="light">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <tourma:page-title label="Bảng Elo" contextName="${eloSeries.name}" />
    <script src="${pageContext.request.contextPath}/js/theme.js?v=20261125"></script>
    <link rel="stylesheet" href="${pageContext.request.contextPath}/css/design-tokens.css?v=20261125">
    <link rel="stylesheet" href="${pageContext.request.contextPath}/css/ui-base.css?v=18">
    <link rel="stylesheet" href="${pageContext.request.contextPath}/css/workspace.css?v=18">
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.4.0/css/all.min.css">
    <link rel="stylesheet" href="${pageContext.request.contextPath}/css/tournament-workspace.css?v=18">
    <link rel="stylesheet" href="${pageContext.request.contextPath}/css/sidebar.css?v=20261031-tabs">
    <link rel="stylesheet" href="${pageContext.request.contextPath}/css/rolling/rolling-standings.css?v=20261117-v13">
    <link rel="stylesheet" href="${pageContext.request.contextPath}/css/elo-series.css?v=8">
    <script defer src="${pageContext.request.contextPath}/js/elo-live-standings.js"></script>
</head>
<body class="ui-page workspace-page tournament-workspace series-standings-page elo-page">
<jsp:include page="/common/component/header.jsp"><jsp:param name="active" value="my-series"/><jsp:param name="themeToggle" value="true"/></jsp:include>
<c:url var="dashboard" value="/elo/dashboard"><c:param name="id" value="${eloSeries.id}"/></c:url>
<c:url var="addTeams" value="/elo/teams"><c:param name="id" value="${eloSeries.id}"/><c:if test="${eloGroupId > 0}"><c:param name="group" value="${eloGroupId}"/></c:if></c:url>
<c:url var="eloLiveUrl" value="/elo/dashboard">
    <c:param name="id" value="${eloSeries.id}"/>
    <c:param name="group" value="${eloGroupId}"/>
    <c:param name="view" value="live"/>
</c:url>
<div class="tournament-shell">
    <details class="tournament-navigation" open>
        <summary>Điều hướng chuỗi giải</summary>
        <jsp:include page="/common/component/sidebar.jsp">
            <jsp:param name="seriesId" value="${eloSeries.id}"/>
        </jsp:include>
    </details>
        <main class="series-standings-main">
            <section class="team-list-card" aria-labelledby="standingsTableTitle">
                <div class="series-standings-toolbar">
                    <div>
                        <h1 id="standingsTableTitle">Bảng xếp hạng</h1>
                        <p class="series-standings-description"><c:out value="${eloSeries.name}"/> · ${eloTeamCount} đội</p>
                    </div>
                    <div class="series-standings-filters">
                        <c:if test="${not empty eloGroups}">
                            <form class="elo-filter" method="get" action="${pageContext.request.contextPath}/elo/dashboard">
                                <input type="hidden" name="id" value="<c:out value='${eloSeries.id}'/>">
                                <label for="elo-group-filter">Nhóm</label>
                                <select id="elo-group-filter" class="form-control" name="group">
                                    <option value="0">Tất cả</option>
                                    <c:forEach var="group" items="${eloGroups}">
                                        <option value="${group.id}" ${eloGroupId == group.id ? 'selected' : ''}><c:out value="${group.name}"/></option>
                                    </c:forEach>
                                </select>
                                <button type="submit" class="btn">Lọc</button>
                            </form>
                        </c:if>
                        <a class="btn btn-mint" href="<c:out value='${addTeams}'/>"><i class="fa-solid fa-users" aria-hidden="true"></i> Danh sách đội Partner</a>
                    </div>
                </div>
                <table class="team-list-table" data-elo-live-url="<c:out value='${eloLiveUrl}'/>">
                    <thead><tr><th scope="col">Hạng</th><th scope="col">Tên đội</th><th scope="col">Nhóm</th><th scope="col">Elo</th></tr></thead>
                    <jsp:include page="/WEB-INF/elo-ranking-rows.jsp"/>
                </table>
            </section>
            <c:if test="${eloSeries.status == 'ACTIVE'}">
                <details class="elo-group-tools" ${not empty eloError ? 'open' : ''}>
                    <summary>Quản lý nhóm</summary>
                    <form class="elo-group-form" method="post" action="<c:out value='${dashboard}'/>">
                        <label for="elo-group-name">Tên nhóm mới</label>
                        <input id="elo-group-name" class="form-control" name="groupName" required maxlength="100" value="<c:out value='${param.groupName}'/>">
                        <button class="btn" type="submit">Tạo nhóm</button>
                    </form>
                    <c:if test="${not empty eloError}"><p class="elo-error" role="alert"><c:out value="${eloError}"/></p></c:if>
                </details>
            </c:if>
        </main>
    </div>
</body>
</html>