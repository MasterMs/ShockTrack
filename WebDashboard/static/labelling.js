(() => {
    "use strict";

    const id = name => document.getElementById(name);

    const predictionCategories = ["idle", "braking", "coasting", "accelerating", "cruising"];
    const sensorColumns = ["acel_x", "acel_y", "acel_z", "gyro_x", "gyro_y", "gyro_z"];
    const masterColumns = [
        "session_id", "source_file", "sample_index", "timestamp", "elapsed_seconds",
        ...sensorColumns, "primary_label", "motion_label", "road_label", "engine_label",
        "intensity_label", "annotation_scope", "split_group", "train_motion_5class",
        "train_road_2class", "train_engine_2class", "label_source"
    ];
    const els = {
        sessionsCount: id("sessionsCount"),
        sessionsContainer: id("sessionsContainer"),
        selectedGraphs: id("selectedGraphs"),
        selectionSummary: id("selectionSummary"),
        generateButton: id("generateMaster"),
        generateStatus: id("generateStatus"),
        refreshButton: id("refreshConnections")
    };

    let sessions = [];
    let selectedIds = [];
    const entries = new Map();
    const resizeObserver = typeof ResizeObserver === "undefined"
        ? null
        : new ResizeObserver(observed => {
            observed.forEach(({ target }) => {
                const entry = entries.get(target.dataset.sessionId);
                if (entry?.status === "loaded") drawChart(target, entry);
            });
        });

    async function fetchSessions() {
        els.refreshButton.disabled = true;
        els.sessionsCount.textContent = "Loading sessions...";
        try {
            const response = await fetch("/logs", { cache: "no-store" });
            if (!response.ok) throw new Error(`HTTP ${response.status}`);
            const payload = await response.json();
            if (!Array.isArray(payload.logs)) throw new Error("Invalid session list");
            sessions = payload.logs.filter(session =>
                typeof session.sessionId === "string" && session.sessionId.length > 0
            );
            renderSessionsList();
            els.sessionsCount.textContent = sessions.length
                ? `${sessions.length} session(s) found`
                : "No sessions available.";
        } catch (error) {
            sessions = [];
            renderSessionsList();
            els.sessionsCount.textContent = `Could not load sessions: ${error.message}`;
        } finally {
            els.refreshButton.disabled = false;
        }
    }

    function renderSessionsList() {
        const order = new Map(selectedIds.map((sessionId, index) => [sessionId, index + 1]));
        els.sessionsContainer.replaceChildren();

        sessions.forEach((session, index) => {
            const selectedOrder = order.get(session.sessionId);
            const card = document.createElement("label");
            card.className = "sessionCard labellingSessionCard";
            card.dataset.selected = selectedOrder ? "true" : "false";

            const checkbox = document.createElement("input");
            checkbox.type = "checkbox";
            checkbox.checked = Boolean(selectedOrder);
            checkbox.setAttribute("aria-label", `Select ${session.sessionId}`);
            checkbox.addEventListener("change", () => toggleSession(session, checkbox.checked));

            const badge = document.createElement("span");
            badge.className = "labellingOrder";
            badge.textContent = selectedOrder ? String(selectedOrder) : "—";
            badge.setAttribute("aria-hidden", "true");

            const details = document.createElement("div");
            const name = document.createElement("div");
            name.className = "sessionCardName";
            name.textContent = `Session ${index + 1}`;
            const id = document.createElement("div");
            id.className = "sessionCardSize";
            id.textContent = session.sessionId;
            details.append(name, id);

            card.append(checkbox, badge, details);
            els.sessionsContainer.appendChild(card);
        });
    }

    function toggleSession(session, selected) {
        const sessionId = session.sessionId;
        if (selected) {
            if (!selectedIds.includes(sessionId)) selectedIds.push(sessionId);
            let entry = entries.get(sessionId);
            if (!entry || entry.status === "error") {
                entry = {
                    session,
                    exportSessionId: sessionId,
                    status: "loading",
                    rows: [],
                    chartRows: [],
                    error: null
                };
                entries.set(sessionId, entry);
                loadSession(entry);
            }
        } else {
            selectedIds = selectedIds.filter(id => id !== sessionId);
        }

        els.generateStatus.textContent = "";
        renderSessionsList();
        renderSelectedGraphs();
    }

    async function loadSession(entry) {
        try {
            const response = await fetch(`/logs/${encodeURIComponent(entry.session.sessionId)}`, {
                cache: "no-store"
            });
            if (!response.ok) throw new Error(`HTTP ${response.status}`);
            const csv = await response.text();
            entry.rows = parseSessionCSV(csv);
            entry.chartRows = [...entry.rows].sort((a, b) => a.timestampMs - b.timestampMs);
            entry.editedCount = 0;
            entry.status = "loaded";
            entry.error = null;
        } catch (error) {
            entry.status = "error";
            entry.error = error.message;
        }

        if (selectedIds.includes(entry.session.sessionId)) renderSelectedGraphs();
    }

    function parseSessionCSV(csv) {
        const lines = csv.replace(/^\uFEFF/, "").split(/\r?\n/).filter(line => line.trim());
        if (lines.length < 2) throw new Error("CSV contains no sensor rows");

        const headers = parseCSVRow(lines[0]).map(header =>
            header.trim().replace(/^\uFEFF/, "")
        );
        const columns = new Map(headers.map((header, index) => [header, index]));
        for (const column of ["timestamp", ...sensorColumns]) {
            if (!columns.has(column)) throw new Error(`CSV is missing the ${column} column`);
        }

        const rows = lines.slice(1).map((line, sampleIndex) => {
            const values = parseCSVRow(line);
            const value = name => {
                const column = columns.get(name);
                return column === undefined ? "" : (values[column] ?? "").trim();
            };
            const timestamp = value("timestamp");
            const timestampMs = parseTimestamp(timestamp);
            if (!Number.isFinite(timestampMs)) {
                throw new Error(`Invalid timestamp on CSV row ${sampleIndex + 2}`);
            }

            const prediction = value("prediction").toLowerCase();
            return {
                sampleIndex,
                timestamp,
                timestampMs,
                sensors: Object.fromEntries(sensorColumns.map(column => [column, value(column)])),
                label: predictionCategories.includes(prediction) ? prediction : null,
                edited: false
            };
        });
        if (!rows.length) throw new Error("CSV contains no sensor rows");
        return rows;
    }

    function parseCSVRow(row) {
        const values = [];
        let value = "";
        let quoted = false;
        for (let index = 0; index < row.length; index++) {
            const character = row[index];
            if (character === '"') {
                if (quoted && row[index + 1] === '"') {
                    value += '"';
                    index++;
                } else {
                    quoted = !quoted;
                }
            } else if (character === "," && !quoted) {
                values.push(value);
                value = "";
            } else {
                value += character;
            }
        }
        values.push(value);
        return values;
    }

    function parseTimestamp(value) {
        let time = Date.parse(value);
        if (!Number.isFinite(time)) time = Date.parse(value.replace(" ", "T"));
        return time;
    }

    els.refreshButton.addEventListener("click", fetchSessions);
    fetchSessions();
})();
