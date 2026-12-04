const assert = require('node:assert/strict');
global.window = {};
require('../web/js/round-robin-algorithm.js');
const rank = window.TourmaRoundRobinAlgorithm.calculateStandings;
const names = ['Alpha', 'Beta', 'Gamma', 'Delta'];
function matches(games) {
    return Object.fromEntries(games.map(([a,b,x,y],i) => [i, {
        status:'COMPLETED', team1:{name:names[a],score:x}, team2:{name:names[b],score:y}
    }]));
}
// A cyclic three-way tie must fall back deterministically to alphabet, regardless of seed.
assert.deepEqual(rank(['Gamma','Beta','Alpha'], matches([[0,1,1,0],[1,2,1,0],[0,2,0,1]]))
    .map(r=>r.team), ['Alpha','Beta','Gamma']);
assert.deepEqual(rank([{name:'Beta',seed:1},{name:'Alpha',seed:99}], {}).map(r=>r.team), ['Alpha','Beta']);
// Exercise real complete schedules and verify head-to-head outranks total scored.
let seed=3, fixture;
const random=()=>{seed=(seed*1664525+1013904223)>>>0;return seed%5;};
for(let trial=0;trial<50000 && !fixture;trial++) {
    const games=[];
    for(let a=0;a<4;a++) for(let b=a+1;b<4;b++) games.push([a,b,random(),random()]);
    const rows=rank(names,matches(games));
    const a=rows.find(r=>r.team==='Alpha'), b=rows.find(r=>r.team==='Beta');
    if(a.points===b.points && a.goalDifference===b.goalDifference && a.goalsFor<b.goalsFor
        && games[0][2]>games[0][3] && rows.filter(r=>r.points===a.points && r.goalDifference===a.goalDifference).length===2) {
        assert.ok(rows.indexOf(a)<rows.indexOf(b)); fixture=games;
    }
}
assert.ok(fixture, 'Expected a complete schedule exercising head-to-head');
const rows=rank(names,matches(fixture),{winPoints:5,drawPoints:2,lossPoints:1});
for(const row of rows) assert.equal(row.points,row.won*5+row.drawn*2+row.lost);
console.log('RR frontend: cycle, alphabet, head-to-head, custom scoring passed');

for (let count = 2; count <= 24; count++) {
    const teams = Array.from({length: count}, (_, index) => 'Team ' + (index + 1));
    const {rounds} = window.TourmaRoundRobinAlgorithm.generateRoundRobin(teams, {legsCount: 2});
    const firstLeg = new Map();
    for (const leg of [1, 2]) {
        const sides = new Map(teams.map(team => [team, []]));
        const pairs = new Set();
        for (const round of rounds.filter(round => round.legNumber === leg)) {
            assert.equal(round.matches.length, Math.floor(count / 2));
            const played = new Set();
            for (const match of round.matches) {
                const home = match.team1.name;
                const away = match.team2.name;
                assert.ok(!played.has(home) && !played.has(away));
                played.add(home);
                played.add(away);
                const key = [home, away].sort().join('|');
                assert.ok(!pairs.has(key));
                pairs.add(key);
                if (leg === 1) firstLeg.set(key, home);
                else assert.equal(firstLeg.get(key), away);
                sides.get(home).push('H');
                sides.get(away).push('A');
            }
        }
        assert.equal(pairs.size, count * (count - 1) / 2);
        for (const sequence of sides.values()) {
            const homeGames = sequence.filter(side => side === 'H').length;
            assert.ok(Math.abs(2 * homeGames - sequence.length) <= 1);
            assert.doesNotMatch(sequence.join(''), /HHH|AAA/);
        }
    }
}
console.log('RR fixtures: balanced home/away, at most two in a row per leg, reversed return fixtures');
