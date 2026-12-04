<%@page contentType="text/html" pageEncoding="UTF-8"%>
<%@page import="model.Series"%>
<%@taglib prefix="c" uri="http://java.sun.com/jsp/jstl/core"%>
<%
    Series seriesObj = (Series) request.getAttribute("series");
    String seriesIdParam = request.getParameter("seriesId");
    if (seriesIdParam == null || seriesIdParam.trim().isEmpty()) {
        seriesIdParam = (seriesObj != null && seriesObj.getId() != null) ? seriesObj.getId() : "";
    }
%>
<c:choose>
    <c:when test="${not empty eloSeries}">
        <c:url var="addTeamAction" value="/elo/teams">
            <c:param name="id" value="${eloSeries.id}"/>
        </c:url>
    </c:when>
    <c:when test="${not empty leagueSeries}">
        <c:url var="addTeamAction" value="/league/season/teams">
            <c:param name="id" value="${leagueSeries.id}" />
        </c:url>
    </c:when>
    <c:otherwise><c:url var="addTeamAction" value="/rolling/team-list" /></c:otherwise>
</c:choose>

<link rel="stylesheet" href="${pageContext.request.contextPath}/css/add-team-popup.css?v=3">

<!-- REUSABLE POPUP COMPONENT: THÊM ĐỘI BÓNG HÀNG LOẠT (BULK ADD TEAMS) -->
<div id="modalAddTeamPopup" class="add-team-modal-overlay" style="display: ${not empty eloError ? 'flex' : 'none'};">
    <div class="add-team-modal-card">
        <div class="add-team-modal-header">
            <h3 class="add-team-modal-title">
                <i class="fa-solid fa-user-plus text-mint" aria-hidden="true"></i> ${empty leagueSeries ? 'Đăng Ký Đội Bóng Partner' : 'Thêm đội tham gia'}
            </h3>
            <button type="button" class="add-team-modal-close" aria-label="Đóng" onclick="closeAddTeamPopup()">&times;</button>
        </div>

        <form method="POST" action="<c:out value='${addTeamAction}' />">
            <c:if test="${empty eloSeries}">
            <input type="hidden" name="action" value="${empty leagueSeries ? 'bulkAddPartners' : 'add'}">
            <c:if test="${empty leagueSeries}">
                <input type="hidden" name="seriesId" value="<%= seriesIdParam %>">
            </c:if>

            </c:if>

            <div data-ui-style="add-team-popup-jsp-001">
                <label for="bulkAddTeamNames" data-ui-style="add-team-popup-jsp-002" style="display: block;">
                    ${empty leagueSeries ? 'Danh Sách Tên Đội Bóng (Mỗi đội 1 dòng)' : 'Tên đội (mỗi đội một dòng)'} <span data-ui-style="add-team-popup-jsp-003">*</span>
                </label>
                <textarea id="bulkAddTeamNames" name="bulkTeamNames" required class="add-team-textarea" ${not empty eloError ? 'autofocus' : ''} placeholder="Nhập hoặc dán danh sách tên các đội bóng tại đây...&#10;Ví dụ:&#10;Saigon Heat&#10;Thang Long Warriors&#10;Hanoi Buffaloes&#10;Danang Dragons"><c:if test="${not empty eloSeries}"><c:out value="${param.bulkTeamNames}"/></c:if></textarea>
                <c:if test="${empty leagueSeries and empty eloSeries}">
                <p data-ui-style="add-team-popup-jsp-004">
                    <i class="fa-solid fa-info-circle text-mint"></i> Mã Partner ID sẽ được tự động sinh ngẫu nhiên và điểm khởi đầu mặc định là 0.
                </p>
                </c:if>
            </div>

            <c:if test="${not empty eloSeries}">
                <div class="add-team-group-field">
                    <label for="eloAddTeamGroup">Nhóm</label>
                    <select id="eloAddTeamGroup" class="form-control" name="selectedGroup" data-add-team-group-select>
                        <option value="0">Chưa phân nhóm</option>
                        <c:forEach var="group" items="${eloGroups}">
                            <option value="${group.id}" ${eloGroupId == group.id ? 'selected' : ''}><c:out value="${group.name}"/></option>
                        </c:forEach>
                        <option value="new" ${param.selectedGroup == 'new' ? 'selected' : ''}>Tạo nhóm mới</option>
                    </select>
                    <div data-add-team-new-group ${param.selectedGroup == 'new' ? '' : 'hidden'}>
                        <label for="eloNewTeamGroup">Tên nhóm mới</label>
                        <input id="eloNewTeamGroup" class="form-control" name="newGroupName" maxlength="100"
                               value="<c:out value='${param.newGroupName}'/>" ${param.selectedGroup == 'new' ? 'required' : 'disabled'}>
                    </div>
                </div>
                <c:if test="${not empty eloError}"><p class="add-team-error" role="alert"><c:out value="${eloError}"/></p></c:if>
            </c:if>

            <!-- MODAL FOOTER BUTTONS -->
            <div data-ui-style="add-team-popup-jsp-005">
                <button type="button" class="btn" onclick="closeAddTeamPopup()" data-ui-style="add-team-popup-jsp-006">
                    Hủy Bỏ
                </button>
                <button type="submit" class="btn btn-mint" data-ui-style="add-team-popup-jsp-007">
                    <i class="fa-solid fa-check-circle" aria-hidden="true"></i> ${empty leagueSeries ? 'Xác Nhận Đăng Ký' : 'Thêm đội'}
                </button>
            </div>
        </form>
    </div>
</div>

<script src="${pageContext.request.contextPath}/js/add-team-popup.js?v=2"></script>
