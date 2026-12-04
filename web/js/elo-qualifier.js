(() => {
    const form = document.getElementById('eloQualifierForm');
    if (form) {
        const stage = document.getElementById('qualifierFinal');
        const cut = document.getElementById('qualifierCut');
        const cutField = document.getElementById('qualifierCutField');
        const toggle = document.getElementById('eloAllQualifierTeams');
        const teams = Array.from(form.querySelectorAll('input[name="partnerId"]'));

        function updateStage() {
            const multi = Boolean(stage.value);
            cutField.hidden = cut.disabled = !multi;
            cut.required = multi;
        }
        function updateSelection() {
            if (!toggle) return;
            const selected = teams.filter(team => team.checked).length;
            toggle.checked = selected === teams.length;
            toggle.indeterminate = selected > 0 && selected < teams.length;
        }
        stage.addEventListener('change', updateStage);
        if (toggle) {
            toggle.addEventListener('change', () => {
                teams.forEach(team => { team.checked = toggle.checked; });
                updateSelection();
            });
            teams.forEach(team => team.addEventListener('change', updateSelection));
        }
        updateStage();
        updateSelection();
    }
    document.querySelectorAll('[data-close-qualifier]').forEach(form => {
        form.addEventListener('submit', event => {
            if (!window.confirm('Chốt vòng loại và khóa kết quả?')) event.preventDefault();
        });
    });
})();
