(() => {
    const form = document.getElementById('eloEventForm');
    if (!form) return;

    const type = document.getElementById('eloEventType');
    const internal = document.getElementById('eloInternal');
    const main = document.getElementById('eloMain');
    const group = document.getElementById('eloInternalGroup');
    const hint = document.getElementById('eloTeamHint');
    const teams = form.querySelectorAll('[data-elo-team-group]');

    function bindSelectAll(id, options) {
        const toggle = document.getElementById(id);

        function refresh() {
            const available = options.filter(option => !option.disabled);
            const selected = available.filter(option => option.checked).length;
            toggle.disabled = available.length === 0;
            toggle.checked = selected > 0 && selected === available.length;
            toggle.indeterminate = selected > 0 && selected < available.length;
        }

        toggle.addEventListener('change', () => {
            options.forEach(option => {
                if (!option.disabled) option.checked = toggle.checked;
            });
            refresh();
        });
        options.forEach(option => option.addEventListener('change', refresh));
        return refresh;
    }

    const syncTeams = bindSelectAll('eloAllTeams', Array.from(teams, row => row.querySelector('input')));
    const syncGroups = bindSelectAll('eloAllGroups', Array.from(main.querySelectorAll('input[name="mainGroupId"]')));

    function updateForm() {
        const mainEvent = type.value === 'MAIN';
        main.disabled = main.hidden = !mainEvent;
        internal.disabled = internal.hidden = mainEvent;

        let teamCount = 0;
        teams.forEach(row => {
            const available = row.dataset.eloTeamGroup === group.value;
            row.hidden = !available;
            row.querySelector('input').disabled = !available;
            if (available) teamCount++;
        });
        hint.hidden = teamCount > 0;
        hint.textContent = group.value ? 'Nhóm này chưa có đội.' : 'Chọn nhóm để xem đội.';
        syncTeams();
        syncGroups();
    }

    type.addEventListener('change', updateForm);
    group.addEventListener('change', updateForm);
    updateForm();
})();
