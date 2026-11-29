(() => {
    "use strict";

    const id = name => document.getElementById(name);
    const apiBaseUrl = location.origin;

    const axes = [
        ["c_ax", "acel_x"],
        ["c_ay", "acel_y"],
        ["c_az", "acel_z"],
        ["c_gx", "gyro_x"],
        ["c_gy", "gyro_y"],
        ["c_gz", "gyro_z"]
    ];
    const predictionCategories = ["idle", "braking", "coasting", "accelerating", "cruising"];
    const predictionY = new Map(
        predictionCategories.map((category, index) => [category, index])
    );

    // Load Elements
    const els = {
        backBtn: id("backToDashboard"),
        refreshBtn: id("refreshConnections"),
        loadingCard: id("loadingCard"),
        sessionsContainer: id("sessionsContainer"),
        sessionGraphsCard: document.querySelector(".sessionGraphsCard"),
        fileNameEl: id("fileNameGraphs"),
        dateRangeEl: id("dateRangeGraphs"),
        downloadBtn: id("downloadBtn"),
        predictionPlot: id("predictionPlot")
    };

    let logsData = [];
    let selectedSession = null;
    let chartsByAxis = {};
    let timestampsByAxis = {};

    async function fetchLogs() {
        try {
            const response = await fetch(`${apiBaseUrl}/logs`);
            if (!response.ok) {
                throw new Error(`HTTP ${response.status}`);
            }
            logsData = await response.json();

            renderSessionsList();
            id("sessionsCount").textContent = `${logsData.count} session(s) found`;
        } catch (error) {
            console.error("Failed to load logs:", error);
            id("sessionsCount").textContent = "Error loading sessions";
            els.loadingCard.querySelector("p").textContent = `Failed to load graph data: ${error.message}`;
            els.loadingCard.style.display = "block";
        }
    }

    function renderSessionsList() {
        const container = els.sessionsContainer;
        container.innerHTML = "";

        if (!logsData?.logs || logsData.logs.length === 0) {
            container.innerHTML = `
                <div class="hint no-sessions">
                No sessions available.
                </div>
            `;
            return;
        }

        logsData.logs.forEach((log, index) => {
            const card = document.createElement("div");
            card.className = "sessionCard";
            card.dataset.selected = "false";
            const sessionId = log.sessionId || "Unknown file";
            card.innerHTML = `
                <div class="sessionCardName">Session ${index + 1}</div>
                <div class="sessionCardSize">${sessionId}</div>
            `;
            card.addEventListener("click", () => {
                selectSession(log, card);
            });
            container.appendChild(card);
        });
    }

    els.backBtn.addEventListener("click", () => {
        window.location.href = "/";
    });

    els.refreshBtn.addEventListener("click", fetchLogs);

    fetchLogs();
})();