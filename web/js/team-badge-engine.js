/**
 * TOURMA - TEAM BADGE ENGINE (team-badge-engine.js)
 * Modular badge registry & evaluation engine for team honors and achievements.
 * Supports dynamic champions, luxury gold aesthetics, and static tier winner badges.
 */

(function (root, factory) {
  if (typeof define === 'function' && define.amd) {
    define([], factory);
  } else if (typeof module === 'object' && module.exports) {
    module.exports = factory();
  } else {
    root.TeamBadgeEngine = factory();
  }
}(typeof self !== 'undefined' ? self : this, function () {
  'use strict';

  var profileBadgeObservers = new WeakMap();

  function balanceProfileBadges(container, pills) {
    var lastLayout = '';
    var lastWidth = 0;

    function layout() {
      if (!pills.length || !container.isConnected) return;
      var width = container.clientWidth;
      if (!width) return;
      lastWidth = width;
      var gap = parseFloat(window.getComputedStyle(container).gap) || 8;
      var widths = Array.from(pills, function (pill) { return pill.offsetWidth; });
      var sizes = [];

      // Keep at most four badges in a row and distribute the remainder evenly.
      for (var rowCount = Math.ceil(pills.length / 4); rowCount <= pills.length; rowCount++) {
        var base = Math.floor(pills.length / rowCount);
        var extra = pills.length % rowCount;
        sizes = Array.from({ length: rowCount }, function (_, row) {
          return base + (row < extra ? 1 : 0);
        });
        var start = 0;
        var fits = sizes.every(function (size) {
          var rowWidth = widths.slice(start, start + size).reduce(function (sum, value) {
            return sum + value;
          }, 0) + gap * (size - 1);
          start += size;
          return rowWidth <= width;
        });
        if (fits) break;
      }

      var signature = sizes.join(',');
      if (signature === lastLayout) return;
      lastLayout = signature;
      var focused = document.activeElement;
      var fragment = document.createDocumentFragment();
      var offset = 0;
      sizes.forEach(function (size) {
        var row = document.createElement('div');
        row.className = 'team-profile-badge-row';
        for (var index = 0; index < size; index++) row.appendChild(pills[offset++]);
        fragment.appendChild(row);
      });
      container.replaceChildren(fragment);
      if (Array.from(pills).includes(focused)) focused.focus({ preventScroll: true });
    }

    layout();
    if (typeof ResizeObserver === 'function') {
      var observer = new ResizeObserver(function () {
        if (container.clientWidth !== lastWidth) layout();
      });
      observer.observe(container);
      profileBadgeObservers.set(container, observer);
      if (document.fonts) document.fonts.ready.then(function () {
        if (profileBadgeObservers.get(container) === observer) layout();
      });
    }
  }

  function normalizeStr(str) {
    if (!str) return '';
    try {
      return String(str).normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase().trim();
    } catch (e) {
      return String(str).toLowerCase().trim();
    }
  }

  function isTeamSelf(name, targetKey) {
    if (!name || !targetKey) return false;
    var n = normalizeStr(name);
    var t = normalizeStr(targetKey);
    if (n === t) return true;
    var cTarget = t.replace(/[^a-z0-9]/g, '');
    var c = n.replace(/[^a-z0-9]/g, '');
    if (c && cTarget && c === cTarget) return true;

    // Strict number check: if either or both have digits, digits MUST match exactly
    var d1 = n.replace(/[^0-9]/g, '');
    var d2 = t.replace(/[^0-9]/g, '');
    if (d1 !== d2) {
      if (d1 !== '' || d2 !== '') return false;
    }

    // Substring match only for long strings with close length difference
    if (c.length >= 6 && cTarget.length >= 6) {
      if (Math.abs(c.length - cTarget.length) <= 3) {
        if (c.indexOf(cTarget) !== -1 || cTarget.indexOf(c) !== -1) {
          return true;
        }
      }
    }
    return false;
  }

  function extractName(obj) {
    if (!obj) return null;
    if (typeof obj === 'string') {
      var s = obj.trim().replace(/^\[\d+\]\s*/, '').replace(/^\(\d+\)\s*/, '').replace(/^\d+\.\s*/, '').replace(/^#\d+\s*/, '');
      if (s && s !== 'BYE' && s !== 'TBD' && !s.startsWith('W #') && !s.startsWith('L #') && !s.startsWith('Winner ') && !s.startsWith('Loser ')) {
        return s;
      }
      return null;
    }
    if (typeof obj === 'object') {
      var name = obj.name || obj.rawName || obj.normalizedName || (obj.team && (typeof obj.team === 'object' ? (obj.team.name || obj.team.rawName) : obj.team));
      if (name && typeof name === 'string') {
        var s = name.trim().replace(/^\[\d+\]\s*/, '').replace(/^\(\d+\)\s*/, '').replace(/^\d+\.\s*/, '').replace(/^#\d+\s*/, '');
        if (s && s !== 'BYE' && s !== 'TBD' && !s.startsWith('W #') && !s.startsWith('L #') && !s.startsWith('Winner ') && !s.startsWith('Loser ')) {
          return s;
        }
      }
    }
    return null;
  }

  var storageDataCache = {};
  function getStorageData(prefixList, id) {
    if (typeof localStorage === 'undefined') return null;
    if (!prefixList || prefixList.length === 0 || !id) return null;
    var cacheKey = prefixList.join('|') + '__' + id;
    if (storageDataCache[cacheKey] !== undefined) {
      return storageDataCache[cacheKey];
    }
    for (var i = 0; i < prefixList.length; i++) {
      var p = prefixList[i];
      try {
        var val = localStorage.getItem(p + id);
        if (val) {
          storageDataCache[cacheKey] = val;
          return val;
        }
        val = localStorage.getItem(p + 'tournament_' + id);
        if (val) {
          storageDataCache[cacheKey] = val;
          return val;
        }
      } catch (e) {}
    }
    storageDataCache[cacheKey] = null;
    return null;
  }

  var champOfTourneyCache = {};
  /**
   * Helper to check if a team won a given tournament
   */
  function isTeamChampOfTourney(t, teamName, context) {
    if (!t || !teamName) return false;
    var memoKey = (t.id || t.name || '') + '__' + teamName;
    if (champOfTourneyCache[memoKey] !== undefined) {
      return champOfTourneyCache[memoKey];
    }

    // 1. Direct champion list from context
    var champList = context.championTourneys || [];
    for (var i = 0; i < champList.length; i++) {
      var ct = champList[i];
      if (ct && (ct.id === t.id || ct.tournamentId === t.id || (ct.name && ct.name === t.name))) {
        champOfTourneyCache[memoKey] = true;
        return true;
      }
    }

    // 2. Check tourneyPerformances in context
    var perfs = context.tourneyPerformances || [];
    for (var p = 0; p < perfs.length; p++) {
      var perf = perfs[p];
      if (perf && (perf.id === t.id || perf.name === t.name) && (perf.achievement === "Vô Địch" || perf.achievement === "Champion")) {
        champOfTourneyCache[memoKey] = true;
        return true;
      }
    }

    // 3. Check localStorage champion override: tourma_champion_ / tourma_final_champion_
    // This is the same reliable source the management page uses to display champions.
    var rawChamp = getStorageData(['tourma_champion_', 'tourma_final_champion_'], t.id);
    if (rawChamp) {
      try {
        var cName = extractName(rawChamp) || (typeof rawChamp === 'string' ? rawChamp.trim() : null);
        if (cName && isTeamSelf(cName, teamName)) {
          champOfTourneyCache[memoKey] = true;
          return true;
        }
      } catch (e) {}
    }

    // 3b. Check tournament object championName (from DB or engine)
    if (t.championName && (t.status === 'COMPLETED' || t.status === 'DONE')) {
      try {
        var dbChamp = extractName(t.championName) || (typeof t.championName === 'string' ? t.championName.trim() : null);
        if (dbChamp && dbChamp !== 'BYE' && dbChamp !== 'TBD' && !dbChamp.startsWith('W #') && isTeamSelf(dbChamp, teamName)) {
          champOfTourneyCache[memoKey] = true;
          return true;
        }
      } catch (e) {}
    }

    // 4. Bracket matches (Single Elim / Double Elim) — SKIP in server mode
    // Raw bracket localStorage data is unreliable; only used in client-only mode
    if (!context.serverMode && t.id) {
      var rawBracket = getStorageData(['tourma_bracket_', 'tourma_bracket_matches_', 'tourma_matches_'], t.id);
      if (rawBracket) {
        try {
          var bData = JSON.parse(rawBracket);
          var matchesMap = bData.matchesMap || bData;
          var roundsList = bData.roundsList || [];
          if (roundsList && roundsList.length > 0) {
            var finalRound = roundsList[roundsList.length - 1];
            if (finalRound && finalRound.matches && finalRound.matches.length > 0) {
              var finalM = finalRound.matches[0];
              if (finalM && (finalM.winnerId || finalM.winner || finalM.status === 'COMPLETED' || finalM.status === 'DONE')) {
                var wName = extractName(finalM.winner) || (finalM.winnerId === 'team1' ? extractName(finalM.team1) : extractName(finalM.team2));
                if (wName && isTeamSelf(wName, teamName)) {
                  champOfTourneyCache[memoKey] = true;
                  return true;
                }
              }
            }
          }
        } catch (e) {}
      }

      var rawDE = getStorageData(['tourma_de_matches_'], t.id);
      if (rawDE) {
        try {
          var deData = JSON.parse(rawDE);
          var gf = deData.grandFinalsRound;
          if (gf && gf.matches && gf.matches.length > 0) {
            var gfM = (gf.matches.length > 1 && gf.matches[1].winnerId) ? gf.matches[1] : gf.matches[0];
            if (gfM) {
              var wNameDE = extractName(gfM.winner) || (gfM.winnerId === 'team1' ? extractName(gfM.team1) : extractName(gfM.team2));
              if (wNameDE && isTeamSelf(wNameDE, teamName)) {
                champOfTourneyCache[memoKey] = true;
                return true;
              }
            }
          }
        } catch (e) {}
      }
    } // end !serverMode (bracket data only)

    champOfTourneyCache[memoKey] = false;
    return false;
  }

  /**
   * Helper to count cups won by tier for a given team and collect the exact tournament objects won
   */
  function getTierWinStats(teamName, context) {
    var stats = {
      S: { count: 0, tourneys: [] },
      A: { count: 0, tourneys: [] },
      B: { count: 0, tourneys: [] },
      C: { count: 0, tourneys: [] },
      D: { count: 0, tourneys: [] }
    };
    var subTourneys = context.subTournaments || window.seriesSubTournaments || [];
    var processedIds = {};
    var processedNames = {};

    function addWin(tId, tName, tierStr) {
      var cleanName = (tName || '').trim();
      var keyName = cleanName.toLowerCase();
      var tier = (tierStr || 'A').toUpperCase().trim();
      if (!stats.hasOwnProperty(tier)) tier = 'A';

      if (stats.hasOwnProperty(tier)) {
        stats[tier].count++;
        stats[tier].tourneys.push({
          id: tId || '',
          name: cleanName || ('Giải ' + tId),
          tier: tier
        });
      }
    }

    // 1. Scan subTourneys — authoritative list; mark all visited ids
    for (var i = 0; i < subTourneys.length; i++) {
      var t = subTourneys[i];
      if (!t || !t.id) continue;
      processedIds[t.id] = true;
      var subName = (t.name || '').trim();
      if (subName) processedNames[subName.toLowerCase()] = true;

      if (isTeamChampOfTourney(t, teamName, context)) {
        var tier = (t.tierName || t.tier || 'A').toUpperCase().trim();
        addWin(t.id, t.name, tier);
      }
    }

    // 2. Scan championTourneys — only count tournaments NOT already seen in step 1
    var champList = context.championTourneys || [];
    for (var j = 0; j < champList.length; j++) {
      var ct = champList[j];
      if (!ct) continue;
      var ctId = ct.id || ct.tournamentId;
      var ctName = (ct.name || ct.tournamentName || '').trim();
      if (ctId && processedIds[ctId]) continue;
      if (ctName && processedNames[ctName.toLowerCase()]) continue;

      if (ctId) processedIds[ctId] = true;
      if (ctName) processedNames[ctName.toLowerCase()] = true;

      var cTier = (ct.tier || ct.tierName || 'A').toUpperCase().trim();
      addWin(ctId, ctName, cTier);
    }

    // 3. Scan tourneyPerformances — only count tournaments NOT already seen in steps 1 or 2
    var perfs = context.tourneyPerformances || [];
    for (var k = 0; k < perfs.length; k++) {
      var perf = perfs[k];
      if (perf && (perf.achievement === 'Vô Địch' || perf.achievement === 'Champion')) {
        var pId = perf.id || perf.tournamentId;
        var pName = (perf.name || perf.tournamentName || '').trim();
        if (pId && processedIds[pId]) continue;
        if (pName && processedNames[pName.toLowerCase()]) continue;

        if (pId) processedIds[pId] = true;
        if (pName) processedNames[pName.toLowerCase()] = true;

        var pTier = (perf.tier || perf.tierName || 'A').toUpperCase().trim();
        addWin(pId, pName, pTier);
      }
    }

    return stats;
  }

  /**
   * Helper to count cups won by tier for a given team
   */
  function getTierWinCounts(teamName, context) {
    var stats = getTierWinStats(teamName, context);
    return {
      S: stats.S.count,
      A: stats.A.count,
      B: stats.B.count,
      C: stats.C.count,
      D: stats.D.count
    };
  }

  /**
   * Helper to compute tournament milestones for a team:
   * - champCount: Number of tournament championships won
   * - runnerUpCount: Number of runner-up finishes (2nd place)
   * - finalsCount: Total finals appearances (champCount + runnerUpCount)
   * - top4Count: Total semi-finals / podium appearances (1st, 2nd, 3rd-4th)
   */
  function getTeamTournamentMilestones(teamName, context) {
    var milestones = {
      champCount: 0,
      runnerUpCount: 0,
      semiCount: 0,
      finalsCount: 0,
      top4Count: 0,
      finalTourneys: [],
      runnerUpTourneys: [],
      top4Tourneys: []
    };

    if (!teamName || !context) return milestones;

    var processed = {};

    // 1. Primary scan: tourneyPerformances (from profile)
    var perfs = context.tourneyPerformances || [];
    for (var i = 0; i < perfs.length; i++) {
      var perf = perfs[i];
      if (!perf) continue;
      var tKey = perf.id || perf.tournamentId || perf.name || ('perf_' + i);
      if (processed[tKey]) continue;
      processed[tKey] = true;

      var ach = (perf.achievement || '').trim();
      var tObj = { id: perf.id || perf.tournamentId, name: perf.name || ('Giải #' + (i + 1)), tier: (perf.tier || perf.tierName || 'A').toUpperCase() };

      var isChamp = (ach === 'Vô Địch' || ach === 'Champion') || isTeamChampOfTourney(tObj, teamName, context);
      var isRunnerUp = !isChamp && (ach === 'Á Quân' || ach === 'Runner-Up' || ach === '2');
      var isSemi = !isChamp && !isRunnerUp && (ach === 'Bán Kết' || ach === 'Semi-Finals' || ach === '3-4' || ach === '3' || ach === '4');

      if (isChamp) {
        milestones.champCount++;
        milestones.finalsCount++;
        milestones.top4Count++;
        milestones.finalTourneys.push({ id: tObj.id, name: tObj.name, tier: tObj.tier, isChamp: true });
        milestones.top4Tourneys.push(tObj);
      } else if (isRunnerUp) {
        milestones.runnerUpCount++;
        milestones.finalsCount++;
        milestones.top4Count++;
        milestones.runnerUpTourneys.push(tObj);
        milestones.finalTourneys.push({ id: tObj.id, name: tObj.name, tier: tObj.tier, isRunnerUp: true });
        milestones.top4Tourneys.push(tObj);
      } else if (isSemi) {
        milestones.semiCount++;
        milestones.top4Count++;
        milestones.top4Tourneys.push({ id: tObj.id, name: tObj.name, tier: tObj.tier, isSemi: true });
      }
    }

    // 2. Secondary scan: subTournaments
    var subTourneys = context.subTournaments || window.seriesSubTournaments || [];
    for (var j = 0; j < subTourneys.length; j++) {
      var t = subTourneys[j];
      if (!t) continue;
      var subKey = t.id || t.name;
      if (subKey && processed[subKey]) continue;

      var isSubChamp = isTeamChampOfTourney(t, teamName, context);
      if (isSubChamp) {
        if (subKey) processed[subKey] = true;
        var subObj = { id: t.id, name: t.name || ('Giải #' + (j + 1)), tier: (t.tierName || t.tier || 'A').toUpperCase() };
        milestones.champCount++;
        milestones.finalsCount++;
        milestones.top4Count++;
        milestones.finalTourneys.push({ id: subObj.id, name: subObj.name, tier: subObj.tier, isChamp: true });
        milestones.top4Tourneys.push(subObj);
        continue;
      }

      // Check bracket data if available
      if (!context.serverMode && t.id) {
        try {
          var rawBracket = getStorageData(['tourma_bracket_', 'tourma_bracket_matches_', 'tourma_matches_'], t.id);
          if (rawBracket) {
            var bData = JSON.parse(rawBracket);
            var rounds = bData.rounds || (Array.isArray(bData) ? bData : null);
            if (rounds && rounds.length > 0) {
              var finalR = rounds[rounds.length - 1];
              var finalM = (finalR.matches && finalR.matches.length > 0) ? finalR.matches[0] : null;
              if (finalM) {
                var t1 = extractName(finalM.team1);
                var t2 = extractName(finalM.team2);
                var inFinal = (t1 && isTeamSelf(t1, teamName)) || (t2 && isTeamSelf(t2, teamName));
                if (inFinal) {
                  if (subKey) processed[subKey] = true;
                  var fObj = { id: t.id, name: t.name || ('Giải #' + (j + 1)), tier: (t.tierName || t.tier || 'A').toUpperCase() };
                  milestones.runnerUpCount++;
                  milestones.finalsCount++;
                  milestones.top4Count++;
                  milestones.runnerUpTourneys.push(fObj);
                  milestones.finalTourneys.push({ id: fObj.id, name: fObj.name, tier: fObj.tier, isRunnerUp: true });
                  milestones.top4Tourneys.push(fObj);
                  continue;
                }
              }

              if (rounds.length >= 2) {
                var semiR = rounds[rounds.length - 2];
                if (semiR && semiR.matches && semiR.matches.length > 0) {
                  var inSemi = false;
                  for (var sm = 0; sm < semiR.matches.length; sm++) {
                    var sMatch = semiR.matches[sm];
                    var st1 = extractName(sMatch.team1);
                    var st2 = extractName(sMatch.team2);
                    if ((st1 && isTeamSelf(st1, teamName)) || (st2 && isTeamSelf(st2, teamName))) {
                      inSemi = true;
                      break;
                    }
                  }
                  if (inSemi) {
                    if (subKey) processed[subKey] = true;
                    var sObj = { id: t.id, name: t.name || ('Giải #' + (j + 1)), tier: (t.tierName || t.tier || 'A').toUpperCase() };
                    milestones.semiCount++;
                    milestones.top4Count++;
                    milestones.top4Tourneys.push(sObj);
                  }
                }
              }
            }
          }
        } catch (e) {}
      }
    }

    return milestones;
  }

  // =========================================================================
  // BADGE REGISTRY & DEFINITIONS
  // =========================================================================
  var registry = [];

  /**
   * 1. INAUGURAL CHAMPION (Nhà vô địch mở màn)
   * Awarded to the team that won Tournament #1.
   */
  registry.push({
    id: 'INAUGURAL_CHAMPION',
    name: 'Inaugural Champion',
    category: 'HISTORIC',
    rarity: 'Huyền Thoại',
    themeClass: 'tourma-badge-gold',
    iconClass: 'fa-solid fa-crown',
    description: 'Vô địch giải đấu đầu tiên của chuỗi giải.',
    evaluate: function (teamName, context) {
      if (!teamName || !context) return null;
      var subTourneys = context.subTournaments || window.seriesSubTournaments || [];
      if (!subTourneys || subTourneys.length === 0) return null;

      var firstTourney = subTourneys[0];
      if (!firstTourney) return null;

      if (isTeamChampOfTourney(firstTourney, teamName, context)) {
        var firstTourneyName = firstTourney.name || 'Giải #1';
        return {
          id: 'INAUGURAL_CHAMPION',
          title: 'Inaugural Champion',
          iconClass: 'fa-solid fa-crown',
          meta: {
            tourneyName: firstTourneyName,
            tier: (firstTourney.tierName || 'A').toUpperCase()
          }
        };
      }

      return null;
    }
  });

  /**
   * 2. DEFENDING CHAMPION (Đương kim vô địch)
   * Awarded to the reigning champion of the latest completed tournament in the series.
   */
  registry.push({
    id: 'DEFENDING_CHAMPION',
    name: 'Defending Champion',
    category: 'REIGNING',
    rarity: 'Đương Kim',
    themeClass: 'tourma-badge-defending',
    iconClass: 'fa-solid fa-shield-halved',
    description: 'Vô địch giải đấu gần nhất của chuỗi giải.',
    evaluate: function (teamName, context) {
      if (!teamName || !context) return null;
      var subTourneys = context.subTournaments || window.seriesSubTournaments || [];
      if (!subTourneys || subTourneys.length === 0) return null;

      var latestChampTourney = null;
      for (var idx = subTourneys.length - 1; idx >= 0; idx--) {
        var t = subTourneys[idx];
        if (isTeamChampOfTourney(t, teamName, context)) {
          latestChampTourney = t;
          break;
        }
      }

      if (latestChampTourney) {
        var totalTourneys = subTourneys.length;
        var lastTourney = subTourneys[totalTourneys - 1];

        if (latestChampTourney.id === lastTourney.id || isTeamChampOfTourney(lastTourney, teamName, context)) {
          var tourneyName = latestChampTourney.name || ('Giải #' + totalTourneys);
          return {
            id: 'DEFENDING_CHAMPION',
            title: 'Defending Champion',
            themeClass: 'tourma-badge-defending',
            iconClass: 'fa-solid fa-shield-halved',
            meta: {
              tourneyName: tourneyName,
              tier: (latestChampTourney.tierName || 'A').toUpperCase()
            }
          };
        }
      }

      return null;
    }
  });

  /**
   * 3. TIER S WINNER (Tối thiểu 1 cúp Tier S; nếu 1 cúp -> "S-Tier Winner", nếu >= 2 -> "{n}x S-Tier Winner")
   */
  registry.push({
    id: 'TIER_S_WINNER',
    name: 'S-Tier Winner',
    category: 'TIER_CHAMPION',
    rarity: 'Tier S',
    themeClass: 'tourma-badge-tier-s',
    iconClass: 'fa-solid fa-trophy',
    evaluate: function (teamName, context) {
      var stats = getTierWinStats(teamName, context);
      var stat = stats['S'] || { count: 0, tourneys: [] };
      var n = stat.count;
      if (n >= 1) {
        var name = (n === 1) ? 'S-Tier Winner' : (n + 'x S-Tier Winner');
        return {
          id: 'TIER_S_WINNER',
          name: name,
          title: name,
          category: 'TIER_CHAMPION',
          themeClass: 'tourma-badge-tier-s',
          iconClass: 'fa-solid fa-trophy',
          rarity: 'Tier S',
          description: 'Vô địch ' + n + ' giải đấu Tier S trong chuỗi giải.',
          meta: { count: n, tier: 'S', tierTourneys: stat.tourneys }
        };
      }
      return null;
    }
  });

  /**
   * 4. TIER A WINNER (Tối thiểu 2 cúp Tier A -> "{n}x A-Tier Winner")
   */
  registry.push({
    id: 'TIER_A_WINNER',
    name: 'A-Tier Winner',
    category: 'TIER_CHAMPION',
    rarity: 'Tier A',
    themeClass: 'tourma-badge-tier-a',
    iconClass: 'fa-solid fa-trophy',
    evaluate: function (teamName, context) {
      var stats = getTierWinStats(teamName, context);
      var stat = stats['A'] || { count: 0, tourneys: [] };
      var n = stat.count;
      if (n >= 2) {
        var name = n + 'x A-Tier Winner';
        return {
          id: 'TIER_A_WINNER',
          name: name,
          title: name,
          category: 'TIER_CHAMPION',
          themeClass: 'tourma-badge-tier-a',
          iconClass: 'fa-solid fa-trophy',
          rarity: 'Tier A',
          description: 'Vô địch ' + n + ' giải đấu Tier A trong chuỗi giải.',
          meta: { count: n, tier: 'A', tierTourneys: stat.tourneys }
        };
      }
      return null;
    }
  });

  /**
   * 5. TIER B WINNER (Tối thiểu 3 cúp Tier B -> "{n}x B-Tier Winner")
   */
  registry.push({
    id: 'TIER_B_WINNER',
    name: 'B-Tier Winner',
    category: 'TIER_CHAMPION',
    rarity: 'Tier B',
    themeClass: 'tourma-badge-tier-b',
    iconClass: 'fa-solid fa-trophy',
    evaluate: function (teamName, context) {
      var stats = getTierWinStats(teamName, context);
      var stat = stats['B'] || { count: 0, tourneys: [] };
      var n = stat.count;
      if (n >= 3) {
        var name = n + 'x B-Tier Winner';
        return {
          id: 'TIER_B_WINNER',
          name: name,
          title: name,
          category: 'TIER_CHAMPION',
          themeClass: 'tourma-badge-tier-b',
          iconClass: 'fa-solid fa-trophy',
          rarity: 'Tier B',
          description: 'Vô địch ' + n + ' giải đấu Tier B trong chuỗi giải.',
          meta: { count: n, tier: 'B', tierTourneys: stat.tourneys }
        };
      }
      return null;
    }
  });

  /**
   * 6. TIER C WINNER (Tối thiểu 4 cúp Tier C -> "{n}x C-Tier Winner")
   */
  registry.push({
    id: 'TIER_C_WINNER',
    name: 'C-Tier Winner',
    category: 'TIER_CHAMPION',
    rarity: 'Tier C',
    themeClass: 'tourma-badge-tier-c',
    iconClass: 'fa-solid fa-trophy',
    evaluate: function (teamName, context) {
      var stats = getTierWinStats(teamName, context);
      var stat = stats['C'] || { count: 0, tourneys: [] };
      var n = stat.count;
      if (n >= 4) {
        var name = n + 'x C-Tier Winner';
        return {
          id: 'TIER_C_WINNER',
          name: name,
          title: name,
          category: 'TIER_CHAMPION',
          themeClass: 'tourma-badge-tier-c',
          iconClass: 'fa-solid fa-trophy',
          rarity: 'Tier C',
          description: 'Vô địch ' + n + ' giải đấu Tier C trong chuỗi giải.',
          meta: { count: n, tier: 'C', tierTourneys: stat.tourneys }
        };
      }
      return null;
    }
  });

  /**
   * 7. TIER D WINNER (Tối thiểu 5 cúp Tier D -> "{n}x D-Tier Winner")
   */
  registry.push({
    id: 'TIER_D_WINNER',
    name: 'D-Tier Winner',
    category: 'TIER_CHAMPION',
    rarity: 'Tier D',
    themeClass: 'tourma-badge-tier-d',
    iconClass: 'fa-solid fa-trophy',
    evaluate: function (teamName, context) {
      var stats = getTierWinStats(teamName, context);
      var stat = stats['D'] || { count: 0, tourneys: [] };
      var n = stat.count;
      if (n >= 5) {
        var name = n + 'x D-Tier Winner';
        return {
          id: 'TIER_D_WINNER',
          name: name,
          title: name,
          category: 'TIER_CHAMPION',
          themeClass: 'tourma-badge-tier-d',
          iconClass: 'fa-solid fa-trophy',
          rarity: 'Tier D',
          description: 'Vô địch ' + n + ' giải đấu Tier D trong chuỗi giải.',
          meta: { count: n, tier: 'D', tierTourneys: stat.tourneys }
        };
      }
      return null;
    }
  });

  /**
   * Helper to find all champion streaks for a team across all sub-tournaments,
   * returning the longest consecutive championship win streak.
   */
  function getLongestChampionStreak(teamName, context) {
    if (!teamName || !context) return { length: 0, tourneys: [] };

    var bestStreakTourneys = [];
    var currentStreakTourneys = [];

    // 1. Primary Source: tourneyPerformances (actual sequence of tournaments played by the team)
    var perfs = (context.tourneyPerformances || []).slice();
    if (perfs && perfs.length > 0) {
      perfs.sort(function (a, b) {
        var sA = (a.stt !== undefined && a.stt !== null) ? a.stt : 0;
        var sB = (b.stt !== undefined && b.stt !== null) ? b.stt : 0;
        return sA - sB;
      });

      for (var p = 0; p < perfs.length; p++) {
        var perf = perfs[p];
        var isChamp = (perf.achievement === "Vô Địch" || perf.achievement === "Champion") ||
                      isTeamChampOfTourney({ id: perf.id || perf.tournamentId, name: perf.name }, teamName, context);
        if (isChamp) {
          currentStreakTourneys.push({
            id: perf.id || perf.tournamentId || '',
            name: perf.name || ('Giải #' + (p + 1)),
            tier: (perf.tier || perf.tierName || 'A').toUpperCase()
          });
          if (currentStreakTourneys.length >= bestStreakTourneys.length) {
            bestStreakTourneys = currentStreakTourneys.slice();
          }
        } else {
          currentStreakTourneys = [];
        }
      }

      if (bestStreakTourneys.length >= 2) {
        return {
          length: bestStreakTourneys.length,
          tourneys: bestStreakTourneys
        };
      }
    }

    // 2. Secondary Source: Evaluate across subTournaments (ignoring unplayed/non-participated events)
    var subTourneys = context.subTournaments || window.seriesSubTournaments || [];
    if (!subTourneys || subTourneys.length === 0) {
      return { length: bestStreakTourneys.length, tourneys: bestStreakTourneys };
    }

    // Sort tournaments by index to guarantee chronological order
    var sortedSub = subTourneys.slice().sort(function (a, b) {
      var idxA = (a.index !== undefined && a.index !== null) ? a.index : (a.tournamentIndexInSeries || 0);
      var idxB = (b.index !== undefined && b.index !== null) ? b.index : (b.tournamentIndexInSeries || 0);
      return idxA - idxB;
    });

    var subBestStreak = [];
    var subCurStreak = [];

    for (var i = 0; i < sortedSub.length; i++) {
      var t = sortedSub[i];
      var won = isTeamChampOfTourney(t, teamName, context);
      if (won) {
        subCurStreak.push({
          id: t.id,
          name: t.name || ('Giải #' + (t.index || (i + 1))),
          tier: (t.tierName || t.tier || 'A').toUpperCase()
        });
        if (subCurStreak.length >= subBestStreak.length) {
          subBestStreak = subCurStreak.slice();
        }
      } else {
        // Only reset streak if the team actually played in this tournament and lost
        var teamPlayed = false;
        if (perfs && perfs.length > 0) {
          teamPlayed = perfs.some(function (pf) {
            return (pf.id === t.id || pf.tournamentId === t.id || (pf.name && pf.name === t.name));
          });
        }
        if (teamPlayed) {
          subCurStreak = [];
        }
      }
    }

    if (subBestStreak.length > bestStreakTourneys.length) {
      bestStreakTourneys = subBestStreak;
    }

    return {
      length: bestStreakTourneys.length,
      tourneys: bestStreakTourneys
    };
  }

  /**
   * 8. BACK-2-BACK (Vô địch 2 giải liên tiếp)
   */
  registry.push({
    id: 'BACK_TO_BACK',
    name: 'Back-2-Back',
    category: 'STREAK',
    rarity: 'Đặc Biệt',
    themeClass: 'tourma-badge-streak',
    iconClass: 'fa-solid fa-fire',
    description: 'Vô địch 2 giải đấu liên tiếp trong chuỗi giải.',
    evaluate: function (teamName, context) {
      var streak = getLongestChampionStreak(teamName, context);
      if (streak.length >= 2) {
        return {
          id: 'BACK_TO_BACK',
          name: 'Back-2-Back',
          title: 'Back-2-Back',
          themeClass: 'tourma-badge-streak',
          iconClass: 'fa-solid fa-fire',
          rarity: 'Đặc Biệt',
          description: 'Vô địch 2 giải đấu liên tiếp trong chuỗi giải.',
          meta: {
            count: 2,
            streakTourneys: streak.tourneys.slice(0, 2)
          }
        };
      }
      return null;
    }
  });

  /**
   * 9. WINNING STREAK (Vô địch 3+ giải liên tiếp -> "{n}x Winning Streak")
   */
  registry.push({
    id: 'WINNING_STREAK',
    name: 'Winning Streak',
    category: 'STREAK',
    rarity: 'Huyền Thoại',
    themeClass: 'tourma-badge-streak-fire',
    iconClass: 'fa-solid fa-fire-flame-curved',
    description: 'Vô địch 3 giải đấu liên tiếp trở lên trong chuỗi giải.',
    evaluate: function (teamName, context) {
      var streak = getLongestChampionStreak(teamName, context);
      if (streak.length >= 3) {
        var badgeTitle = streak.length + 'x Winning Streak';
        return {
          id: 'WINNING_STREAK',
          name: badgeTitle,
          title: badgeTitle,
          themeClass: 'tourma-badge-streak-fire',
          iconClass: 'fa-solid fa-fire-flame-curved',
          rarity: 'Huyền Thoại',
          description: 'Vô địch liên tiếp ' + streak.length + ' giải đấu trong chuỗi giải.',
          meta: {
            count: streak.length,
            streakTourneys: streak.tourneys
          }
        };
      }
      return null;
    }
  });

  /**
   * 10. PHASE 1 LEADER (Đứng đầu BXH khi kết thúc Phase 1)
   * Màu xanh lá cây (Emerald Green)
   */
  registry.push({
    id: 'PHASE_1_LEADER',
    name: 'Phase 1 #1',
    category: 'PHASE_CHAMPION',
    rarity: 'Phase 1 #1',
    themeClass: 'tourma-badge-phase-1',
    iconClass: 'fa-solid fa-gem',
    evaluate: function (teamName, context) {
      if (!teamName) return null;
      var badges = (context && Array.isArray(context.phaseBadges)) ? context.phaseBadges : null;
      if (!badges && typeof TourmaRollingStandingsEngine !== 'undefined' && TourmaRollingStandingsEngine.getPhaseWinners) {
        var pWinners = TourmaRollingStandingsEngine.getPhaseWinners(context || {});
        badges = [];
        pWinners.forEach(function (pw) {
          if (isTeamSelf(pw.teamName, teamName)) {
            badges.push(pw);
          }
        });
      }
      if (badges && badges.length > 0) {
        var phase1Badge = null;
        for (var i = 0; i < badges.length; i++) {
          if (badges[i].phase === 1) {
            phase1Badge = badges[i];
            break;
          }
        }
        if (phase1Badge) {
          var tName = phase1Badge.tourneyName || ('Giải #' + (phase1Badge.tourneyIndex || 1));
          var pts = phase1Badge.totalPts || 0;
          return {
            id: 'PHASE_1_LEADER',
            name: 'Phase 1 #1',
            title: 'Phase 1 #1',
            category: 'PHASE_CHAMPION',
            rarity: 'Phase 1 #1',
            themeClass: 'tourma-badge-phase-1',
            iconClass: 'fa-solid fa-gem',
            description: 'Đứng đầu bảng xếp hạng khi kết thúc Phase 1 (' + tName + ')' + (pts > 0 ? (' với ' + pts + ' điểm.') : '.'),
            meta: {
              phase: 1,
              tourneyName: tName,
              totalPts: pts
            }
          };
        }
      }
      return null;
    }
  });

  /**
   * 10B. PHASE 2 LEADER DYNAMIC BADGE (Đứng đầu BXH khi kết thúc Phase 2)
   * Nền hồng ngọc Ruby / Cosmic Plasma rực lửa, hiệu ứng sóng xung đa tầng và thiên thạch gia tốc
   */
  registry.push({
    id: 'PHASE_2_LEADER',
    name: 'Phase 2 #1',
    category: 'PHASE_CHAMPION',
    rarity: 'Phase 2 #1',
    themeClass: 'tourma-badge-phase-2',
    iconClass: 'fa-solid fa-meteor',
    evaluate: function (teamName, context) {
      if (!teamName) return null;
      var badges = (context && Array.isArray(context.phaseBadges)) ? context.phaseBadges : null;
      if (!badges && typeof TourmaRollingStandingsEngine !== 'undefined' && TourmaRollingStandingsEngine.getPhaseWinners) {
        var pWinners = TourmaRollingStandingsEngine.getPhaseWinners(context || {});
        badges = [];
        pWinners.forEach(function (pw) {
          if (isTeamSelf(pw.teamName, teamName)) {
            badges.push(pw);
          }
        });
      }
      if (badges && badges.length > 0) {
        var phase2Badge = null;
        for (var i = 0; i < badges.length; i++) {
          if (badges[i].phase === 2) {
            phase2Badge = badges[i];
            break;
          }
        }
        if (phase2Badge) {
          var tName = phase2Badge.tourneyName || ('Giải #' + (phase2Badge.tourneyIndex || 2));
          var pts = phase2Badge.totalPts || 0;
          return {
            id: 'PHASE_2_LEADER',
            name: 'Phase 2 #1',
            title: 'Phase 2 #1',
            category: 'PHASE_CHAMPION',
            rarity: 'Phase 2 #1',
            themeClass: 'tourma-badge-phase-2',
            iconClass: 'fa-solid fa-meteor',
            description: 'Đứng đầu bảng xếp hạng khi kết thúc Phase 2 (' + tName + ')' + (pts > 0 ? (' với ' + pts + ' điểm.') : '.'),
            meta: {
              phase: 2,
              tourneyName: tName,
              totalPts: pts
            }
          };
        }
      }
      return null;
    }
  });

  /**
   * 10C. PHASE 3 LEADER DYNAMIC BADGE (Đứng đầu BXH khi kết thúc Phase 3)
   * Nền xanh lôi thần Electric Cyan, tia sét chói lòa giáng sấm sét
   */
  registry.push({
    id: 'PHASE_3_LEADER',
    name: 'Phase 3 #1',
    category: 'PHASE_CHAMPION',
    rarity: 'Phase 3 #1',
    themeClass: 'tourma-badge-phase-3',
    iconClass: 'fa-solid fa-bolt-lightning',
    evaluate: function (teamName, context) {
      if (!teamName) return null;
      var badges = (context && Array.isArray(context.phaseBadges)) ? context.phaseBadges : null;
      if (!badges && typeof TourmaRollingStandingsEngine !== 'undefined' && TourmaRollingStandingsEngine.getPhaseWinners) {
        var pWinners = TourmaRollingStandingsEngine.getPhaseWinners(context || {});
        badges = [];
        pWinners.forEach(function (pw) {
          if (isTeamSelf(pw.teamName, teamName)) {
            badges.push(pw);
          }
        });
      }
      if (badges && badges.length > 0) {
        var phaseBadge = null;
        for (var i = 0; i < badges.length; i++) {
          if (badges[i].phase === 3) {
            phaseBadge = badges[i];
            break;
          }
        }
        if (phaseBadge) {
          var tName = phaseBadge.tourneyName || ('Giải #' + (phaseBadge.tourneyIndex || 3));
          var pts = phaseBadge.totalPts || 0;
          return {
            id: 'PHASE_3_LEADER',
            name: 'Phase 3 #1',
            title: 'Phase 3 #1',
            category: 'PHASE_CHAMPION',
            rarity: 'Phase 3 #1',
            themeClass: 'tourma-badge-phase-3',
            iconClass: 'fa-solid fa-bolt-lightning',
            description: 'Đứng đầu bảng xếp hạng khi kết thúc Phase 3 (' + tName + ')' + (pts > 0 ? (' với ' + pts + ' điểm.') : '.'),
            meta: {
              phase: 3,
              tourneyName: tName,
              totalPts: pts
            }
          };
        }
      }
      return null;
    }
  });

  /**
   * 10D. PHASE 4 LEADER DYNAMIC BADGE (Đứng đầu BXH khi kết thúc Phase 4)
   * Nền thạch anh tím Royal Amethyst, sóng hấp dẫn hố đen vũ trụ & nguyên tử lượng tử
   */
  registry.push({
    id: 'PHASE_4_LEADER',
    name: 'Phase 4 #1',
    category: 'PHASE_CHAMPION',
    rarity: 'Phase 4 #1',
    themeClass: 'tourma-badge-phase-4',
    iconClass: 'fa-solid fa-atom',
    evaluate: function (teamName, context) {
      if (!teamName) return null;
      var badges = (context && Array.isArray(context.phaseBadges)) ? context.phaseBadges : null;
      if (!badges && typeof TourmaRollingStandingsEngine !== 'undefined' && TourmaRollingStandingsEngine.getPhaseWinners) {
        var pWinners = TourmaRollingStandingsEngine.getPhaseWinners(context || {});
        badges = [];
        pWinners.forEach(function (pw) {
          if (isTeamSelf(pw.teamName, teamName)) {
            badges.push(pw);
          }
        });
      }
      if (badges && badges.length > 0) {
        var phaseBadge = null;
        for (var i = 0; i < badges.length; i++) {
          if (badges[i].phase === 4) {
            phaseBadge = badges[i];
            break;
          }
        }
        if (phaseBadge) {
          var tName = phaseBadge.tourneyName || ('Giải #' + (phaseBadge.tourneyIndex || 4));
          var pts = phaseBadge.totalPts || 0;
          return {
            id: 'PHASE_4_LEADER',
            name: 'Phase 4 #1',
            title: 'Phase 4 #1',
            category: 'PHASE_CHAMPION',
            rarity: 'Phase 4 #1',
            themeClass: 'tourma-badge-phase-4',
            iconClass: 'fa-solid fa-atom',
            description: 'Đứng đầu bảng xếp hạng khi kết thúc Phase 4 (' + tName + ')' + (pts > 0 ? (' với ' + pts + ' điểm.') : '.'),
            meta: {
              phase: 4,
              tourneyName: tName,
              totalPts: pts
            }
          };
        }
      }
      return null;
    }
  });

  /**
   * 10E. PHASE 5 LEADER DYNAMIC BADGE (Đứng đầu BXH khi kết thúc Phase 5)
   * Nền Thái Dương Hoàng Kim Solar Gold, nhật hoa bốc tỏa và Mặt Trời Tối Thượng
   */
  registry.push({
    id: 'PHASE_5_LEADER',
    name: 'Phase 5 #1',
    category: 'PHASE_CHAMPION',
    rarity: 'Phase 5 #1',
    themeClass: 'tourma-badge-phase-5',
    iconClass: 'fa-solid fa-sun',
    evaluate: function (teamName, context) {
      if (!teamName) return null;
      var badges = (context && Array.isArray(context.phaseBadges)) ? context.phaseBadges : null;
      if (!badges && typeof TourmaRollingStandingsEngine !== 'undefined' && TourmaRollingStandingsEngine.getPhaseWinners) {
        var pWinners = TourmaRollingStandingsEngine.getPhaseWinners(context || {});
        badges = [];
        pWinners.forEach(function (pw) {
          if (isTeamSelf(pw.teamName, teamName)) {
            badges.push(pw);
          }
        });
      }
      if (badges && badges.length > 0) {
        var phaseBadge = null;
        for (var i = 0; i < badges.length; i++) {
          if (badges[i].phase === 5) {
            phaseBadge = badges[i];
            break;
          }
        }
        if (phaseBadge) {
          var tName = phaseBadge.tourneyName || ('Giải #' + (phaseBadge.tourneyIndex || 5));
          var pts = phaseBadge.totalPts || 0;
          return {
            id: 'PHASE_5_LEADER',
            name: 'Phase 5 #1',
            title: 'Phase 5 #1',
            category: 'PHASE_CHAMPION',
            rarity: 'Phase 5 #1',
            themeClass: 'tourma-badge-phase-5',
            iconClass: 'fa-solid fa-sun',
            description: 'Đứng đầu bảng xếp hạng khi kết thúc Phase 5 (' + tName + ')' + (pts > 0 ? (' với ' + pts + ' điểm.') : '.'),
            meta: {
              phase: 5,
              tourneyName: tName,
              totalPts: pts
            }
          };
        }
      }
      return null;
    }
  });

  /**
   * 10F - 10J. PHASE 6 TO 10 LEADER DYNAMIC BADGES
   * Hệ thống vinh danh Phase 6 đến Phase 10 với bộ nhận diện và hiệu ứng động độc quyền:
   * Phase 6: Băng Hà Vĩnh Cửu (fa-solid fa-snowflake)
   * Phase 7: Nham Thạch Hỏa Diệm (fa-solid fa-volcano)
   * Phase 8: Rừng Già Nguyên Sinh (fa-solid fa-leaf)
   * Phase 9: Vực Sâu Đại Dương (fa-solid fa-water)
   * Phase 10: Tối Thượng Vô Cực (fa-solid fa-infinity)
   */
  var extraPhaseConfigs = [
    { phase: 6, icon: 'fa-solid fa-snowflake' },
    { phase: 7, icon: 'fa-solid fa-volcano' },
    { phase: 8, icon: 'fa-solid fa-leaf' },
    { phase: 9, icon: 'fa-solid fa-water' },
    { phase: 10, icon: 'fa-solid fa-infinity' }
  ];

  extraPhaseConfigs.forEach(function (cfg) {
    var pNum = cfg.phase;
    registry.push({
      id: 'PHASE_' + pNum + '_LEADER',
      name: 'Phase ' + pNum + ' #1',
      category: 'PHASE_CHAMPION',
      rarity: 'Phase ' + pNum + ' #1',
      themeClass: 'tourma-badge-phase-' + pNum,
      iconClass: cfg.icon,
      evaluate: function (teamName, context) {
        if (!teamName) return null;
        var badges = (context && Array.isArray(context.phaseBadges)) ? context.phaseBadges : null;
        if (!badges && typeof TourmaRollingStandingsEngine !== 'undefined' && TourmaRollingStandingsEngine.getPhaseWinners) {
          var pWinners = TourmaRollingStandingsEngine.getPhaseWinners(context || {});
          badges = [];
          pWinners.forEach(function (pw) {
            if (isTeamSelf(pw.teamName, teamName)) {
              badges.push(pw);
            }
          });
        }
        if (badges && badges.length > 0) {
          var phaseBadge = null;
          for (var i = 0; i < badges.length; i++) {
            if (badges[i].phase === pNum) {
              phaseBadge = badges[i];
              break;
            }
          }
          if (phaseBadge) {
            var tName = phaseBadge.tourneyName || ('Giải #' + (phaseBadge.tourneyIndex || pNum));
            var pts = phaseBadge.totalPts || 0;
            return {
              id: 'PHASE_' + pNum + '_LEADER',
              name: 'Phase ' + pNum + ' #1',
              title: 'Phase ' + pNum + ' #1',
              category: 'PHASE_CHAMPION',
              rarity: 'Phase ' + pNum + ' #1',
              themeClass: 'tourma-badge-phase-' + pNum,
              iconClass: cfg.icon,
              description: 'Đứng đầu bảng xếp hạng khi kết thúc Phase ' + pNum + ' (' + tName + ')' + (pts > 0 ? (' với ' + pts + ' điểm.') : '.'),
              meta: {
                phase: pNum,
                tourneyName: tName,
                totalPts: pts
              }
            };
          }
        }
        return null;
      }
    });
  });

  /**
   * 11. RUNNER_UP (Vua Về Nhì / Runner-Up)
   * Điều kiện: Vào tối thiểu 5 trận chung kết, và số lần về nhì nhiều hơn số lần vô địch
   * finalsCount >= 5 && runnerUpCount > champCount (Badge tĩnh)
   */
  registry.push({
    id: 'RUNNER_UP',
    name: 'Runner-Up',
    category: 'FINALS_MILESTONE',
    rarity: 'Chuyên Gia',
    themeClass: 'tourma-badge-runner-up',
    iconClass: 'fa-solid fa-medal',
    evaluate: function (teamName, context) {
      if (!teamName) return null;
      var m = getTeamTournamentMilestones(teamName, context);
      if (m.finalsCount >= 5 && m.runnerUpCount > m.champCount) {
        return {
          id: 'RUNNER_UP',
          name: 'Runner-Up',
          title: 'Runner-Up',
          category: 'FINALS_MILESTONE',
          rarity: 'Chuyên Gia',
          themeClass: 'tourma-badge-runner-up',
          iconClass: 'fa-solid fa-medal',
          description: 'Góp mặt trong ' + m.finalsCount + ' trận chung kết với ' + m.runnerUpCount + ' lần á quân (nhiều hơn ' + m.champCount + ' lần vô địch).',
          meta: {
            finalsCount: m.finalsCount,
            runnerUpCount: m.runnerUpCount,
            champCount: m.champCount,
            runnerUpTourneys: m.runnerUpTourneys,
            finalTourneys: m.finalTourneys,
            tourneyName: m.runnerUpCount + ' lần á quân / ' + m.finalsCount + ' trận chung kết'
          }
        };
      }
      return null;
    }
  });

  /**
   * 12. VETERAN (Kỳ Cựu Chung Kết)
   * Điều kiện: Vào tối thiểu 7 trận chung kết
   * finalsCount >= 7 (Badge tĩnh)
   */
  registry.push({
    id: 'VETERAN',
    name: 'Veteran',
    category: 'FINALS_MILESTONE',
    rarity: 'Kỳ Cựu',
    themeClass: 'tourma-badge-veteran',
    iconClass: 'fa-solid fa-award',
    evaluate: function (teamName, context) {
      if (!teamName) return null;
      var m = getTeamTournamentMilestones(teamName, context);
      if (m.finalsCount >= 7) {
        return {
          id: 'VETERAN',
          name: 'Veteran',
          title: 'Veteran',
          category: 'FINALS_MILESTONE',
          rarity: 'Kỳ Cựu',
          themeClass: 'tourma-badge-veteran',
          iconClass: 'fa-solid fa-award',
          description: 'Góp mặt trong ' + m.finalsCount + ' trận chung kết (' + m.champCount + ' Vô Địch, ' + m.runnerUpCount + ' Á Quân).',
          meta: {
            finalsCount: m.finalsCount,
            champCount: m.champCount,
            runnerUpCount: m.runnerUpCount,
            finalTourneys: m.finalTourneys,
            tourneyName: m.finalsCount + ' lần vào Chung Kết'
          }
        };
      }
      return null;
    }
  });

  /**
   * 13. PODIUM (Bậc Thềm Vinh Quang)
   * Điều kiện: Tối thiểu 10 lần vào bán kết
   * top4Count >= 10 (Badge tĩnh)
   */
  registry.push({
    id: 'PODIUM',
    name: 'Podium',
    category: 'PODIUM_MILESTONE',
    rarity: 'Ưu Tú',
    themeClass: 'tourma-badge-podium',
    iconClass: 'fa-solid fa-ranking-star',
    evaluate: function (teamName, context) {
      if (!teamName) return null;
      var m = getTeamTournamentMilestones(teamName, context);
      if (m.top4Count >= 10) {
        return {
          id: 'PODIUM',
          name: 'Podium',
          title: 'Podium',
          category: 'PODIUM_MILESTONE',
          rarity: 'Ưu Tú',
          themeClass: 'tourma-badge-podium',
          iconClass: 'fa-solid fa-ranking-star',
          description: 'Lọt vào bán kết ' + m.top4Count + ' lần trong chuỗi giải.',
          meta: {
            top4Count: m.top4Count,
            semiCount: m.semiCount,
            finalsCount: m.finalsCount,
            top4Tourneys: m.top4Tourneys,
            tourneyName: m.top4Count + ' lần vào Bán Kết'
          }
        };
      }
      return null;
    }
  });

  // =========================================================================
  // BADGE ENGINE PUBLIC API
  // =========================================================================
  var TeamBadgeEngine = {

    registerBadge: function (badgeDef) {
      if (badgeDef && badgeDef.id && typeof badgeDef.evaluate === 'function') {
        registry.push(badgeDef);
      }
    },

    evaluateTeamBadges: function (teamName, context) {
      if (!teamName) return [];
      var earnedBadges = [];
      registry.forEach(function (badgeDef) {
        try {
          var result = badgeDef.evaluate(teamName, context || {});
          if (result) {
            if (Array.isArray(result)) {
              result.forEach(function (item) {
                earnedBadges.push(Object.assign({}, badgeDef, item));
              });
            } else {
              earnedBadges.push(Object.assign({}, badgeDef, result));
            }
          }
        } catch (err) {
          console.warn('[TeamBadgeEngine] Error evaluating badge ' + badgeDef.id, err);
        }
      });
      return earnedBadges;
    },

    renderBadges: function (containerElementOrId, teamName, context) {
      var container = (typeof containerElementOrId === 'string') 
        ? document.getElementById(containerElementOrId) 
        : containerElementOrId;

      if (!container) return;
      var existingObserver = profileBadgeObservers.get(container);
      if (existingObserver) {
        existingObserver.disconnect();
        profileBadgeObservers.delete(container);
      }

      // Clear caches on each render to prevent cross-team contamination
      champOfTourneyCache = {};
      storageDataCache = {};

      var earned = this.evaluateTeamBadges(teamName, context);

      if (earned.length === 0) {
        container.innerHTML = '';
        return;
      }

      var html = '';
      earned.forEach(function (b) {
        var tourneyName = (b.meta && b.meta.tourneyName) ? b.meta.tourneyName : '';
        var iconClass = b.iconClass || 'fa-solid fa-trophy';
        var isDefending = (b.id === 'DEFENDING_CHAMPION' || (b.themeClass && b.themeClass.indexOf('defending') !== -1));

        var circuitSvg = isDefending ? (
          '<svg class="tourma-badge-svg-border" aria-hidden="true">' +
            '<defs>' +
              '<linearGradient id="defendingBeamGrad" x1="0%" y1="0%" x2="100%" y2="100%">' +
                '<stop offset="0%" stop-color="#facc15" stop-opacity="0.1" />' +
                '<stop offset="40%" stop-color="#fde047" stop-opacity="0.7" />' +
                '<stop offset="85%" stop-color="#ffffff" stop-opacity="1" />' +
                '<stop offset="100%" stop-color="#ffffff" stop-opacity="1" />' +
              '</linearGradient>' +
            '</defs>' +
            '<rect x="0.75" y="0.75" width="calc(100% - 1.5px)" height="calc(100% - 1.5px)" rx="13.25" ry="13.25" fill="none" stroke="url(#defendingBeamGrad)" stroke-width="1.5" stroke-linecap="round" pathLength="100" class="defending-beam-stroke" />' +
          '</svg>'
        ) : '';

        var phaseShine = '';
        if (b.themeClass && b.themeClass.indexOf('phase-') !== -1) {
          var pMatch = b.themeClass.match(/phase-(\d+)/);
          if (pMatch && pMatch[1]) {
            phaseShine = '<span class="phase' + pMatch[1] + '-shine-fx" aria-hidden="true"></span>';
          }
        } else if (b.id && b.id.indexOf('PHASE_') === 0) {
          var pIdMatch = b.id.match(/PHASE_(\d+)_/);
          if (pIdMatch && pIdMatch[1]) {
            phaseShine = '<span class="phase' + pIdMatch[1] + '-shine-fx" aria-hidden="true"></span>';
          }
        }

        var footerText = '';
        if (b.meta && b.meta.phase) {
          var pName = b.meta.tourneyName ? (': <strong>' + b.meta.tourneyName + '</strong>') : '';
          var pPts = b.meta.totalPts ? (' (' + b.meta.totalPts + ' điểm)') : '';
          footerText = '<div class="tourma-badge-tooltip-footer"><i class="' + iconClass + '"></i> Hạng 1 BXH kết thúc Phase ' + b.meta.phase + pName + pPts + '</div>';
        } else if (b.id === 'RUNNER_UP') {
          if (b.meta && b.meta.runnerUpTourneys && b.meta.runnerUpTourneys.length > 0) {
            var ruHtml = b.meta.runnerUpTourneys.map(function(t) {
              var tName = t.name || t;
              return '<span class="streak-tourney-item"><i class="fa-solid fa-medal"></i> ' + tName + '</span>';
            }).join('');
            footerText = '<div class="tourma-badge-tooltip-footer streak-footer">' +
              '<div class="streak-footer-title"><i class="fa-solid fa-medal"></i> Các giải đạt Á Quân (' + (b.meta.runnerUpCount || b.meta.runnerUpTourneys.length) + '/' + (b.meta.finalsCount || 0) + ' CK):</div>' +
              '<div class="streak-tourney-list">' + ruHtml + '</div>' +
            '</div>';
          } else {
            footerText = '<div class="tourma-badge-tooltip-footer"><i class="fa-solid fa-medal"></i> ' + (b.meta.runnerUpCount || 0) + ' lần á quân / ' + (b.meta.finalsCount || 0) + ' trận chung kết</div>';
          }
        } else if (b.id === 'VETERAN') {
          if (b.meta && b.meta.finalTourneys && b.meta.finalTourneys.length > 0) {
            var fnHtml = b.meta.finalTourneys.map(function(t) {
              var tName = t.name || t;
              var suffix = t.isChamp ? ' (VĐ)' : (t.isRunnerUp ? ' (Nhì)' : '');
              return '<span class="streak-tourney-item"><i class="fa-solid fa-award"></i> ' + tName + suffix + '</span>';
            }).join('');
            footerText = '<div class="tourma-badge-tooltip-footer streak-footer">' +
              '<div class="streak-footer-title"><i class="fa-solid fa-award"></i> Các giải vào Chung Kết (' + (b.meta.finalsCount || b.meta.finalTourneys.length) + ' trận):</div>' +
              '<div class="streak-tourney-list">' + fnHtml + '</div>' +
            '</div>';
          } else {
            footerText = '<div class="tourma-badge-tooltip-footer"><i class="fa-solid fa-award"></i> Đã thi đấu ' + (b.meta.finalsCount || 0) + ' trận chung kết (' + (b.meta.champCount || 0) + ' Cúp, ' + (b.meta.runnerUpCount || 0) + ' Nhì)</div>';
          }
        } else if (b.id === 'PODIUM') {
          if (b.meta && b.meta.top4Tourneys && b.meta.top4Tourneys.length > 0) {
            var top4Html = b.meta.top4Tourneys.map(function(t) {
              var tName = t.name || t;
              return '<span class="streak-tourney-item"><i class="fa-solid fa-ranking-star"></i> ' + tName + '</span>';
            }).join('');
            footerText = '<div class="tourma-badge-tooltip-footer streak-footer">' +
              '<div class="streak-footer-title"><i class="fa-solid fa-ranking-star"></i> Các giải vào Bán Kết trở lên (' + (b.meta.top4Count || b.meta.top4Tourneys.length) + ' lần):</div>' +
              '<div class="streak-tourney-list">' + top4Html + '</div>' +
            '</div>';
          } else {
            footerText = '<div class="tourma-badge-tooltip-footer"><i class="fa-solid fa-ranking-star"></i> ' + (b.meta.top4Count || 0) + ' lần vào bán kết trở lên</div>';
          }
        } else if (b.meta && b.meta.streakTourneys && b.meta.streakTourneys.length > 0) {
          var itemsHtml = b.meta.streakTourneys.map(function(t) {
            var tName = t.name || t;
            var tTier = t.tier ? (' (' + t.tier + ')') : '';
            return '<span class="streak-tourney-item"><i class="fa-solid fa-trophy"></i> ' + tName + tTier + '</span>';
          }).join('');
          footerText = '<div class="tourma-badge-tooltip-footer streak-footer">' +
            '<div class="streak-footer-title"><i class="fa-solid fa-fire"></i> Các giải đã vô địch:</div>' +
            '<div class="streak-tourney-list">' + itemsHtml + '</div>' +
          '</div>';
        } else if (b.category === 'TIER_CHAMPION' && b.meta && b.meta.tier) {
          if (b.meta.tierTourneys && b.meta.tierTourneys.length > 0) {
            var tItemsHtml = b.meta.tierTourneys.map(function(t) {
              var tName = t.name || t;
              return '<span class="streak-tourney-item"><i class="fa-solid fa-trophy"></i> ' + tName + '</span>';
            }).join('');
            footerText = '<div class="tourma-badge-tooltip-footer streak-footer">' +
              '<div class="streak-footer-title"><i class="fa-solid fa-trophy"></i> Các giải đã vô địch (Tier ' + b.meta.tier + '):</div>' +
              '<div class="streak-tourney-list">' + tItemsHtml + '</div>' +
            '</div>';
          } else {
            footerText = '<div class="tourma-badge-tooltip-footer"><i class="fa-solid fa-award"></i> Danh hiệu vô địch Tier ' + b.meta.tier + ' (' + b.meta.count + ' cúp)</div>';
          }
        } else if (b.id === 'INAUGURAL_CHAMPION' && (b.meta && b.meta.tourneyName || tourneyName)) {
          var inName = (b.meta && b.meta.tourneyName) ? b.meta.tourneyName : tourneyName;
          var inTier = (b.meta && b.meta.tier) ? (' (Tier ' + b.meta.tier + ')') : '';
          footerText = '<div class="tourma-badge-tooltip-footer"><i class="fa-solid fa-crown"></i> Vô địch giải mở màn: <strong>' + inName + '</strong>' + inTier + '</div>';
        } else if (b.id === 'DEFENDING_CHAMPION' && (b.meta && b.meta.tourneyName || tourneyName)) {
          var defName = (b.meta && b.meta.tourneyName) ? b.meta.tourneyName : tourneyName;
          var defTier = (b.meta && b.meta.tier) ? (' (Tier ' + b.meta.tier + ')') : '';
          footerText = '<div class="tourma-badge-tooltip-footer"><i class="fa-solid fa-shield-halved"></i> Đương kim vô địch: <strong>' + defName + '</strong>' + defTier + '</div>';
        } else if (tourneyName) {
          footerText = '<div class="tourma-badge-tooltip-footer"><i class="fa-solid fa-trophy"></i> Vô địch ' + tourneyName + '</div>';
        }

        html += '<div class="tourma-badge-pill ' + (b.themeClass || 'tourma-badge-gold') + '" tabindex="0">' +
          circuitSvg +
          phaseShine +
          '<i class="' + iconClass + ' badge-icon"></i>' +
          '<span class="tourma-badge-name">' + b.name + '</span>' +
          '<!-- Tooltip on Hover -->' +
          '<div class="tourma-badge-tooltip">' +
            '<div class="tourma-badge-tooltip-header">' +
              '<span class="tourma-badge-tooltip-title"><i class="' + iconClass + '"></i> ' + b.name + '</span>' +
              '<span class="tourma-badge-tooltip-rarity">' + (b.rarity || 'Đặc Biệt') + '</span>' +
            '</div>' +
            '<div class="tourma-badge-tooltip-desc">' + b.description + '</div>' +
            footerText +
          '</div>' +
        '</div>';
      });

      container.innerHTML = html;

      // Smart boundary-aware tooltip alignment (prevents screen edge overflow)
      var pills = container.querySelectorAll('.tourma-badge-pill');
      if (container.classList.contains('team-profile-badges-top')) balanceProfileBadges(container, pills);
      pills.forEach(function (pill) {
        var tooltip = pill.querySelector('.tourma-badge-tooltip');
        if (!tooltip) return;

        if (pill.hasAttribute('title')) pill.removeAttribute('title');
        var elTitles = pill.querySelectorAll('[title]');
        elTitles.forEach(function (el) { el.removeAttribute('title'); });

        function checkPosition() {
          var pillRect = pill.getBoundingClientRect();
          var windowWidth = window.innerWidth || document.documentElement.clientWidth;
          var tooltipWidth = tooltip.offsetWidth > 0 ? tooltip.offsetWidth : 260;

          if (pill.closest('.team-profile-badges-top')) {
            var left = Math.max(16, Math.min(pillRect.left, windowWidth - tooltipWidth - 16));
            var arrow = Math.max(6, Math.min(pillRect.left + pillRect.width / 2 - left - 6, tooltipWidth - 18));
            tooltip.style.setProperty('--badge-tooltip-left', (left - pillRect.left) + 'px');
            tooltip.style.setProperty('--badge-tooltip-arrow', arrow + 'px');
            return;
          }
          var overflowsRight = (pillRect.left + tooltipWidth > windowWidth - 16);

          if (overflowsRight) {
            tooltip.classList.add('align-right');
            tooltip.classList.remove('align-left');
            tooltip.style.left = 'auto';
            tooltip.style.right = '0px';
          } else {
            tooltip.classList.remove('align-right');
            tooltip.classList.add('align-left');
            tooltip.style.left = '0px';
            tooltip.style.right = 'auto';
          }
        }

        pill.addEventListener('mouseenter', checkPosition);
        pill.addEventListener('focus', checkPosition);
        pill.addEventListener('touchstart', checkPosition, { passive: true });
      });
    }
  };

  return TeamBadgeEngine;
}));
