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

    async function selectSession(log, card) {
        document.querySelectorAll(".sessionCard").forEach(sessionCard => {
            sessionCard.dataset.selected = "false";
        });
        card.dataset.selected = "true";

        selectedSession = log;
        els.loadingCard.style.display = "none";

        try {
            await loadChartData(selectedSession);
        } catch (error) {
            console.error("Failed to load chart data:", error);
            els.loadingCard.querySelector("p").textContent = `Error loading session: ${error.message}`;
            els.loadingCard.style.display = "block";
            els.sessionGraphsCard.style.display = "none";
        }
    }

    async function loadChartData(session) {
        const csvUrl = `${apiBaseUrl}/logs/${encodeURIComponent(session.sessionId)}`;

        try {
            const response = await fetch(csvUrl);
            if (!response.ok) {
                throw new Error(`HTTP ${response.status}`);
            }

            const csvText = await response.text();
            const parsedData = parseCSVToJSON(csvText);
            renderCharts(parsedData);
        } catch (error) {
            console.error("Failed to load CSV:", error);
            throw error;
        }
    }

    function parseCSVToJSON(csvText) {
        const lines = csvText.trim().split("\n");
        const headers = lines[0].split(",").map(header => header.trim());
        const expectedColumns = [
            "timestamp",
            "acel_x",
            "acel_y",
            "acel_z",
            "gyro_x",
            "gyro_y",
            "gyro_z",
            "prediction"
        ];

        return lines
            .slice(1)
            .filter(line => line.trim())
            .map(line => {
                const values = line.split(",").map(value => value.trim());
                const dataPoint = {};

                headers.forEach((header, index) => {
                    const value = values[index]?.trim() ?? "";

                    if (!expectedColumns.includes(header)) {
                        return;
                    }

                    if (header === "timestamp") {
                        try {
                            const date = new Date(value);
                            if (Number.isNaN(date.getTime())) {
                                throw new Error("Invalid timestamp");
                            }
                            dataPoint.timestamp = date.toISOString();
                        } catch {
                            dataPoint.timestamp = value;
                        }
                    } else if (header === "prediction") {
                        dataPoint.prediction = value;
                    } else {
                        const numericValue = parseFloat(value);
                        dataPoint[header] = Number.isFinite(numericValue) ? numericValue : null;
                    }
                });

                return dataPoint;
            })
            .filter(point => Object.keys(point).length > 0);
    }

    function renderCharts(data) {
        chartsByAxis = {};
        timestampsByAxis = {};

        axes.forEach(([elId, key]) => {
            const canvas = document.getElementById(elId);
            if (!canvas) {
                return;
            }

            const validPoints = data.filter(point =>
                typeof point[key] === "number" &&
                Number.isFinite(point[key]) &&
                !Number.isNaN(new Date(point.timestamp).getTime())
            );
            const values = validPoints.map(point => point[key]);
            const timePoints = validPoints.map(point => new Date(point.timestamp).getTime() / 1000);

            if (values.length < 2) {
                const chip = document.querySelector(`#${elId} .chip`);
                if (chip) {
                    chip.textContent = "—";
                }
                canvas.style.display = "none";
                return;
            }

            chartsByAxis[key] = values;
            timestampsByAxis[key] = timePoints;

            const chipEl = document.querySelector(`#${elId} .chip`);
            if (chipEl) {
                chipEl.textContent = values[values.length - 1]?.toFixed(3) ?? "—";
            }

            id("lastTsGraphs").textContent =
                `last: ${data[data.length - 1]?.timestamp || new Date().toLocaleTimeString()}`;
            canvas.style.display = "block";
        });

        if (els.sessionGraphsCard) {
            els.sessionGraphsCard.style.display = "block";
        }
        if (els.fileNameEl) {
            els.fileNameEl.textContent = selectedSession?.fileName || "—";
        }
        const validDates = data
            .map(point => new Date(point.timestamp))
            .filter(date => !Number.isNaN(date.getTime()));
        if (validDates.length && els.dateRangeEl) {
            const first = validDates[0].toLocaleString();
            const last = validDates[validDates.length - 1].toLocaleString();
            els.dateRangeEl.textContent = first === last ? first : `${first} - ${last}`;
        } else if (els.dateRangeEl) {
            els.dateRangeEl.textContent = "—";
        }

        if (typeof Plotly === "undefined") {
            console.warn("Plotly.js not found - skip chart rendering");
            return;
        }

        setTimeout(() => {
            axes.forEach(([elId, key]) => {
                const canvas = document.getElementById(elId);
                if (!canvas || !data.length) {
                    return;
                }

                const values = chartsByAxis[key];
                const timePoints = timestampsByAxis[key] || [];
                const count = values.length;

                if (count < 2) {
                    canvas.style.display = "none";
                    return;
                }

                const pointsByTime = new Map();
                timePoints.forEach((time, index) => {
                    pointsByTime.set(time, values[index]);
                });
                const finalX = [...pointsByTime.keys()]
                    .slice(-50)
                    .map(time => time.toFixed(3));
                const finalY = [...pointsByTime.values()].slice(-50);

                if (finalY.length === 0) {
                    canvas.style.display = "none";
                    return;
                }

                const layout = getChartLayout(key, values.slice(-50));
                Plotly.newPlot(
                    elId,
                    [{
                        x: finalX,
                        y: finalY,
                        mode: "lines",
                        type: "scatter",
                        line: { color: getAxisColor(key) }
                    }],
                    layout,
                    { displayModeBar: false }
                );
            });

            renderPredictionChart(data);
        }, 50);
    }

    function getChartLayout(axis, values) {
        const min = Math.min(...values);
        const max = Math.max(...values);
        const range = max - min || 1;
        const zeroInRange = min <= 0 && max >= 0;

        return {
            margin: { t: 8, b: 32, l: 24, r: 4 },
            font: { size: 10 },
            paper_bgcolor: "rgba(11, 16, 32, 1)",
            plot_bgcolor: "rgba(0, 0, 0, 0.15)",
            xaxis: {
                title: "",
                tickfont: { size: 8 },
                gridcolor: "rgba(255, 255, 255, 0.1)",
                zerolinecolor: "rgba(255, 255, 255, 0.2)"
            },
            yaxis: {
                title: axis === "acel_z" ? "" : "",
                tickfont: { size: 8 },
                gridcolor: "rgba(255, 255, 255, 0.1)",
                zerolinecolor: zeroInRange ? "rgba(255, 255, 255, 0.2)" : "",
                range: [min - range * 0.05, max + range * 0.05]
            },
            showlegend: false
        };
    }

    // Colour matched with the same colours as the MobileApp
    // Each X,Y,Z axis is a complimentary colour of the other
    function getAxisColor(axis) {
        const colors = {
            "acel_x": "#FF383C",
            "acel_y": "#FF8D28",
            "acel_z": "#FFCC00",
            "gyro_x": "#34C759",
            "gyro_y": "#0088FF",
            "gyro_z": "#CB30E0",
            "prediction": "#00C3D0"
        };
        return colors[axis] || "#ffffff";
    }

    function renderPredictionChart(data) {
        const container = els.predictionPlot;
        const validPoints = data.map(point => {
            const time = new Date(point.timestamp);
            const category = typeof point.prediction === "string"
                ? point.prediction.trim().toLowerCase()
                : "";
            return { time, category, y: predictionY.get(category) };
        }).filter(point => (
            !Number.isNaN(point.time.getTime()) &&
            point.y !== undefined
        ));

        if (validPoints.length < 2) {
            container.style.display = "none";
            return;
        }

        container.style.display = "block";
        Plotly.newPlot(
            container,
            [{
                x: validPoints.map(point => point.time.toISOString()),
                y: validPoints.map(point => point.y),
                customdata: validPoints.map(point => point.category),
                mode: "lines",
                type: "scatter",
                line: { color: getAxisColor("prediction"), shape: "hv", width: 2 },
                hovertemplate: "%{x|%Y-%m-%d %H:%M:%S}<br>Prediction: %{customdata}<extra></extra>"
            }],
            {
                margin: { t: 16, b: 38, l: 108, r: 18 },
                font: {
                    family: "-apple-system, BlinkMacSystemFont, sans-serif",
                    size: 12,
                    color: "rgba(225, 232, 241, 0.8)"
                },
                paper_bgcolor: "rgba(11, 16, 32, 1)",
                plot_bgcolor: "rgba(0, 0, 0, 0.15)",
                xaxis: {
                    type: "date",
                    tickformat: "%H:%M:%S",
                    tickfont: { size: 12, color: "rgba(225, 232, 241, 0.7)" },
                    gridcolor: "rgba(255, 255, 255, 0.08)",
                    showline: false,
                    showticklabels: true,
                    ticks: "",
                    zeroline: false
                },
                yaxis: {
                    tickmode: "array",
                    tickvals: predictionCategories.map((_, index) => index),
                    ticktext: predictionCategories,
                    range: [-0.5, predictionCategories.length - 0.5],
                    tickfont: { size: 12, color: "rgba(225, 232, 241, 0.8)" },
                    gridcolor: "rgba(255, 255, 255, 0.12)",
                    showline: false,
                    ticks: "",
                    zeroline: false
                },
                showlegend: false
            },
            { displayModeBar: false }
        );
    }

    els.downloadBtn.addEventListener("click", () => {
        if (selectedSession && selectedSession.downloadUrl) {
            window.location.href = selectedSession.downloadUrl;
        }
    });

    els.backBtn.addEventListener("click", () => {
        window.location.href = "/";
    });

    els.refreshBtn.addEventListener("click", fetchLogs);

    fetchLogs();
})();