/**
 * TOURMA - Swiss System Stage Engine (swiss-stage.js)
 * Integrates shared TourmaMatchCard, TourmaBracketCard, and TourmaScoreModal modules.
 * Supports 2 View Modes:
 * 1. Bracket View (Sơ Đồ Bracket): Rendered using TourmaBracketCard in Viewport (No SVG lines, Unboxed)
 * 2. List View (Dạng Danh Sách): Rendered using TourmaMatchCard
 * Pre-renders ALL 5 Rounds in advance with TBD placeholders (33 Matches total across all pools)
 */

(function () {
  'use strict';

  var tournamentId = window.swissTournamentId || 'demo';
  var currentViewMode = 'BRACKET'; // 'BRACKET' or 'LIST' (Persisted in localStorage)
  var activeRoundFilter = 'ALL'; // 'ALL', 1, 2, 3, 4, 5
  var isQuickMode = false;
  var teamsList = [];
  var matchesMap = {};
  var roundRandomScores = {};
  var poolRandomScores = {};
  var pendingSwissSave = Promise.resolve();
  var swissSaveFailed = false;

  // Fixed 5-Round Swiss Structure Matrix for 16 Teams (33 Matches total)
  var SWISS_STRUCTURE = [
    { roundIndex: 1, pools: [ { key: '0-0', count: 8 } ] },
    { roundIndex: 2, pools: [ { key: '1-0', count: 4 }, { key: '0-1', count: 4 } ] },
    { roundIndex: 3, pools: [ { key: '2-0', count: 2 }, { key: '1-1', count: 4 }, { key: '0-2', count: 2 } ] },
    { roundIndex: 4, pools: [ { key: '2-1', count: 3 }, { key: '1-2', count: 3 } ] },
    { roundIndex: 5, pools: [ { key: '2-2', count: 3 } ] }
  ];

  // Helper for Record Pool Header Colors (2-0, 2-1 = Green; 0-2, 1-2 = Red; 2-2 = Gold)
  function getPoolColorClass(pKey) {
    if (pKey === '2-0' || pKey === '2-1') return 'swiss-pool-green';
    if (pKey === '0-2' || pKey === '1-2') return 'swiss-pool-red';
    if (pKey === '2-2') return 'swiss-pool-gold';
    return 'swiss-pool-mint';
  }

  // Helper for Match Card Color Classes (2-0, 2-1 = Green Card; 0-2, 1-2 = Red Card; 2-2 = Gold Card)
  function getPoolCardClass(pKey) {
    if (pKey === '2-0' || pKey === '2-1') return 'swiss-card-green';
    if (pKey === '0-2' || pKey === '1-2') return 'swiss-card-red';
    if (pKey === '2-2') return 'swiss-card-gold';
    return 'swiss-card-mint';
  }

  // Helper for Multi-Score Random Generator (Varied scores like 2-1, 3-1, 2-0, 3-2, 1-0)
  function getRandomDecisiveScores(maxScore) {
    var winScore = (maxScore && parseInt(maxScore, 10) > 0) ? parseInt(maxScore, 10) : (Math.floor(Math.random() * 3) + 1);
    var loseScore = (winScore > 0) ? Math.floor(Math.random() * winScore) : 0;
    return { winScore: winScore, loseScore: loseScore };
  }

  // CASCADING RESET HELPER: Revert all future rounds after targetRoundIndex back to TBD!
  function invalidateFutureRounds(targetRoundIndex) {
    Object.keys(matchesMap).forEach(function (k) {
      var m = matchesMap[k];
      if (m && m.roundIndex > targetRoundIndex) {
        m.team1 = { name: 'TBD' };
        m.team2 = { name: 'TBD' };
        m.team1Score = 0;
        m.team2Score = 0;
        m.winnerId = null;
        m.status = 'PENDING';
      }
    });
  }

  // Set Quick Mode state with Persistence to localStorage
  function setQuickMode(state) {
    isQuickMode = !!state;
    window.TourmaQuickMode = isQuickMode;

    try {
      localStorage.setItem("tourma_swiss_quick_mode_" + tournamentId, isQuickMode ? "true" : "false");
    } catch(e) {}

    var btn = document.getElementById('btnSwissQuickMode') || document.getElementById('singleBtnQuickMode');
    var txt = document.getElementById('quickModeText') || (btn ? btn.querySelector('.quick-mode-status-text') : null);
    if (btn) {
      if (isQuickMode) {
        btn.classList.add('active');
        if (txt) txt.innerText = 'ON';
        document.body.classList.add('tourma-quick-mode-active');
      } else {
        btn.classList.remove('active');
        if (txt) txt.innerText = 'OFF';
        document.body.classList.remove('tourma-quick-mode-active');
      }
    }
  }

  // Quick Mode Toggle Button Handler
  window.toggleSwissQuickMode = function () {
    setQuickMode(!isQuickMode);
  };

  // Get custom Quick Mode winning score from pool/round input or saved state (defaults to 1)
  function getQuickModeWinScore(cardNode, rNum, pKey) {
    if (cardNode) {
      var poolBox = cardNode.closest('.swiss-pool-card, .swiss-list-pool-box');
      if (poolBox) {
        var poolInp = poolBox.querySelector('.pool-random-input');
        if (poolInp && poolInp.value && parseInt(poolInp.value, 10) > 0) {
          return parseInt(poolInp.value, 10);
        }
      }
      var roundBox = cardNode.closest('.swiss-bracket-column, .swiss-list-round-card');
      if (roundBox) {
        var roundInp = roundBox.querySelector('.round-random-input');
        if (roundInp && roundInp.value && parseInt(roundInp.value, 10) > 0) {
          return parseInt(roundInp.value, 10);
        }
      }
    }
    if (pKey && poolRandomScores[pKey] && parseInt(poolRandomScores[pKey], 10) > 0) {
      return parseInt(poolRandomScores[pKey], 10);
    }
    if (rNum && roundRandomScores[rNum] && parseInt(roundRandomScores[rNum], 10) > 0) {
      return parseInt(roundRandomScores[rNum], 10);
    }
    return 1;
  }

  // Global Capture-phase Listener for Quick Mode Clicks to PREVENT POPUP
  document.addEventListener('click', function(e) {
    if (!window.TourmaQuickMode && !isQuickMode) return;

    // Do NOT intercept clicks on inputs, buttons, or random controls!
    if (e.target.closest('input, button, select, a, .pool-header-random-controls, .round-header-random-controls, .btn-pool-random, .btn-round-random, .btn-round-reset, .pool-random-input, .round-random-input')) {
      return;
    }

    var cardNode = e.target.closest('.bracket-node-card, .match-card-item, .swiss-card-item');
    if (!cardNode) return;

    var mKey = cardNode.getAttribute('data-match-id') || cardNode.getAttribute('data-match-key');
    if (!mKey && cardNode.onclick) {
      var matches = Object.keys(matchesMap);
      for (var i = 0; i < matches.length; i++) {
        var item = matchesMap[matches[i]];
        if (item && cardNode.innerText && cardNode.innerText.includes(item.team1 ? item.team1.name : '___')) {
          mKey = item.matchKey;
          break;
        }
      }
    }

    if (!mKey || !matchesMap[mKey]) return;

    var m = matchesMap[mKey];
    var t1Name = m.team1 ? (m.team1.name || m.team1) : 'TBD';
    var t2Name = m.team2 ? (m.team2.name || m.team2) : 'TBD';
    if (t1Name === 'TBD' || t2Name === 'TBD' || t1Name === 'BYE' || t2Name === 'BYE') return;

    // PREVENT POPUP MODAL FROM OPENING IN QUICK MODE!
    e.preventDefault();
    e.stopPropagation();
    e.stopImmediatePropagation();

    var isT2 = false;
    var teamRow = e.target.closest('.bracket-team-row, .match-card-team-row, .swiss-card-row, .team-row');
    if (teamRow) {
      var txt = teamRow.innerText || '';
      if (txt.includes(t2Name)) isT2 = true;
    }

    var wScoreVal = getQuickModeWinScore(cardNode, m.roundIndex, m.recordPool);
    var lScoreVal = (wScoreVal > 0) ? Math.floor(Math.random() * wScoreVal) : 0;

    saveSwissMatchResult(m, isT2 ? lScoreVal : wScoreVal, isT2 ? wScoreVal : lScoreVal,
      isT2 ? 'team2' : 'team1');
  }, true);

  // Auto Generate Next Round when all matches in current round are completed!
  function checkAndAutoAdvanceRound() {
    if (!window.TourmaSwissAlgorithm || !teamsList || teamsList.length === 0) return;

    for (var r = 1; r <= 4; r++) {
      var rMatches = [];
      Object.keys(matchesMap).forEach(function(k) {
        var m = matchesMap[k];
        if (m && m.roundIndex === r) rMatches.push(m);
      });
      if (rMatches.length === 0) break;

      var rAllDone = true;
      var rHasValidTeams = true;
      for (var i = 0; i < rMatches.length; i++) {
        var m = rMatches[i];
        var t1Name = m.team1 ? (m.team1.name || m.team1) : 'TBD';
        var t2Name = m.team2 ? (m.team2.name || m.team2) : 'TBD';
        if (t1Name === 'TBD' || t2Name === 'TBD' || t1Name === 'BYE' || t2Name === 'BYE') {
          rHasValidTeams = false;
          rAllDone = false;
          break;
        }
        if (m.status !== 'COMPLETED' && m.status !== 'DONE') {
          rAllDone = false;
          break;
        }
      }

      if (!rHasValidTeams || !rAllDone) {
        // Current round is NOT finished yet -> Do not advance beyond this round!
        break;
      }

      var nextRoundNumber = r + 1;
      var nextRoundMatches = [];
      Object.keys(matchesMap).forEach(function(k) {
        var m = matchesMap[k];
        if (m && m.roundIndex === nextRoundNumber) nextRoundMatches.push(m);
      });

      var nextRoundAlreadyAssigned = false;
      if (nextRoundMatches.length > 0) {
        var assignedCount = 0;
        nextRoundMatches.forEach(function(nm) {
          var t1Name = nm.team1 ? (nm.team1.name || nm.team1) : 'TBD';
          var t2Name = nm.team2 ? (nm.team2.name || nm.team2) : 'TBD';
          if (t1Name !== 'TBD' && t2Name !== 'TBD') assignedCount++;
        });
        if (assignedCount === nextRoundMatches.length) {
          nextRoundAlreadyAssigned = true;
        }
      }

      // If next round is ALREADY populated with valid teams, DO NOT overwrite or shuffle it!
      if (nextRoundAlreadyAssigned) {
        continue;
      }

      var standings = window.TourmaSwissAlgorithm.calculateStandings(teamsList, matchesMap);
      var newMatches = window.TourmaSwissAlgorithm.generateNextRound(standings, matchesMap, nextRoundNumber);
      if (newMatches && newMatches.length > 0) {
        var byPool = {};
        newMatches.forEach(function (nm) {
          var pKey = nm.recordPool || '0-0';
          if (!byPool[pKey]) byPool[pKey] = [];
          byPool[pKey].push(nm);
        });

        Object.keys(byPool).forEach(function (pKey) {
          var poolMatches = byPool[pKey];
          var targetSlots = [];
          Object.keys(matchesMap).forEach(function (k) {
            var existing = matchesMap[k];
            if (existing && existing.roundIndex === nextRoundNumber && 
                (existing.recordPool === pKey || (nextRoundNumber === 1 && pKey === '0-0'))) {
              targetSlots.push(existing);
            }
          });

          for (var pIdx = 0; pIdx < poolMatches.length; pIdx++) {
            var pMatch = poolMatches[pIdx];
            if (pIdx < targetSlots.length) {
              targetSlots[pIdx].team1 = pMatch.team1;
              targetSlots[pIdx].team2 = pMatch.team2;
              targetSlots[pIdx].team1Score = 0;
              targetSlots[pIdx].team2Score = 0;
              targetSlots[pIdx].winnerId = null;
              targetSlots[pIdx].status = 'READY';
            } else {
              matchesMap[pMatch.matchKey] = pMatch;
            }
          }
        });
      }
    }
  }

  // Randomize Matches in Current Maximum Round
  window.randomizeSwissMatches = function () {
    var maxRound = 1;
    Object.keys(matchesMap).forEach(function (k) {
      var m = matchesMap[k];
      if (m && m.roundIndex > maxRound && m.status !== 'PENDING') maxRound = m.roundIndex;
    });
    randomizeRoundMatches(maxRound);
  };

  // Randomize All 5 Rounds Sequentially
  function randomizeAllMatches(maxScore) {
    if (tournamentId !== 'demo') return requestSwissAction('randomAll', null, maxScore);
    var winScoreVal = (maxScore && parseInt(maxScore, 10) > 0) ? parseInt(maxScore, 10) : 0;
    for (var r = 1; r <= 5; r++) {
      randomizeRoundMatches(r, winScoreVal);
      checkAndAutoAdvanceRound();
    }
    saveSwissMatches();
    renderCurrentView();
  }

  // Randomize Matches in Specific Round
  function randomizeRoundMatches(rNum, winScore) {
    var customScore = (winScore && parseInt(winScore, 10) > 0) ? parseInt(winScore, 10) : 0;

    var playableCount = 0;
    Object.keys(matchesMap).forEach(function (k) {
      var m = matchesMap[k];
      if (m && m.roundIndex === rNum) {
        var t1Name = m.team1 ? (m.team1.name || m.team1) : 'TBD';
        var t2Name = m.team2 ? (m.team2.name || m.team2) : 'TBD';
        if (t1Name !== 'TBD' && t2Name !== 'TBD' && t1Name !== 'BYE' && t2Name !== 'BYE') {
          playableCount++;
        }
      }
    });

    if (playableCount === 0) return;

    Object.keys(matchesMap).forEach(function (k) {
      var m = matchesMap[k];
      if (m && m.roundIndex === rNum) {
        var t1Name = m.team1 ? (m.team1.name || m.team1) : 'TBD';
        var t2Name = m.team2 ? (m.team2.name || m.team2) : 'TBD';
        if (t1Name !== 'TBD' && t2Name !== 'TBD' && t1Name !== 'BYE' && t2Name !== 'BYE') {
          var isT1Win = Math.random() < 0.5;
          var wScore, lScore;

          if (customScore > 0) {
            wScore = customScore;
            lScore = Math.floor(Math.random() * customScore);
          } else if (isQuickMode || window.TourmaQuickMode) {
            wScore = 1;
            lScore = 0;
          } else {
            var res = getRandomDecisiveScores();
            wScore = res.winScore;
            lScore = res.loseScore;
          }

          m.team1Score = isT1Win ? wScore : lScore;
          m.team2Score = isT1Win ? lScore : wScore;
          m.winnerId = isT1Win ? 'team1' : 'team2';
          m.status = 'COMPLETED';
        }
      }
    });

    // CASCADING RESET: Invalidate all future rounds beyond rNum!
    invalidateFutureRounds(rNum);

    saveSwissMatches();
    renderCurrentView();
  }

  // Randomize Matches in Specific Record Pool
  function randomizePoolMatches(rNum, poolKey, winScore) {
    var customScore = (winScore && parseInt(winScore, 10) > 0) ? parseInt(winScore, 10) : 0;

    var playableCount = 0;
    Object.keys(matchesMap).forEach(function (k) {
      var m = matchesMap[k];
      if (m && m.roundIndex === rNum && (m.recordPool === poolKey || (!m.recordPool && poolKey === '0-0'))) {
        var t1Name = m.team1 ? (m.team1.name || m.team1) : 'TBD';
        var t2Name = m.team2 ? (m.team2.name || m.team2) : 'TBD';
        if (t1Name !== 'TBD' && t2Name !== 'TBD' && t1Name !== 'BYE' && t2Name !== 'BYE') {
          playableCount++;
        }
      }
    });

    if (playableCount === 0) return;

    Object.keys(matchesMap).forEach(function (k) {
      var m = matchesMap[k];
      if (m && m.roundIndex === rNum && (m.recordPool === poolKey || (!m.recordPool && poolKey === '0-0'))) {
        var t1Name = m.team1 ? (m.team1.name || m.team1) : 'TBD';
        var t2Name = m.team2 ? (m.team2.name || m.team2) : 'TBD';
        if (t1Name !== 'TBD' && t2Name !== 'TBD' && t1Name !== 'BYE' && t2Name !== 'BYE') {
          var isT1Win = Math.random() < 0.5;
          var wScore, lScore;

          if (customScore > 0) {
            wScore = customScore;
            lScore = Math.floor(Math.random() * customScore);
          } else if (isQuickMode || window.TourmaQuickMode) {
            wScore = 1;
            lScore = 0;
          } else {
            var res = getRandomDecisiveScores();
            wScore = res.winScore;
            lScore = res.loseScore;
          }

          m.team1Score = isT1Win ? wScore : lScore;
          m.team2Score = isT1Win ? lScore : wScore;
          m.winnerId = isT1Win ? 'team1' : 'team2';
          m.status = 'COMPLETED';
        }
      }
    });

    // CASCADING RESET: Invalidate all future rounds beyond rNum!
    invalidateFutureRounds(rNum);

    saveSwissMatches();
    renderCurrentView();
  }

  // Reset Matches in Specific Round (CASCADING RESET ALL FUTURE ROUNDS!)
  function resetRoundMatches(rNum) {
    if (tournamentId !== 'demo') return requestSwissAction('resetRound', rNum);
    Object.keys(matchesMap).forEach(function (k) {
      var m = matchesMap[k];
      if (m && m.roundIndex === rNum) {
        var t1Name = m.team1 ? (m.team1.name || m.team1) : 'TBD';
        var t2Name = m.team2 ? (m.team2.name || m.team2) : 'TBD';
        m.team1Score = 0;
        m.team2Score = 0;
        if (t1Name !== 'TBD' && t2Name !== 'TBD') {
          m.status = 'READY';
        } else {
          m.status = 'PENDING';
        }
      }
    });

    // CASCADING RESET: Revert all matches in rounds > rNum back to TBD!
    invalidateFutureRounds(rNum);

    saveSwissMatches();
    renderCurrentView();
  }

  // Initialize Full 5-Round Swiss Matches Structure (33 Matches Total with Unique Round Match Counters)
  function initFullSwissMatchesStructure() {
    matchesMap = {};
    if (!teamsList || teamsList.length === 0) return;

    var globalMatchCount = 1;
    var orderedTeams = teamsList.slice();

    SWISS_STRUCTURE.forEach(function(rStruct) {
      var rNum = rStruct.roundIndex;
      var roundMatchCounter = 1;

      rStruct.pools.forEach(function(pStruct) {
        var pKey = pStruct.key;
        var mCount = pStruct.count;

        for (var i = 1; i <= mCount; i++) {
          var mKey = 'R' + rNum + '_M' + roundMatchCounter;
          var t1 = { name: 'TBD' };
          var t2 = { name: 'TBD' };

          // Round 1 matches get the actual 16 teams initially in deterministic order!
          if (rNum === 1) {
            var idx1 = (roundMatchCounter - 1) * 2;
            var idx2 = idx1 + 1;
            var n1 = (idx1 < orderedTeams.length) ? ((typeof orderedTeams[idx1] === 'object') ? (orderedTeams[idx1].name || orderedTeams[idx1].id) : orderedTeams[idx1]) : 'TBD';
            var n2 = (idx2 < orderedTeams.length) ? ((typeof orderedTeams[idx2] === 'object') ? (orderedTeams[idx2].name || orderedTeams[idx2].id) : orderedTeams[idx2]) : 'BYE';
            t1 = { name: n1 };
            t2 = { name: n2 };
          }

          matchesMap[mKey] = {
            matchKey: mKey,
            roundIndex: rNum,
            matchNumber: globalMatchCount++,
            recordPool: pKey,
            team1: t1,
            team2: t2,
            team1Score: 0,
            team2Score: 0,
            status: (rNum === 1) ? 'READY' : 'PENDING'
          };

          roundMatchCounter++;
        }
      });
    });
  }

  // Validate and Repair Matches Map Structure to guarantee 33 unique matches exist without destroying existing results
  function validateAndRepairMatchesMap() {
    if (tournamentId !== 'demo') return; // Real match slots come from DB hydration.
    if (!matchesMap || typeof matchesMap !== 'object') {
      initFullSwissMatchesStructure();
      return;
    }

    var globalMatchCount = 1;
    var orderedTeams = teamsList ? teamsList.slice() : [];

    SWISS_STRUCTURE.forEach(function(rStruct) {
      var rNum = rStruct.roundIndex;
      var roundMatchCounter = 1;

      rStruct.pools.forEach(function(pStruct) {
        var pKey = pStruct.key;
        var mCount = pStruct.count;

        for (var i = 1; i <= mCount; i++) {
          var mKey = 'R' + rNum + '_M' + roundMatchCounter;
          var existing = matchesMap[mKey];

          if (!existing) {
            var t1 = { name: 'TBD' };
            var t2 = { name: 'TBD' };
            if (rNum === 1) {
              var idx1 = (roundMatchCounter - 1) * 2;
              var idx2 = idx1 + 1;
              var n1 = (idx1 < orderedTeams.length) ? ((typeof orderedTeams[idx1] === 'object') ? (orderedTeams[idx1].name || orderedTeams[idx1].id) : orderedTeams[idx1]) : 'TBD';
              var n2 = (idx2 < orderedTeams.length) ? ((typeof orderedTeams[idx2] === 'object') ? (orderedTeams[idx2].name || orderedTeams[idx2].id) : orderedTeams[idx2]) : 'BYE';
              t1 = { name: n1 };
              t2 = { name: n2 };
            }

            matchesMap[mKey] = {
              matchKey: mKey,
              roundIndex: rNum,
              matchNumber: globalMatchCount,
              recordPool: pKey,
              team1: t1,
              team2: t2,
              team1Score: 0,
              team2Score: 0,
              status: (rNum === 1) ? 'READY' : 'PENDING'
            };
          } else {
            existing.roundIndex = rNum;
            existing.recordPool = pKey;
            existing.matchNumber = globalMatchCount;
            if (rNum === 1 && (!existing.team1 || existing.team1.name === 'TBD' || !existing.team2 || existing.team2.name === 'TBD')) {
              var idx1 = (roundMatchCounter - 1) * 2;
              var idx2 = idx1 + 1;
              var n1 = (idx1 < orderedTeams.length) ? ((typeof orderedTeams[idx1] === 'object') ? (orderedTeams[idx1].name || orderedTeams[idx1].id) : orderedTeams[idx1]) : 'TBD';
              var n2 = (idx2 < orderedTeams.length) ? ((typeof orderedTeams[idx2] === 'object') ? (orderedTeams[idx2].name || orderedTeams[idx2].id) : orderedTeams[idx2]) : 'BYE';
              existing.team1 = { name: n1 };
              existing.team2 = { name: n2 };
              if (existing.status === 'PENDING') existing.status = 'READY';
            }
          }

          globalMatchCount++;
          roundMatchCounter++;
        }
      });
    });
  }

  // Check Swiss Stage Completion and Trigger Multi-Stage Pipeline or Final Popup
  function checkSwissStageCompletion() {
    if (!window.TourmaSwissAlgorithm || !teamsList || teamsList.length === 0) return;
    var standings = window.TourmaSwissAlgorithm.calculateStandings(teamsList, matchesMap);

    var stageParam = new URLSearchParams(window.location.search).get('stage');
    var currentStage = (stageParam === '2' || stageParam === 2) ? 2 : 1;

    if (currentStage === 1) {
      // Multi-Stage Stage 1: always refresh StageEndPopup (show confirm / locked banner)
      if (window.StageEndPopup) {
        window.StageEndPopup.update(
          tournamentId,
          'SWISS',
          matchesMap,
          teamsList,
          null,
          null,
          1
        );
      }
    } else {
      // Stage 2 Swiss or Single Stage Swiss -> Check FinalStagePopup
      if (!document.getElementById('eloQualifierBanner') && window.FinalStagePopup && standings.length > 0) {
        window.FinalStagePopup.checkAndRender(
          tournamentId,
          'SWISS',
          matchesMap,
          teamsList,
          null,
          null
        );
      }
    }
  }

  // Standalone Reset Matches Handler
  window.resetSwissMatches = function () {
    var stageParam = new URLSearchParams(window.location.search).get('stage');
    var currentStage = (stageParam === '2' || stageParam === 2) ? 2 : 1;
    return window.StageEndPopup.resetStage(tournamentId, currentStage, window.swissContextPath || '');
  };

  // Initialize Swiss Engine
  function initSwissEngine() {
    if (!tournamentId || tournamentId === 'demo') {
      var urlParams = new URLSearchParams(window.location.search);
      var queryId = urlParams.get('id');
      if (queryId && queryId.trim().length > 0) {
        tournamentId = queryId.trim();
        window.swissTournamentId = tournamentId;
      }
    }

    var stageParam = new URLSearchParams(window.location.search).get('stage');
    var currentStage = (stageParam === '2' || stageParam === 2) ? 2 : 1;
    var storageKeyTeams = (currentStage === 2) ? ("tourma_stage2_teams_" + tournamentId) : ("tourma_teams_" + tournamentId);
    var storageKeyMatches = (currentStage === 2) ? ("tourma_swiss_matches_stage2_" + tournamentId) : ("tourma_swiss_matches_" + tournamentId);

    // Restore persisted View Mode from localStorage
    try {
      var savedViewMode = localStorage.getItem("tourma_swiss_view_mode_" + tournamentId);
      if (savedViewMode === 'LIST' || savedViewMode === 'BRACKET') {
        currentViewMode = savedViewMode;
      }
    } catch(e) {}

    // Restore persisted Quick Mode state from localStorage
    try {
      var savedQM = localStorage.getItem("tourma_swiss_quick_mode_" + tournamentId);
      if (savedQM === 'true') {
        setQuickMode(true);
      }
    } catch(e) {}

    // 1. Teams Loading: Prioritize serverTeams / DB Teams, fallback to localStorage
    if (window.serverTeams && Array.isArray(window.serverTeams) && window.serverTeams.length > 0) {
      teamsList = window.serverTeams;
    } else {
      try {
        var rawTeams = localStorage.getItem(storageKeyTeams);
        if (rawTeams) {
          var parsedTeams = JSON.parse(rawTeams);
          if (Array.isArray(parsedTeams) && parsedTeams.length > 0) {
            teamsList = parsedTeams;
          }
        }
      } catch(e) {}
    }

    teamsList = teamsList || [];

    // Update team count badge
    var teamCountBadge = document.getElementById('swissTeamCountBadge') || document.getElementById('tournamentTeamCountBadge');
    if (teamCountBadge) {
      teamCountBadge.innerText = teamsList.length + ' Đội';
    }

    // Handle Stage Finish Alert (Stage 2 access check)
    var urlParams = new URLSearchParams(window.location.search);
    var stageParam = urlParams.get('stage');
    var isStage2 = (stageParam === '2' || stageParam === 2);
    if (isStage2) {
      if (window.StageFinishAlert && typeof window.StageFinishAlert.checkAndRender === 'function') {
        if (window.StageFinishAlert.checkAndRender(tournamentId, 2, alertBox || 'swissInvalidTeamAlert')) {
          if (alertBox) {
            alertBox.style.display = 'block';
            alertBox.style.background = 'transparent';
            alertBox.style.border = 'none';
            alertBox.style.boxShadow = 'none';
            alertBox.style.padding = '0';
          }
          if (mainWrapper) mainWrapper.style.display = 'none';
          return;
        }
      }
    }

    // 2. Exact 16 Teams Validation Banner / Empty Alert
    var alertBox = document.getElementById('swissInvalidTeamAlert');
    var mainWrapper = document.getElementById('swissMainContentWrapper');
    if (teamsList.length !== 16) {
      if (teamsList.length === 0 && window.TourmaEmptyTeamAlert && typeof window.TourmaEmptyTeamAlert.checkAndRender === 'function') {
        window.TourmaEmptyTeamAlert.checkAndRender(tournamentId, teamsList, alertBox);
        if (alertBox) {
          alertBox.style.display = 'block';
          alertBox.style.background = 'transparent';
          alertBox.style.border = 'none';
          alertBox.style.boxShadow = 'none';
          alertBox.style.padding = '0';
        }
        if (mainWrapper) mainWrapper.style.display = 'none';
        return;
      }

      if (alertBox && mainWrapper) {
        alertBox.style.display = 'block';
        mainWrapper.style.display = 'none';
        var descEl = document.getElementById('swissInvalidTeamDesc');
        if (descEl) {
          descEl.innerHTML = 'Thể thức Swiss System đòi hỏi bắt buộc phải có <strong>đúng 16 đội bóng</strong> tham gia. Hiện tại giải đấu đang có <strong data-ui-style="swiss-stage-js-001">' + teamsList.length + ' đội</strong>.<br>Vui lòng thêm hoặc điều chỉnh danh sách cho đủ 16 đội để xem lịch thi đấu Swiss.';
        }
      }
      return;
    } else {
      if (alertBox && mainWrapper) {
        alertBox.style.display = 'none';
        mainWrapper.style.display = 'block';
      }
    }

    // Real tournaments load persisted matches; local data is only a demo fallback.
    var loadedMatches = null;

    try {
      var rawLocal = tournamentId === 'demo' ? localStorage.getItem(storageKeyMatches) : null;
      if (rawLocal) {
        var parsed = JSON.parse(rawLocal);
        if (parsed && typeof parsed === 'object' && Object.keys(parsed).length > 0) {
          loadedMatches = parsed;
        }
      }
    } catch (e) {}

    if (!loadedMatches && window.dbSwissMatches && Array.isArray(window.dbSwissMatches) && window.dbSwissMatches.length > 0) {
      loadedMatches = {};
      window.dbSwissMatches.forEach(function(dm) {
        var mk = dm.matchKey || dm.matchId;
        if (mk) {
          loadedMatches[mk] = dm;
        }
      });
    }

    if (loadedMatches && Object.keys(loadedMatches).length > 0) {
      matchesMap = loadedMatches;
      if (tournamentId === 'demo') validateAndRepairMatchesMap();
      else hydrateSwissMatches(Object.keys(loadedMatches).map(function (key) { return loadedMatches[key]; }));
      checkSwissStageCompletion();
    } else {
      initFullSwissMatchesStructure();
      checkSwissStageCompletion();
    }

    // Render initial view mode
    switchSwissViewMode(currentViewMode);
    checkSwissStageCompletion();
  }

  function saveSwissMatches() {
    if (tournamentId === 'demo') return;
    try {
      if (tournamentId === 'demo') checkAndAutoAdvanceRound();
      var stageParam = new URLSearchParams(window.location.search).get('stage');
      var currentStage = (stageParam === '2' || stageParam === 2) ? 2 : 1;
      var storageKey = (currentStage === 2) ? ("tourma_swiss_matches_stage2_" + tournamentId) : ("tourma_swiss_matches_" + tournamentId);
      localStorage.setItem(storageKey, JSON.stringify(matchesMap));
      checkSwissStageCompletion();
      syncSwissMatchesToDB(true);
    } catch (e) {}
  }

  function saveSwissMatchResult(match, score1, score2, winner) {
    if (tournamentId === 'demo') {
      var oldWinner = match.team1Score > match.team2Score ? 'team1' : 'team2';
      if (match.status === 'COMPLETED' && oldWinner !== winner) invalidateFutureRounds(match.roundIndex);
      Object.assign(match, {team1Score: score1, team2Score: score2, winnerId: winner, status: 'COMPLETED'});
      renderCurrentView();
      return;
    }
    var stage = new URLSearchParams(window.location.search).get('stage') === '2' ? 2 : 1;
    var body = new URLSearchParams({ action: 'updateMatch', tournamentId: tournamentId, stage: stage,
      matchId: match.matchKey, score1: score1, score2: score2, winner: winner,
      team1Name: match.team1.name || match.team1, team2Name: match.team2.name || match.team2 });
    pendingSwissSave = pendingSwissSave.catch(function () {}).then(async function () {
      var response = await fetch((window.swissContextPath || '') + '/api/match-update', {method:'POST', body:body});
      var data = await response.json();
      if (!response.ok || data.status !== 'success') throw new Error(data.message || 'Không lưu được kết quả Swiss.');
      swissSaveFailed = false;
      hydrateSwissMatches(data.matchesData);
    }).catch(async function (error) {
      swissSaveFailed = true;
      await reloadPersistedSwissMatches();
      alert(error.message);
    });
  }

  function syncSwissMatchesToDB(isUpdateOnly) {
    if (!tournamentId || !matchesMap) return;
    var list = [];
    Object.keys(matchesMap).forEach(function(k) {
      var m = matchesMap[k];
      if (!m) return;
      var t1Name = m.team1 ? (m.team1.name || m.team1) : 'TBD';
      var t2Name = m.team2 ? (m.team2.name || m.team2) : 'TBD';
      list.push({
        matchKey: m.matchKey || k,
        roundIndex: m.roundIndex || 1,
        matchNumber: m.matchNumber || 1,
        recordPool: m.recordPool || '0-0',
        team1Name: t1Name,
        team1Score: (m.team1Score !== undefined && m.team1Score !== null) ? m.team1Score : 0,
        team2Name: t2Name,
        team2Score: (m.team2Score !== undefined && m.team2Score !== null) ? m.team2Score : 0,
        winnerId: m.winnerId || null,
        status: m.status || 'PENDING'
      });
    });
    if (list.length === 0) return;

    var stageParam = new URLSearchParams(window.location.search).get('stage');
    var currentStage = (stageParam === '2' || stageParam === 2) ? 2 : 1;
    var contextPath = window.swissContextPath || '';
    var url = contextPath + '/common/swiss-stage';

    var params = new URLSearchParams();
    params.append('action', 'batchSync');
    params.append('tournamentId', tournamentId);
    params.append('stage', currentStage);
    params.append('matchesJson', JSON.stringify(list));

    pendingSwissSave = pendingSwissSave.catch(function () {}).then(function () { return fetch(url, {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded; charset=UTF-8' },
      body: params.toString()
    }).then(function (res) { if (!res.ok) throw new Error('HTTP ' + res.status); return res.json(); })
      .then(function (data) {
        if (!data || data.status !== 'success') throw new Error((data && data.message) || 'Không lưu được kết quả Swiss.');
        swissSaveFailed = false;
        hydrateSwissMatches(data.matchesData);
      }).catch(async function (error) {
        swissSaveFailed = true;
        await reloadPersistedSwissMatches();
        alert(error.message);
        throw error;
      }); });
    pendingSwissSave.catch(function () {});
    return pendingSwissSave;
  }

  async function reloadPersistedSwissMatches() {
    try {
      var stage = new URLSearchParams(window.location.search).get('stage') === '2' ? 2 : 1;
      var response = await fetch((window.swissContextPath || '') + '/common/swiss-stage?action=getMatches&tournamentId='
          + encodeURIComponent(tournamentId) + '&stage=' + stage, {method:'POST'});
      var data = await response.json();
      if (response.ok && data.status === 'success') hydrateSwissMatches(data.matchesData);
    } catch (ignored) { }
  }

  function requestSwissAction(action, round, score) {
    var stage = new URLSearchParams(window.location.search).get('stage') === '2' ? 2 : 1;
    var endpoint = action === 'resetRound' ? '/api/tournament-random' : '/common/swiss-stage';
    pendingSwissSave = pendingSwissSave.catch(function () {}).then(function () {
      return fetch((window.swissContextPath || '') + endpoint, {
        method: 'POST', headers: {'Content-Type':'application/x-www-form-urlencoded;charset=UTF-8'},
        body: new URLSearchParams({action:action,tournamentId:tournamentId,stage:stage,
          roundNumber:round || 1,targetScore:score || 3}).toString()
      }).then(function (res) { return res.json(); }).then(function (data) {
        if (!data || data.status !== 'success') throw new Error((data && data.message) || 'Không cập nhật được Swiss.');
        swissSaveFailed = false;
        hydrateSwissMatches(data.matchesData);
      }).catch(async function (error) { swissSaveFailed=true; await reloadPersistedSwissMatches(); alert(error.message); throw error; });
    });
    pendingSwissSave.catch(function () {});
    return pendingSwissSave;
  }

  function hydrateSwissMatches(data) {
    if (!Array.isArray(data)) return;
    initFullSwissMatchesStructure();
    Object.keys(matchesMap).forEach(function (key) {
      if (data.some(function (m) { return m.roundIndex === matchesMap[key].roundIndex; })) delete matchesMap[key];
    });
    data.forEach(function (match) { matchesMap[match.matchKey || match.matchId] = match; });
    renderCurrentView();
    checkSwissStageCompletion();
  }

  function renderCurrentView() {
    if (currentViewMode === 'LIST') renderListView();
    else renderBracketView();
  }

  // View Mode Switcher: BRACKET vs LIST (Persisted to localStorage)
  window.switchSwissViewMode = function (mode) {
    currentViewMode = (mode || 'BRACKET').toUpperCase();
    if (currentViewMode !== 'LIST') currentViewMode = 'BRACKET';

    try {
      localStorage.setItem("tourma_swiss_view_mode_" + tournamentId, currentViewMode);
    } catch(e) {}

    var listView = document.getElementById('swissListView');
    var bracketView = document.getElementById('swissBracketView');

    var btnList = document.getElementById('btnSwissViewList') || document.getElementById('btnViewList');
    var btnBracket = document.getElementById('btnSwissViewBracket') || document.getElementById('btnViewBracket');

    if (btnList) btnList.classList.toggle('active', currentViewMode === 'LIST');
    if (btnBracket) btnBracket.classList.toggle('active', currentViewMode === 'BRACKET');

    if (currentViewMode === 'LIST') {
      if (listView) listView.style.display = 'block';
      if (bracketView) bracketView.style.display = 'none';
      renderListView();
    } else {
      if (listView) listView.style.display = 'none';
      if (bracketView) bracketView.style.display = 'block';
      renderBracketView();
      
      // Initialize Viewport Drag & Zoom
      if (window.TourmaViewport && typeof window.TourmaViewport.init === 'function') {
        setTimeout(function() {
          window.TourmaViewport.init('swissViewportContainer', 'swissViewportCanvas', {
            badgeId: 'swissZoomBadge'
          });
        }, 50);
      }
    }
  };

  // Render MODE 1: LIST VIEW (Using TourmaMatchCard)
  function renderListView() {
    try {
      validateAndRepairMatchesMap();
      renderListRoundPills();
      renderListFixtures();
    } catch(err) {
      initFullSwissMatchesStructure();
      renderListRoundPills();
      renderListFixtures();
    }
  }

  function renderListRoundPills() {
    var container = document.getElementById('swissListRoundPillsContainer');
    if (!container) return;
    container.innerHTML = '';

    // Pill: Tất Cả Các Vòng
    var btnAll = document.createElement('button');
    btnAll.type = 'button';
    btnAll.className = 'swiss-round-pill-btn' + (activeRoundFilter === 'ALL' ? ' active' : '');
    btnAll.innerText = 'Tất Cả Các Vòng';
    btnAll.onclick = function() {
      activeRoundFilter = 'ALL';
      renderListView();
    };
    container.appendChild(btnAll);

    // Render all 5 Round Pills ALWAYS
    for (var i = 1; i <= 5; i++) {
      (function(rNum) {
        var btn = document.createElement('button');
        btn.type = 'button';
        btn.className = 'swiss-round-pill-btn' + (activeRoundFilter === rNum ? ' active' : '');
        btn.innerText = 'Vòng ' + rNum;
        btn.onclick = function() {
          activeRoundFilter = rNum;
          renderListView();
        };
        container.appendChild(btn);
      })(i);
    }
  }

  function renderListFixtures() {
    var container = document.getElementById('swissListFixturesContainer');
    if (!container) return;
    container.innerHTML = '';

    SWISS_STRUCTURE.forEach(function (rStruct) {
      var rNum = rStruct.roundIndex;
      if (activeRoundFilter !== 'ALL' && activeRoundFilter !== rNum) return;

      var roundCard = document.createElement('div');
      roundCard.className = 'swiss-list-round-card';

      // Check if all matches in round rNum are already completed
      var isRoundCompleted = true;
      var hasPlayableMatches = false;

      Object.keys(matchesMap).forEach(function (k) {
        var m = matchesMap[k];
        if (m && m.roundIndex === rNum) {
          var t1Name = m.team1 ? (m.team1.name || m.team1) : 'TBD';
          var t2Name = m.team2 ? (m.team2.name || m.team2) : 'TBD';
          if (t1Name !== 'TBD' && t2Name !== 'TBD' && t1Name !== 'BYE' && t2Name !== 'BYE') {
            hasPlayableMatches = true;
            if (m.status !== 'COMPLETED' && m.status !== 'DONE') {
              isRoundCompleted = false;
            }
          } else {
            isRoundCompleted = false;
          }
        }
      });

      var roundHeader = document.createElement('div');
      roundHeader.className = 'swiss-list-round-header';

      var roundTitle = document.createElement('span');
      roundTitle.className = 'swiss-list-round-title';
      roundTitle.innerText = 'VÒNG ' + rNum;

      var rControls = document.createElement('div');
      rControls.className = 'round-header-random-controls';

      var rInp = document.createElement('input');
      rInp.type = 'number';
      rInp.className = 'round-random-input';
      rInp.value = roundRandomScores[rNum] || '';
      rInp.placeholder = '-';
      rInp.min = '1';
      rInp.max = '99';
      if (!hasPlayableMatches) rInp.disabled = true;

      rInp.oninput = function() {
        roundRandomScores[rNum] = this.value;
      };

      var rBtn = document.createElement('button');
      rBtn.type = 'button';
      rBtn.className = 'btn-round-random';
      rBtn.innerHTML = '<i class="fa-solid fa-dice"></i> Random';
      if (!hasPlayableMatches) rBtn.disabled = true;

      var rResetBtn = document.createElement('button');
      rResetBtn.type = 'button';
      rResetBtn.className = 'btn-round-reset';
      rResetBtn.innerHTML = '<i class="fa-solid fa-rotate-right"></i>';

      (function(roundN, inp) {
        inp.onclick = function(e) { e.stopPropagation(); };
        rBtn.onclick = function(e) {
          e.stopPropagation();
          randomizeRoundMatches(roundN, inp.value);
        };
        rResetBtn.onclick = function(e) {
          e.stopPropagation();
          resetRoundMatches(roundN);
        };
      })(rNum, rInp);

      rControls.appendChild(rInp);
      rControls.appendChild(rBtn);
      rControls.appendChild(rResetBtn);

      roundHeader.appendChild(roundTitle);
      roundHeader.appendChild(rControls);
      roundCard.appendChild(roundHeader);

      // Render pools for this round
      rStruct.pools.forEach(function (pStruct) {
        var pKey = pStruct.key;
        var poolBox = document.createElement('div');
        poolBox.className = 'swiss-list-pool-box';

        var poolMatches = [];
        Object.keys(matchesMap).forEach(function (k) {
          var m = matchesMap[k];
          if (m && m.roundIndex === rNum && (m.recordPool === pKey || (!m.recordPool && pKey === '0-0'))) {
            poolMatches.push(m);
          }
        });

        // Check pool playable state
        var isPoolCompleted = true;
        var hasPoolPlayable = false;

        poolMatches.forEach(function (pm) {
          var t1Name = pm.team1 ? (pm.team1.name || pm.team1) : 'TBD';
          var t2Name = pm.team2 ? (pm.team2.name || pm.team2) : 'TBD';
          if (t1Name !== 'TBD' && t2Name !== 'TBD' && t1Name !== 'BYE' && t2Name !== 'BYE') {
            hasPoolPlayable = true;
            if (pm.status !== 'COMPLETED' && pm.status !== 'DONE') {
              isPoolCompleted = false;
            }
          } else {
            isPoolCompleted = false;
          }
        });

        var colorClass = getPoolColorClass(pKey);
        var cardColorClass = getPoolCardClass(pKey);

        var poolHeader = document.createElement('div');
        poolHeader.className = 'swiss-list-pool-header ' + colorClass;

        var poolTitle = document.createElement('span');
        poolTitle.innerText = pKey;

        var poolControls = document.createElement('div');
        poolControls.className = 'pool-header-random-controls';

        var poolInp = document.createElement('input');
        poolInp.type = 'number';
        poolInp.className = 'pool-random-input';
        poolInp.value = poolRandomScores[pKey] || '';
        poolInp.placeholder = '-';
        poolInp.min = '1';
        poolInp.max = '99';
        if (!hasPoolPlayable) poolInp.disabled = true;

        poolInp.oninput = function() {
          poolRandomScores[pKey] = this.value;
        };

        var poolRandBtn = document.createElement('button');
        poolRandBtn.type = 'button';
        poolRandBtn.className = 'btn-pool-random';
        poolRandBtn.title = 'Random tỷ số cho nhóm ' + pKey;
        poolRandBtn.innerHTML = '<i class="fa-solid fa-dice"></i> Random';
        if (!hasPoolPlayable) poolRandBtn.disabled = true;

        (function(rNumber, keyStr, inp) {
          inp.onclick = function(e) { e.stopPropagation(); };
          poolRandBtn.onclick = function(e) {
            e.stopPropagation();
            randomizePoolMatches(rNumber, keyStr, inp.value);
          };
        })(rNum, pKey, poolInp);

        poolControls.appendChild(poolInp);
        poolControls.appendChild(poolRandBtn);

        poolHeader.appendChild(poolTitle);
        poolHeader.appendChild(poolControls);
        poolBox.appendChild(poolHeader);

        var themeColor = (pKey === '2-0' || pKey === '2-1') ? 'green' : ((pKey === '0-2' || pKey === '1-2') ? 'red' : ((pKey === '2-2') ? 'gold' : 'mint'));

        var grid = document.createElement('div');
        grid.className = 'swiss-list-matches-grid';

        poolMatches.forEach(function (m) {
          var t1Name = m.team1 ? (m.team1.name || m.team1) : 'TBD';
          var t2Name = m.team2 ? (m.team2.name || m.team2) : 'TBD';

          var winnerId = null;
          if (m.status === 'COMPLETED' || m.status === 'DONE') {
            if (m.team1Score > m.team2Score) winnerId = 'team1';
            else if (m.team2Score > m.team1Score) winnerId = 'team2';
            else if (m.winnerId) winnerId = m.winnerId;
          }

          var cardEl = null;
          if (window.TourmaMatchCard && typeof window.TourmaMatchCard.createCardElement === 'function') {
            cardEl = window.TourmaMatchCard.createCardElement({
              matchId: m.matchKey,
              matchNumber: m.matchNumber,
              roundName: 'Vòng ' + m.roundIndex + ' (' + (m.recordPool || 'Swiss') + ')',
              status: m.status || 'PENDING',
              team1: { name: t1Name, score: (m.status === 'COMPLETED' || m.status === 'DONE') ? m.team1Score : '' },
              team2: { name: t2Name, score: (m.status === 'COMPLETED' || m.status === 'DONE') ? m.team2Score : '' },
              winnerId: winnerId,
              themeColor: themeColor,
              hideSeeds: false,
              isSwiss: true,
              allowDraw: false,
              onClick: function(evt) { handleMatchClick(m, evt); }
            });
          }

          if (!cardEl) {
            cardEl = document.createElement('div');
            cardEl.className = 'swiss-card-item';
            cardEl.innerText = t1Name + ' vs ' + t2Name;
          }

          cardEl.classList.add(getPoolColorClass(pKey));
          cardEl.setAttribute('data-match-key', m.matchKey);
          cardEl.classList.add(cardColorClass);
          if (t1Name === 'TBD' || t2Name === 'TBD') {
            cardEl.classList.add('disabled-unconfirmed');
          } else {
            cardEl.onclick = function(evt) { handleMatchClick(m, evt); };
          }
          grid.appendChild(cardEl);
        });

        poolBox.appendChild(grid);
        roundCard.appendChild(poolBox);
      });

      container.appendChild(roundCard);
    });
  }

  // Render MODE 2: BRACKET VIEWPORT CANVAS (Pre-renders ALL 5 Rounds with Authentic Bracket Cards)
  function renderBracketView() {
    try {
      validateAndRepairMatchesMap();

      var canvas = document.getElementById('swissViewportCanvas');
      if (!canvas) return;
      canvas.innerHTML = '';

      SWISS_STRUCTURE.forEach(function (rStruct) {
        var r = rStruct.roundIndex;
        var col = document.createElement('div');
        col.className = 'swiss-bracket-column';

        // Collect all matches in round r
        var rMatches = [];
        Object.keys(matchesMap).forEach(function(k) {
          var m = matchesMap[k];
          if (m && m.roundIndex === r) rMatches.push(m);
        });

        // Check if all matches in round r are completed
        var isRoundCompleted = true;
        var hasPlayableMatches = false;

        rMatches.forEach(function (m) {
          var t1Name = m.team1 ? (m.team1.name || m.team1) : 'TBD';
          var t2Name = m.team2 ? (m.team2.name || m.team2) : 'TBD';
          if (t1Name !== 'TBD' && t2Name !== 'TBD' && t1Name !== 'BYE' && t2Name !== 'BYE') {
            hasPlayableMatches = true;
            if (m.status !== 'COMPLETED' && m.status !== 'DONE') {
              isRoundCompleted = false;
            }
          } else {
            isRoundCompleted = false;
          }
        });

        var header = document.createElement('div');
        header.className = 'swiss-bracket-col-header';
        
        var titleDiv = document.createElement('div');
        titleDiv.className = 'swiss-bracket-col-title';
        titleDiv.innerText = 'VÒNG ' + r;
        header.appendChild(titleDiv);

        // Injected SE/DE Round Header Controls (Input Box + Random + Reset)
        var rControls = document.createElement('div');
        rControls.className = 'round-header-random-controls';

        var rInp = document.createElement('input');
        rInp.type = 'number';
        rInp.className = 'round-random-input';
        rInp.value = roundRandomScores[r] || '';
        rInp.placeholder = '-';
        rInp.min = '1';
        rInp.max = '99';
        if (!hasPlayableMatches) rInp.disabled = true;

        rInp.oninput = function() {
          roundRandomScores[r] = this.value;
        };

        var rBtn = document.createElement('button');
        rBtn.type = 'button';
        rBtn.className = 'btn-round-random';
        rBtn.innerHTML = '<i class="fa-solid fa-dice"></i> Random';
        if (!hasPlayableMatches) rBtn.disabled = true;

        var rResetBtn = document.createElement('button');
        rResetBtn.type = 'button';
        rResetBtn.className = 'btn-round-reset';
        rResetBtn.innerHTML = '<i class="fa-solid fa-rotate-right"></i>';

        (function(rNum, inp) {
          inp.onclick = function(e) { e.stopPropagation(); };
          rBtn.onclick = function(e) {
            e.stopPropagation();
            randomizeRoundMatches(rNum, inp.value);
          };
          rResetBtn.onclick = function(e) {
            e.stopPropagation();
            resetRoundMatches(rNum);
          };
        })(r, rInp);

        rControls.appendChild(rInp);
        rControls.appendChild(rBtn);
        rControls.appendChild(rResetBtn);
        header.appendChild(rControls);

        col.appendChild(header);

        // Render pools in fixed structure order
        rStruct.pools.forEach(function (pStruct) {
          var pKey = pStruct.key;
          var poolCard = document.createElement('div');
          poolCard.className = 'swiss-pool-card';

          var poolMatches = [];
          rMatches.forEach(function(m) {
            if (m.recordPool === pKey || (!m.recordPool && pKey === '0-0')) {
              poolMatches.push(m);
            }
          });

          // Check if pool matches are playable or completed
          var isPoolCompleted = true;
          var hasPoolPlayable = false;

          poolMatches.forEach(function (pm) {
            var t1Name = pm.team1 ? (pm.team1.name || pm.team1) : 'TBD';
            var t2Name = pm.team2 ? (pm.team2.name || pm.team2) : 'TBD';
            if (t1Name !== 'TBD' && t2Name !== 'TBD' && t1Name !== 'BYE' && t2Name !== 'BYE') {
              hasPoolPlayable = true;
              if (pm.status !== 'COMPLETED' && pm.status !== 'DONE') {
                isPoolCompleted = false;
              }
            } else {
              isPoolCompleted = false;
            }
          });

          var colorClass = getPoolColorClass(pKey);
          var cardColorClass = getPoolCardClass(pKey);

          var poolHeader = document.createElement('div');
          poolHeader.className = 'swiss-pool-card-header ' + colorClass;

          var poolTitle = document.createElement('span');
          poolTitle.innerText = pKey;

          var poolControls = document.createElement('div');
          poolControls.className = 'pool-header-random-controls';

          var poolInp = document.createElement('input');
          poolInp.type = 'number';
          poolInp.className = 'pool-random-input';
          poolInp.value = poolRandomScores[pKey] || '';
          poolInp.placeholder = '-';
          poolInp.min = '1';
          poolInp.max = '99';
          if (!hasPoolPlayable) poolInp.disabled = true;

          poolInp.oninput = function() {
            poolRandomScores[pKey] = this.value;
          };

          var poolRandBtn = document.createElement('button');
          poolRandBtn.type = 'button';
          poolRandBtn.className = 'btn-pool-random';
          poolRandBtn.title = 'Random tỷ số cho nhóm ' + pKey;
          poolRandBtn.innerHTML = '<i class="fa-solid fa-dice"></i>';
          if (!hasPoolPlayable) poolRandBtn.disabled = true;

          (function(rNumber, keyStr, inp) {
            inp.onclick = function(e) { e.stopPropagation(); };
            poolRandBtn.onclick = function(e) {
              e.stopPropagation();
              randomizePoolMatches(rNumber, keyStr, inp.value);
            };
          })(r, pKey, poolInp);

          poolControls.appendChild(poolInp);
          poolControls.appendChild(poolRandBtn);

          poolHeader.appendChild(poolTitle);
          poolHeader.appendChild(poolControls);
          poolCard.appendChild(poolHeader);
          var themeColor = (pKey === '2-0' || pKey === '2-1') ? 'green' : ((pKey === '0-2' || pKey === '1-2') ? 'red' : ((pKey === '2-2') ? 'gold' : 'mint'));

          poolMatches.forEach(function (m) {
            var t1Name = m.team1 ? (m.team1.name || m.team1) : 'TBD';
            var t2Name = m.team2 ? (m.team2.name || m.team2) : 'TBD';

            var winnerId = null;
            if (m.status === 'COMPLETED' || m.status === 'DONE') {
              if (m.team1Score > m.team2Score) winnerId = 'team1';
              else if (m.team2Score > m.team1Score) winnerId = 'team2';
              else if (m.winnerId) winnerId = m.winnerId;
            }

            var cardEl = null;
            if (window.TourmaBracketCard && typeof window.TourmaBracketCard.createNodeElement === 'function') {
              cardEl = window.TourmaBracketCard.createNodeElement({
                matchId: m.matchKey,
                matchNumber: m.matchNumber,
                roundName: 'Vòng ' + m.roundIndex + ' (' + (m.recordPool || 'Swiss') + ')',
                status: m.status || 'PENDING',
                team1: { name: t1Name, score: (m.status === 'COMPLETED' || m.status === 'DONE') ? m.team1Score : '' },
                team2: { name: t2Name, score: (m.status === 'COMPLETED' || m.status === 'DONE') ? m.team2Score : '' },
                winnerId: winnerId,
                themeColor: themeColor,
                hideSeeds: false,
                isSwiss: true,
                allowDraw: false,
                onClick: function(evt) { handleMatchClick(m, evt); }
              });
            }

            if (!cardEl) {
              cardEl = document.createElement('div');
              cardEl.className = 'swiss-card-item';
              cardEl.innerText = t1Name + ' vs ' + t2Name;
            }

            cardEl.classList.add(getPoolColorClass(pKey));
          cardEl.setAttribute('data-match-key', m.matchKey);
            cardEl.classList.add(cardColorClass);
            if (t1Name === 'TBD' || t2Name === 'TBD') {
              cardEl.classList.add('disabled-unconfirmed');
            } else {
              cardEl.onclick = function(evt) { handleMatchClick(m, evt); };
            }
            poolCard.appendChild(cardEl);
          });

          col.appendChild(poolCard);
        });

        canvas.appendChild(col);
      });
    } catch(err) {
      initFullSwissMatchesStructure();
      renderBracketView();
    }
  }

  // Handle Match Card Click (Quick Mode vs Normal Popup Modal)
  function handleMatchClick(m, event) {
    if (window.StageEndPopup && window.StageEndPopup.isStage1Locked(tournamentId)
        && new URLSearchParams(window.location.search).get('stage') !== '2') {
      window.StageEndPopup.promptUnlock(); return;
    }
    if (event) {
      event.stopPropagation();
    }
    var t1Name = m.team1 ? (m.team1.name || m.team1) : 'TBD';
    var t2Name = m.team2 ? (m.team2.name || m.team2) : 'TBD';
    if (t1Name === 'TBD' || t2Name === 'TBD' || t1Name === 'BYE' || t2Name === 'BYE') return;

    if (isQuickMode || window.TourmaQuickMode) {
      var targetTeam = 'team1';
      if (event && event.target) {
        var teamRow = event.target.closest('.team-row, .swiss-card-row, .match-card-team-row, .bracket-team-row');
        if (teamRow) {
          var rowText = teamRow.innerText || '';
          if (rowText.includes(t2Name)) {
            targetTeam = 'team2';
          }
        }
      }

      var cardNode = (event && event.target) ? event.target.closest('.bracket-node-card, .match-card-item, .swiss-card-item') : null;
      var wScoreVal = getQuickModeWinScore(cardNode, m.roundIndex, m.recordPool);
      var lScoreVal = (wScoreVal > 0) ? Math.floor(Math.random() * wScoreVal) : 0;

      // Quick Mode Winner Score = n, Loser Score = random in [0, n-1]
      saveSwissMatchResult(m, targetTeam === 'team1' ? wScoreVal : lScoreVal,
        targetTeam === 'team1' ? lScoreVal : wScoreVal, targetTeam);
      return;
    }

    openMatchPopup(m);
  }

  // Open Reusable Score Edit Popup (TourmaScoreModal - SWISS MUST HAVE A WINNER, NO DRAWS!)
  function openMatchPopup(m) {
    if (isQuickMode || window.TourmaQuickMode) return; // GUARANTEE NO POPUP IN QUICK MODE!
    if (!window.TourmaScoreModal) return;

    var t1Name = m.team1 ? (m.team1.name || m.team1) : 'TBD';
    var t2Name = m.team2 ? (m.team2.name || m.team2) : 'TBD';
    if (t1Name === 'TBD' || t2Name === 'TBD' || t1Name === 'BYE' || t2Name === 'BYE') return;

    var isDone = (m.status === 'COMPLETED' || m.status === 'DONE');
    var winnerId = null;
    if (isDone) {
      if (m.team1Score > m.team2Score) winnerId = 'team1';
      else if (m.team2Score > m.team1Score) winnerId = 'team2';
      else if (m.winnerId) winnerId = m.winnerId;
    }

    var popupData = {
      matchId: m.matchKey,
      tournamentId: tournamentId,
      roundName: 'Vòng ' + m.roundIndex + ' (' + (m.recordPool || 'Swiss Pool') + ')',
      team1Name: t1Name,
      team1Score: isDone ? (m.team1Score !== undefined ? m.team1Score : '') : '',
      team2Name: t2Name,
      team2Score: isDone ? (m.team2Score !== undefined ? m.team2Score : '') : '',
      winnerId: winnerId,
      status: m.status || 'READY',
      allowDraw: false // STRICTLY NO DRAWS IN SWISS SYSTEM!
    };

    window.TourmaScoreModal.open(popupData, function (res) {
      if (!res) return;
      var s1 = parseInt((res.team1Score !== undefined && res.team1Score !== '') ? res.team1Score : (res.score1 || 0), 10) || 0;
      var s2 = parseInt((res.team2Score !== undefined && res.team2Score !== '') ? res.team2Score : (res.score2 || 0), 10) || 0;

      if (s1 === s2 && !res.winner) {
        alert('⚠️ Thể thức Swiss bắt buộc phải có 1 đội thắng (không chấp nhận tỷ số hòa)! Vui lòng chọn đội thắng.');
        return;
      }

      var winSide = res.winner || ((s1 > s2) ? 'team1' : ((s2 > s1) ? 'team2' : 'team1'));

      saveSwissMatchResult(m, s1, s2, winSide);

    });
  }

  // Listen for custom tourmaMatchUpdated events
  document.addEventListener('tourmaMatchUpdated', function (e) {
    var detail = e.detail;
    if (!detail || !detail.matchId || detail.handledByCallback) return;
    var m = matchesMap[detail.matchId];
    if (m) {
      var s1 = (detail.team1Score !== undefined && detail.team1Score !== '') ? parseInt(detail.team1Score, 10) : m.team1Score;
      var s2 = (detail.team2Score !== undefined && detail.team2Score !== '') ? parseInt(detail.team2Score, 10) : m.team2Score;
      saveSwissMatchResult(m, s1, s2, detail.winner || (s1 > s2 ? 'team1' : 'team2'));
    }
  });

  // Export Swiss Engine to window
  window.TourmaSwiss = {
    replaceMatchResults: hydrateSwissMatches,
    tournamentId: tournamentId,
    init: initSwissEngine,
    currentStage: new URLSearchParams(window.location.search).get('stage') === '2' ? 2 : 1,
    getAdvancingTeams: async function () {
      await pendingSwissSave;
      if (swissSaveFailed) throw new Error('Kết quả Swiss chưa được lưu thành công.');
      var response = await fetch((window.swissContextPath || '') + '/api/cut-stage', {
        method: 'POST', headers: {'Content-Type': 'application/x-www-form-urlencoded;charset=UTF-8'},
        body: new URLSearchParams({tournamentId: tournamentId}).toString()
      });
      var data = await response.json();
      if (!response.ok || data.status !== 'success' || !Array.isArray(data.qualifiedTeams))
        throw new Error(data.message || 'Chưa xác định đủ đội đi tiếp Swiss từ DB.');
      return data.qualifiedTeams;
    },
    checkSwissStageCompletion: checkSwissStageCompletion,
    confirmResetBracket: window.resetSwissMatches,
    resetBracket: window.resetSwissMatches,
    resetSwissMatches: window.resetSwissMatches,
    resetAll: window.resetSwissMatches,
    resetMatches: window.resetSwissMatches,
    randomizeSwissMatches: window.randomizeSwissMatches,
    randomAll: randomizeAllMatches,
    randomRound: randomizeRoundMatches,
    resetRound: resetRoundMatches,
    toggleQuickMode: window.toggleSwissQuickMode,
    switchViewMode: window.switchSwissViewMode,
    selectListRound: function(rVal) {
      activeRoundFilter = rVal;
      renderListView();
    },
    handleQuickWinner: function(matchKey, winnerTeamNum, customScore) {
      var m = matchesMap[matchKey];
      if (!m) return;
      var t1Name = m.team1 ? (m.team1.name || m.team1) : 'TBD';
      var t2Name = m.team2 ? (m.team2.name || m.team2) : 'TBD';
      if (t1Name === 'TBD' || t2Name === 'TBD' || t1Name === 'BYE' || t2Name === 'BYE') return;

      var wScoreVal = (customScore && Number(customScore) > 0) ? Number(customScore) : 1;
      var lScoreVal = (wScoreVal > 0) ? Math.floor(Math.random() * wScoreVal) : 0;

      var secondWon = winnerTeamNum === 2;
      saveSwissMatchResult(m, secondWon ? lScoreVal : wScoreVal, secondWon ? wScoreVal : lScoreVal,
        secondWon ? 'team2' : 'team1');
    }
  };

  window.TourmaSwissStage = window.TourmaSwiss;
  window.SwissEngine = window.TourmaSwiss;

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', function () {
      initSwissEngine();
    });
  } else {
    initSwissEngine();
  }

})();
