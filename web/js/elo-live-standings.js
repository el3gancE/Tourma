(() => {
    const table = document.querySelector('[data-elo-live-url]');
    if (!table) return;

    let refreshing = false;

    async function refresh() {
        if (document.hidden || refreshing) return;
        refreshing = true;
        try {
            const response = await fetch(table.dataset.eloLiveUrl, { cache: 'no-store' });
            if (!response.ok) return;
            const next = document.createElement('table');
            next.innerHTML = await response.text();
            const rows = next.tBodies[0];
            const current = table.tBodies[0];
            if (rows && current && rows.innerHTML !== current.innerHTML) current.replaceWith(rows);
        } catch (error) {
            // Keep the current standings visible and retry after the next interval.
        } finally {
            refreshing = false;
        }
    }

    window.setInterval(refresh, 5000);
    document.addEventListener('visibilitychange', refresh);
    window.addEventListener('pageshow', refresh);
})();