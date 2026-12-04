<%@page contentType="text/html" pageEncoding="UTF-8"%>
<%@taglib prefix="c" uri="http://java.sun.com/jsp/jstl/core"%>
<%@taglib prefix="fmt" uri="http://java.sun.com/jsp/jstl/fmt"%>
<fmt:setLocale value="vi_VN"/>
<tbody>
        <c:forEach var="team" items="${eloTeams}">
            <tr><td><span class="rank-badge">${team.rank}</span></td><td><c:out value="${team.name}"/></td>
                <td><c:out value="${team.group}"/></td>
                <td><strong><fmt:formatNumber value="${team.elo}" maxFractionDigits="2"/></strong></td>
            </tr>
        </c:forEach>
        <c:if test="${empty eloTeams}"><tr><td colspan="4">${eloGroupId == 0 ? 'Chưa có đội trong bảng xếp hạng.' : 'Nhóm này chưa có đội.'}</td></tr></c:if>
    </tbody>
