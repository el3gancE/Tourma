(function () {
    'use strict';

    var dialog = document.getElementById('tourmaH2h');
    if (!dialog) return;
    var firstName = dialog.querySelector('[data-h2h-first]');
    var secondName = dialog.querySelector('[data-h2h-second]');
    var status = dialog.querySelector('[data-h2h-status]');
    var history = dialog.querySelector('[data-h2h-history]');
    var retry = dialog.querySelector('[data-h2h-retry]');
    var results = dialog.querySelector('[data-h2h-results]');
    var firstWins = dialog.querySelector('[data-h2h-first-wins]');
    var secondWins = dialog.querySelector('[data-h2h-second-wins]');
    var total = dialog.querySelector('[data-h2h-total]');
    var draws = dialog.querySelector('[data-h2h-draws]');
    var title = dialog.querySelector('#h2hTitle');
    var pair = dialog.querySelector('.h2h-pair');
    var teamHistory = dialog.querySelector('[data-team-history]');
    var activeRequest;
    var selection;

    function render(result) {
        if (selection.view === 'history') {
            status.textContent = 'Trong giải này';
            var lists = teamHistory.querySelectorAll('ol');
            var headings = teamHistory.querySelectorAll('h3');
            [selection.first, selection.second].forEach(function (team, index) {
                headings[index].textContent = team;
                var name = team.trim().toLowerCase();
                var matches = result.matches.filter(function (match) {
                    return [match.leftName, match.rightName].some(function (opponent) {
                        return opponent.trim().toLowerCase() === name;
                    });
                });
                lists[index].replaceChildren(...matches.map(renderMatch));
                if (!matches.length) {
                    var empty = document.createElement('li');
                    empty.textContent = 'Chưa có trận đã hoàn thành.';
                    lists[index].appendChild(empty);
                }
                lists[index].scrollTop = 0;
            });
            teamHistory.hidden = false;
            return;
        }
        if (!result.matches.length) {
            status.textContent = 'Chưa có trận đối đầu đã hoàn thành trong ' + result.scope + '.';
            return;
        }
        firstWins.textContent = result.firstWins + ' thắng';
        secondWins.textContent = result.secondWins + ' thắng';
        total.textContent = result.matches.length + ' trận';
        draws.textContent = result.draws + ' hòa';
        status.textContent = result.scope === 'Series' ? 'Trong cùng Series' : 'Trong giải này';
        history.replaceChildren(...result.matches.map(renderMatch));
        results.hidden = false;
        history.scrollTop = 0;
    }

    function renderMatch(match) {
        var row = document.createElement('li');
        var details = document.createElement('div');
        details.className = 'h2h-match-details';
        details.textContent = selection.view === 'history' ? '' : match.tournament;
        var round = document.createElement('small');
        round.textContent = match.round;
        details.appendChild(round);
        var matchup = document.createElement('div');
        matchup.className = 'h2h-matchup';
        var left = document.createElement('span');
        left.textContent = match.leftName || selection.first;
        var score = document.createElement('strong');
        var points = document.createElement('span');
        points.textContent = match.firstScore + ' – ' + match.secondScore;
        score.appendChild(points);
        if (match.firstPenalty != null && match.secondPenalty != null) {
            var penalty = document.createElement('small');
            penalty.textContent = match.firstPenalty + '–' + match.secondPenalty + ' pen';
            score.appendChild(penalty);
        }
        var right = document.createElement('span');
        right.textContent = match.rightName || selection.second;
        var winner = match.winnerPosition === 1 ? left : match.winnerPosition === 2 ? right : null;
        if (winner) {
            winner.classList.add('h2h-winner');
            winner.setAttribute('aria-label', winner.textContent + ' thắng');
        }
        matchup.append(left, score, right);
        row.append(details, matchup);
        return row;
    }

    async function load() {
        if (activeRequest) activeRequest.abort();
        var request = new AbortController();
        activeRequest = request;
        history.replaceChildren();
        results.hidden = true;
        teamHistory.hidden = true;
        firstWins.textContent = secondWins.textContent = draws.textContent = '';
        total.textContent = 'vs';
        retry.hidden = true;
        status.textContent = 'Đang tải lịch sử…';
        try {
            var query = new URLSearchParams(selection);
            var response = await fetch(dialog.dataset.endpoint + '?' + query, { signal: request.signal });
            if (!response.ok) throw new Error('H2H unavailable');
            var result = await response.json();
            if (!request.signal.aborted) render(result);
        } catch (error) {
            if (request.signal.aborted) return;
            status.textContent = 'Không tải được lịch sử.';
            retry.hidden = false;
        }
    }

    retry.addEventListener('click', load);
    dialog.addEventListener('close', function () {
        if (!dialog.open && activeRequest) activeRequest.abort();
    });

    window.TourmaH2h = {
        addButton: function (card, first, second, tournamentId, resetMatchId) {
            var id = tournamentId || new URLSearchParams(window.location.search).get('id');
            if (!id || first.trim().toLowerCase() === second.trim().toLowerCase()) return;
            var matchLine = card.querySelector('.bracket-node-header, .match-card-meta');
            if (!matchLine) return;
            matchLine.classList.add('h2h-match-line');
            function historyButton(label, description, view) {
                var button = actionButton(matchLine, label, description, function () {
                    selection = { id: id, first: first, second: second, view: view };
                    pair.hidden = view === 'history';
                    title.textContent = pair.hidden ? 'Lịch sử đấu trong giải' : 'Lịch sử đối đầu';
                    firstName.textContent = first;
                    secondName.textContent = second;
                    dialog.showModal();
                    load();
                });
                button.setAttribute('aria-haspopup', 'dialog');
                if (view === 'history') {
                    var icon = document.createElement('span');
                    icon.className = 'h2h-info-icon';
                    icon.setAttribute('aria-hidden', 'true');
                    icon.textContent = label;
                    button.replaceChildren(icon);
                }
            }
            historyButton('H2H', 'Xem đối đầu: ' + first + ' và ' + second, 'h2h');
            historyButton('i', 'Xem lịch sử đấu trong giải: ' + first + ' và ' + second, 'history');
            var locked = window.TourmaScoreModal.isLocked(id);
            var resetButton = actionButton(matchLine, '↺', 'Reset kết quả trận', async function (button) {
                if (!resetMatchId || window.TourmaScoreModal.isLocked(id)
                        || !window.confirm('Reset kết quả trận ' + first + ' – ' + second
                            + '? Các trận phụ thuộc cũng sẽ được reset nếu có.')) return;
                button.disabled = true;
                button.classList.add('is-saving');
                try {
                    var response = await fetch(dialog.dataset.resetEndpoint, {
                        method: 'POST',
                        body: new URLSearchParams({ action: 'resetFixtureResult', tournamentId: id,
                            matchId: resetMatchId, team1Name: first, team2Name: second })
                    });
                    var result = await response.json();
                    if (!response.ok || result.status !== 'success') {
                        throw new Error(result.message || 'Không reset được kết quả trận.');
                    }
                    replaceMatchResults(result.format, result.matchesData);
                } catch (error) {
                    window.alert(error.message || 'Không reset được kết quả trận.');
                    button.disabled = window.TourmaScoreModal.isLocked(id);
                    button.classList.remove('is-saving');
                }
            });
            resetButton.disabled = locked || !resetMatchId;
            if (locked) resetButton.title = 'Trận đã khóa';
            else if (!resetMatchId) resetButton.title = 'Trận chưa có kết quả để reset';
        }
    };

    function replaceMatchResults(format, matches) {
        var engines = {
            SINGLE_ELIMINATION: window.SingleEliminationEngine,
            MAIN: window.SingleEliminationEngine,
            THIRD_PLACE: window.SingleEliminationEngine,
            DOUBLE_ELIMINATION: window.TourmaDoubleElimination,
            GSL: window.TourmaGSL,
            ROUND_ROBIN: window.TourmaRoundRobin,
            GROUP_STAGE: window.TourmaGroupStage,
            SWISS: window.TourmaSwiss,
            SWISS_LITE: window.TourmaSwiss
        };
        var engine = engines[format];
        if (!engine || !Array.isArray(matches) || !matches.length) {
            throw new Error('Đã reset kết quả nhưng chưa tải được lịch đấu mới.');
        }
        if (engine.replaceMatchResults) {
            engine.replaceMatchResults(matches);
        } else {
            engine.hydrateBracketModel(matches);
            engine.render();
            if (engine === window.TourmaRoundRobin) engine.checkTournamentCompletion();
        }
    }

    function actionButton(line, label, description, handler) {
        var button = document.createElement('button');
        button.type = 'button';
        button.className = 'h2h-button h2h-trigger';
        button.textContent = label;
        button.title = description;
        button.setAttribute('aria-label', description);
        button.addEventListener('click', function (event) {
            event.stopPropagation();
            handler(button);
        });
        line.appendChild(button);
        return button;
    }
})();
