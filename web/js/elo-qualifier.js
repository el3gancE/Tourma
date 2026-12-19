(() => {
    const mainSetup = document.getElementById('eloMainSetupForm');
    if (mainSetup) {
        const editor = document.getElementById('configureFormatForm');
        const fields = ['tournamentType', 'format', 'stage1Format', 'stage2Format', 'advancingSeatsCount', 'multiConfig'];
        mainSetup.addEventListener('submit', event => {
            const count = Number(mainSetup.dataset.teamCount);
            const first = editor.querySelector('#selectedTournamentType').value === 'MULTI_STAGE'
                ? editor.querySelector('#stage1Format').value : editor.querySelector('#selectedFormat').value;
            if ((first === 'SWISS_LITE' && count !== 16) || (first === 'ROUND_ROBIN' && count > 24)) {
                event.preventDefault();
                window.alert(first === 'SWISS_LITE' ? 'Swiss cần đúng 16 đội.' : 'Round Robin tối đa 24 đội.');
                return;
            }
            if (!window.validateAndSubmitFormat(event)) {
                event.preventDefault();
                return;
            }
            fields.forEach(name => {
                let input = mainSetup.elements.namedItem(name);
                if (!input) {
                    input = document.createElement('input');
                    input.type = 'hidden';
                    input.name = name;
                    mainSetup.appendChild(input);
                }
                input.value = editor.querySelector('input[name="' + name + '"]').value;
            });
        });
        window.submitStandaloneSetup = () => mainSetup.requestSubmit();
    }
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
