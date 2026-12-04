/**
 * TOURMA - REUSABLE ADD TEAM POPUP SCRIPT
 * Modal open and close handlers for generic team addition across all formats
 */

(function () {
  'use strict';

  window.openAddTeamPopup = function () {
    var modal = document.getElementById('modalAddTeamPopup');
    if (modal) {
      modal.style.display = 'flex';
      var textarea = modal.querySelector('textarea[name="bulkTeamNames"]');
      if (textarea) {
        textarea.value = '';
        setTimeout(function () {
          textarea.focus();
        }, 100);
      }
    }
  };

  window.closeAddTeamPopup = function () {
    var modal = document.getElementById('modalAddTeamPopup');
    if (modal) {
      modal.style.display = 'none';
      var textarea = modal.querySelector('textarea[name="bulkTeamNames"]');
      if (textarea) {
        textarea.value = '';
      }
    }
  };

  document.addEventListener('DOMContentLoaded', function () {
    var modal = document.getElementById('modalAddTeamPopup');
    if (modal) {
      var groupSelect = modal.querySelector('[data-add-team-group-select]');
      var newGroupField = modal.querySelector('[data-add-team-new-group]');
      if (groupSelect && newGroupField) {
        var newGroupName = newGroupField.querySelector('input');
        groupSelect.addEventListener('change', function () {
          var creating = groupSelect.value === 'new';
          newGroupField.hidden = !creating;
          newGroupName.disabled = !creating;
          newGroupName.required = creating;
        });
      }
      modal.addEventListener('click', function (e) {
        if (e.target === modal) {
          window.closeAddTeamPopup();
        }
      });
    }
    document.addEventListener('keydown', function (e) {
      if (e.key === 'Escape') {
        window.closeAddTeamPopup();
      }
    });
  });

})();
