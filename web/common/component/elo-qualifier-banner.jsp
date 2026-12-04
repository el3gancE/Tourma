<%@page contentType="text/html" pageEncoding="UTF-8"%>
<%@taglib prefix="c" uri="http://java.sun.com/jsp/jstl/core"%>
<%@page import="dao.TournamentDAO,dao.EloTournamentDAO,model.Tournament"%>
<%
    String eloSeriesId = request.getParameter("eloSeriesId");
    String eloMainId = request.getParameter("eloMainId");
    boolean eloClosed = "true".equals(request.getParameter("eloQualifierClosed"));
    String qualifierId = request.getParameter("eloQualifierTournament");
    if (qualifierId != null && !qualifierId.isBlank()) {
        Tournament event = new TournamentDAO().getTournamentById(qualifierId);
        if (event != null && "QUALIFIER".equals(event.getSeriesEventType())
                && (!"MULTI_STAGE".equals(event.getTournamentType()) || "2".equals(request.getParameter("stage")))) {
            eloMainId = new EloTournamentDAO().qualifierMainId(qualifierId);
            eloSeriesId = event.getSeriesId();
            eloClosed = "COMPLETED".equals(event.getStatus());
        }
    }
    pageContext.setAttribute("eloSeriesId", eloSeriesId);
    pageContext.setAttribute("eloMainId", eloMainId);
    pageContext.setAttribute("eloClosed", eloClosed);
%>
<c:if test="${not empty eloMainId}">
<c:url var="qualifierHub" value="/elo/main">
    <c:param name="id" value="${eloSeriesId}"/>
    <c:param name="mainId" value="${eloMainId}"/>
</c:url>
<link rel="stylesheet" href="${pageContext.request.contextPath}/css/final-stage-popup.css">
<section class="final-stage-popup-banner" id="eloQualifierBanner" aria-label="Vòng loại">
    <span>${eloClosed ? 'Giải đã kết thúc' : 'Kết quả vòng loại'}</span>
    <span class="final-stage-popup-actions">
        <a class="btn" href="<c:out value='${qualifierHub}'/>">${eloClosed ? 'Giải chính' : 'Chốt tại giải chính'}</a>
    </span>
</section>

</c:if>
