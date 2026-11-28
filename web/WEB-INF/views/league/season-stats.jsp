<%@page contentType="text/html" pageEncoding="UTF-8"%>
<%@taglib prefix="tourma" tagdir="/WEB-INF/tags"%>
<%@taglib prefix="c" uri="http://java.sun.com/jsp/jstl/core"%>
<!DOCTYPE html>
<html lang="vi">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <tourma:page-title label="Thông số" contextName="${leagueSeasonDashboard.name}" />
    <link rel="icon" type="image/svg+xml" href="${pageContext.request.contextPath}/images/trophy-gradient-icon.svg">
    <script src="${pageContext.request.contextPath}/js/theme.js?v=20261125"></script>
    <link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Readex+Pro:wght@400;500;600;700&display=swap">
    <link rel="stylesheet" href="https://cdnjs.cloudflare.com/ajax/libs/font-awesome/6.4.0/css/all.min.css">
    <link rel="stylesheet" href="${pageContext.request.contextPath}/css/design-tokens.css?v=20261125">
    <link rel="stylesheet" href="${pageContext.request.contextPath}/css/ui-base.css?v=18">
    <link rel="stylesheet" href="${pageContext.request.contextPath}/css/workspace.css?v=21">
    <link rel="stylesheet" href="${pageContext.request.contextPath}/css/tournament-workspace.css?v=18">
    <link rel="stylesheet" href="${pageContext.request.contextPath}/css/sidebar.css?v=20261031-tabs">
    <link rel="stylesheet" href="${pageContext.request.contextPath}/css/league/league-dashboard.css?v=8">
    <link rel="stylesheet" href="${pageContext.request.contextPath}/css/league/season-stats.css">
</head>
<body class="ui-page workspace-page tournament-workspace league-dashboard-page">
    <jsp:include page="/common/component/header.jsp">
        <jsp:param name="active" value="my-series"/>
        <jsp:param name="themeToggle" value="true"/>
    </jsp:include>

    <div class="tournament-shell">
        <jsp:include page="/WEB-INF/views/league/sidebar.jsp"/>
        <main class="league-dashboard league-stats">
            <header class="league-heading">
                <c:url var="seasonUrl" value="/league/season/dashboard">
                    <c:param name="id" value="${leagueSeries.id}" />
                    <c:param name="seasonId" value="${leagueCurrentSeasonId}" />
                </c:url>
                <a class="league-back" href="<c:out value='${seasonUrl}' />">
                    <i class="fa-solid fa-arrow-left" aria-hidden="true"></i>
                    <c:out value="${leagueSeasonDashboard.name}" />
                </a>
                <h1>Thông số</h1>
            </header>

            <c:if test="${not empty leagueDivisions}">
                <nav class="league-stats-tabs" aria-label="Hạng đấu">
                    <c:forEach var="division" items="${leagueDivisions}">
                        <c:url var="divisionUrl" value="/league/season/stats">
                            <c:param name="id" value="${leagueSeries.id}" />
                            <c:param name="seasonId" value="${leagueCurrentSeasonId}" />
                            <c:param name="division" value="${division.level}" />
                        </c:url>
                        <a aria-current="${division.level == leagueSelectedDivision ? 'page' : 'false'}"
                           href="<c:out value='${divisionUrl}' />">Hạng ${division.level}</a>
                    </c:forEach>
                </nav>
            </c:if>

            <section class="league-season-panel" aria-labelledby="league-form-title">
                <h2 id="league-form-title">Thành tích theo vòng</h2>
                <c:choose>
                    <c:when test="${empty leagueRounds}">
                        <div class="league-season-empty">
                            <p>${empty leagueDivisions ? 'Mùa này chưa có hạng đấu.' : 'Hạng này chưa có lịch thi đấu.'}</p>
                        </div>
                    </c:when>
                    <c:otherwise>
                        <p class="league-stats-legend">W thắng · D hòa · L thua · … chưa có kết quả · — không có trận</p>
                        <div class="league-stats-scroll" role="region" aria-labelledby="league-form-title" tabindex="0">
                            <table class="league-stats-table" aria-labelledby="league-form-title">
                                <thead>
                                    <tr>
                                        <th scope="col">Đội</th>
                                        <c:forEach var="round" items="${leagueRounds}">
                                            <th scope="col">Vòng ${round}</th>
                                        </c:forEach>
                                    </tr>
                                </thead>
                                <tbody>
                                    <c:forEach var="team" items="${leagueTeamForm}">
                                        <tr>
                                            <th scope="row"><c:out value="${team.name}" /></th>
                                            <c:forEach var="round" items="${leagueRounds}">
                                                <c:set var="outcome" value="${team.outcomes[round]}" />
                                                <td>
                                                    <c:choose>
                                                        <c:when test="${empty outcome}"><span aria-label="Không có trận">—</span></c:when>
                                                        <c:when test="${outcome == 'pending'}"><span aria-label="Chưa có kết quả">…</span></c:when>
                                                        <c:otherwise>
                                                            <abbr class="league-stats-result is-${outcome}"
                                                                  title="${outcome == 'W' ? 'Thắng' : (outcome == 'D' ? 'Hòa' : 'Thua')}">${outcome}</abbr>
                                                        </c:otherwise>
                                                    </c:choose>
                                                </td>
                                            </c:forEach>
                                        </tr>
                                    </c:forEach>
                                </tbody>
                            </table>
                        </div>
                    </c:otherwise>
                </c:choose>
            </section>
        </main>
    </div>
</body>
</html>
