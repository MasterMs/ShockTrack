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

    function renderSelectedGraphs() {
        resizeObserver?.disconnect();
        els.selectedGraphs.replaceChildren();
        const editingEnabled = allSelectedSessionsLoaded();

        if (!selectedIds.length) {
            const empty = document.createElement("div");
            empty.className = "hint labelling-empty";
            empty.textContent = "Select sessions from the list to load their prediction timelines.";
            els.selectedGraphs.appendChild(empty);
        }

        selectedIds.forEach((sessionId, index) => {
            const entry = entries.get(sessionId);
            if (!entry) return;

            const card = document.createElement("section");
            card.className = "labellingGraphCard";
            const header = document.createElement("div");
            header.className = "labellingGraphHeader";
            const title = document.createElement("h3");
            title.textContent = `${index + 1}. ${sessionId}`;
            header.appendChild(title);

            const sessionIdField = document.createElement("label");
            sessionIdField.className = "labellingSessionIdField";
            const sessionIdLabel = document.createElement("span");
            sessionIdLabel.textContent = "Rename session_id for export:";
            const sessionIdInput = document.createElement("input");
            sessionIdInput.type = "text";
            sessionIdInput.value = entry.exportSessionId;
            sessionIdInput.setAttribute("aria-label", `Master file session_id for ${sessionId}`);
            sessionIdInput.addEventListener("input", () => {
                entry.exportSessionId = sessionIdInput.value;
                els.generateStatus.textContent = "";
                updateGenerateButtonState();
            });
            sessionIdField.append(sessionIdLabel, sessionIdInput);
            card.append(header, sessionIdField);

            if (entry.status === "loaded") {
                const count = document.createElement("div");
                count.className = "hint";
                count.textContent = `${entry.rows.length.toLocaleString()} samples · ${entry.editedCount.toLocaleString()} manually labelled`;
                header.appendChild(count);

                const canvas = document.createElement("canvas");
                canvas.className = "labellingCanvas";
                canvas.dataset.sessionId = sessionId;
                canvas.setAttribute("role", "img");
                canvas.setAttribute(
                    "aria-label",
                    `Prediction timeline for ${sessionId}. Drag to change labels.`
                );
                canvas.setAttribute("aria-disabled", String(!editingEnabled));
                bindChartEditing(canvas, entry);
                card.appendChild(canvas);
                els.selectedGraphs.appendChild(card);
                resizeObserver?.observe(canvas);
                if (!resizeObserver) drawChart(canvas, entry);
                return;
            }

            const message = document.createElement("div");
            message.className = `hint labelling-message${entry.status === "error" ? " error" : ""}`;
            message.textContent = entry.status === "loading"
                ? "Loading CSV..."
                : `Could not load this CSV: ${entry.error}`;
            card.appendChild(message);

            if (entry.status === "error") {
                const retry = document.createElement("button");
                retry.type = "button";
                retry.textContent = "Retry";
                retry.addEventListener("click", () => {
                    entry.status = "loading";
                    entry.error = null;
                    renderSelectedGraphs();
                    loadSession(entry);
                });
                card.appendChild(retry);
            }
            els.selectedGraphs.appendChild(card);
        });

        const selectedNames = selectedIds.map(sessionId => sessionId);
        els.selectionSummary.textContent = selectedIds.length
            ? `${selectedIds.length} selected · ${selectedNames.join(", ")}`
            : "Select one or more sessions. Their charts and exported rows follow selection order.";
        updateGenerateButtonState();
    }

    function allSelectedSessionsLoaded() {
        return selectedIds.every(sessionId => entries.get(sessionId)?.status === "loaded");
    }

    function updateGenerateButtonState() {
        const exportSessionIds = selectedIds.map(sessionId =>
            entries.get(sessionId)?.exportSessionId.trim() || ""
        );
        const hasEmptySessionId = exportSessionIds.some(sessionId => !sessionId);
        const hasDuplicateSessionIds = new Set(exportSessionIds).size !== exportSessionIds.length;
        const hasLoadingSessions = !allSelectedSessionsLoaded();

        if (hasEmptySessionId) {
            els.generateStatus.textContent = "Enter a session_id for every selected session.";
        } else if (hasDuplicateSessionIds) {
            els.generateStatus.textContent = "Each selected session must have a unique session_id.";
        }

        els.generateButton.disabled = !selectedIds.length ||
            hasLoadingSessions ||
            hasEmptySessionId ||
            hasDuplicateSessionIds;
    }

    function drawChart(canvas, entry) {
        const rect = canvas.getBoundingClientRect();
        const width = Math.max(1, rect.width);
        const height = Math.max(1, rect.height);
        const ratio = window.devicePixelRatio || 1;
        canvas.width = Math.floor(width * ratio);
        canvas.height = Math.floor(height * ratio);

        const context = canvas.getContext("2d");
        if (!context) throw new Error("Canvas is unavailable");
        context.setTransform(ratio, 0, 0, ratio, 0, 0);
        context.clearRect(0, 0, width, height);

        const margin = { top: 16, right: 18, bottom: 38, left: 108 };
        const plotWidth = Math.max(1, width - margin.left - margin.right);
        const plotHeight = Math.max(1, height - margin.top - margin.bottom);
        const top = margin.top;
        const bottom = top + plotHeight;
        const rows = entry.chartRows;
        const startTime = rows[0].timestampMs;
        const endTime = rows[rows.length - 1].timestampMs || startTime + 1;
        const timeRange = Math.max(1, endTime - startTime);
        const xForTime = time => margin.left + ((time - startTime) / timeRange) * plotWidth;
        const yForLevel = level => bottom - (level / (predictionCategories.length - 1)) * plotHeight;

        context.fillStyle = "rgba(0, 0, 0, 0.15)";
        context.fillRect(margin.left, top, plotWidth, plotHeight);
        context.font = "12px -apple-system, BlinkMacSystemFont, sans-serif";
        context.textBaseline = "middle";
        context.textAlign = "right";

        predictionCategories.forEach((category, level) => {
            const y = yForLevel(level);
            context.strokeStyle = "rgba(255, 255, 255, 0.12)";
            context.beginPath();
            context.moveTo(margin.left, y);
            context.lineTo(width - margin.right, y);
            context.stroke();
            context.fillStyle = "rgba(225, 232, 241, 0.8)";
            context.fillText(category, margin.left - 10, y);
        });

        context.textAlign = "center";
        context.textBaseline = "top";
        for (let tick = 0; tick <= 4; tick++) {
            const fraction = tick / 4;
            const x = margin.left + fraction * plotWidth;
            context.strokeStyle = "rgba(255, 255, 255, 0.08)";
            context.beginPath();
            context.moveTo(x, top);
            context.lineTo(x, bottom);
            context.stroke();
            const date = new Date(startTime + fraction * timeRange);
            context.fillStyle = "rgba(225, 232, 241, 0.7)";
            context.fillText(date.toLocaleTimeString(), x, bottom + 8);
        }

        context.strokeStyle = "#00C3D0";
        context.lineWidth = 2;
        context.beginPath();
        let previous = null;
        const step = Math.max(1, Math.ceil(rows.length / 4000));
        const drawIndexes = new Set([0, rows.length - 1]);
        for (let index = step; index < rows.length; index += step) {
            drawIndexes.add(index);
        }
        for (let index = 1; index < rows.length; index++) {
            if (rows[index].label !== rows[index - 1].label) drawIndexes.add(index);
        }

        for (const index of [...drawIndexes].sort((a, b) => a - b)) {
            const row = rows[index];
            const level = predictionCategories.indexOf(row.label);
            if (level < 0) {
                previous = null;
                continue;
            }
            const point = { x: xForTime(row.timestampMs), y: yForLevel(level) };
            if (previous) {
                context.lineTo(point.x, previous.y);
                context.lineTo(point.x, point.y);
            } else {
                context.moveTo(point.x, point.y);
            }
            previous = point;
        }
        context.stroke();
    }

    function bindChartEditing(canvas, entry) {
        let pointerId = null;
        let previousIndex = null;

        canvas.addEventListener("pointerdown", event => {
            if (event.button !== 0 && event.pointerType === "mouse") return;
            if (!allSelectedSessionsLoaded()) return;
            const point = chartPointAt(canvas, entry, event);
            if (!point) return;
            event.preventDefault();
            pointerId = event.pointerId;
            previousIndex = point.index;
            canvas.setPointerCapture(pointerId);
            paintLabels(entry, point.index, point.index, point.category);
            drawChart(canvas, entry);
            updateLabelCount(canvas, entry);
        });

        canvas.addEventListener("pointermove", event => {
            if (pointerId !== event.pointerId) return;
            const point = chartPointAt(canvas, entry, event);
            if (!point) return;
            paintLabels(entry, previousIndex, point.index, point.category);
            previousIndex = point.index;
            drawChart(canvas, entry);
            updateLabelCount(canvas, entry);
        });

        const stopEditing = event => {
            if (pointerId !== event.pointerId) return;
            pointerId = null;
            previousIndex = null;
        };
        canvas.addEventListener("pointerup", stopEditing);
        canvas.addEventListener("pointercancel", stopEditing);
        canvas.addEventListener("lostpointercapture", stopEditing);
    }

    function chartPointAt(canvas, entry, event) {
        const rect = canvas.getBoundingClientRect();
        const x = event.clientX - rect.left;
        const y = event.clientY - rect.top;
        const margin = { top: 16, right: 18, bottom: 38, left: 108 };
        const plotWidth = rect.width - margin.left - margin.right;
        const plotHeight = rect.height - margin.top - margin.bottom;
        if (x < margin.left || x > rect.width - margin.right ||
            y < margin.top || y > rect.height - margin.bottom) return null;

        const rows = entry.chartRows;
        const startTime = rows[0].timestampMs;
        const endTime = rows[rows.length - 1].timestampMs || startTime + 1;
        const time = startTime + ((x - margin.left) / plotWidth) * Math.max(1, endTime - startTime);
        const index = nearestRowIndex(rows, time);
        const level = Math.max(0, Math.min(
            predictionCategories.length - 1,
            Math.round(((rect.height - margin.bottom - y) / plotHeight) *
                (predictionCategories.length - 1))
        ));
        return { index, category: predictionCategories[level] };
    }

    function nearestRowIndex(rows, time) {
        let low = 0;
        let high = rows.length;
        while (low < high) {
            const middle = (low + high) >>> 1;
            if (rows[middle].timestampMs < time) low = middle + 1;
            else high = middle;
        }
        if (low === 0) return 0;
        if (low >= rows.length) return rows.length - 1;
        return time - rows[low - 1].timestampMs <= rows[low].timestampMs - time
            ? low - 1
            : low;
    }

    function paintLabels(entry, from, to, category) {
        const lower = Math.min(from, to);
        const upper = Math.max(from, to);
        for (let index = lower; index <= upper; index++) {
            const row = entry.chartRows[index];
            row.label = category;
            if (!row.edited) {
                row.edited = true;
                entry.editedCount++;
            }
        }
    }

    function updateLabelCount(canvas, entry) {
        const count = canvas.closest(".labellingGraphCard")
            ?.querySelector(".labellingGraphHeader .hint");
        if (count) {
            count.textContent = `${entry.rows.length.toLocaleString()} samples · ${entry.editedCount.toLocaleString()} manually labelled`;
        }
    }

    function generateMasterCSV() {
        const outputRows = [masterColumns];
        let sampleCount = 0;

        selectedIds.forEach(sessionId => {
            const entry = entries.get(sessionId);
            const exportSessionId = entry.exportSessionId.trim();
            const firstTime = entry.rows[0].timestampMs;
            entry.rows.forEach(row => {
                const label = row.label || "unknown";
                const elapsedSeconds = ((row.timestampMs - firstTime) / 1000).toFixed(3);
                outputRows.push([
                    exportSessionId,
                    entry.session.fileName || sessionId,
                    row.sampleIndex,
                    row.timestamp,
                    elapsedSeconds,
                    ...sensorColumns.map(column => row.sensors[column]),
                    label,
                    label,
                    "unknown",
                    "unknown",
                    "unknown",
                    row.edited ? "manual_time_series_unverified" : "whole_session_unverified",
                    sessionId,
                    1,
                    0,
                    0,
                    row.edited ? "interactive_manual_label" : "classification_column"
                ]);
                sampleCount++;
            });
        });

        const csv = outputRows.map(row => row.map(escapeCSV).join(",")).join("\r\n") + "\r\n";
        downloadCSV(csv);
        els.generateStatus.textContent =
            `Generated ${sampleCount.toLocaleString()} rows from ${selectedIds.length} session(s).`;
    }

    function escapeCSV(value) {
        const text = String(value ?? "");
        return /[",\r\n]/.test(text) ? `"${text.replace(/"/g, '""')}"` : text;
    }

    function downloadCSV(csv) {
        const url = URL.createObjectURL(new Blob([csv], { type: "text/csv;charset=utf-8" }));
        const link = document.createElement("a");
        link.href = url;
        link.download = "ShockTrack_Master_Labeled_Data.csv";
        document.body.appendChild(link);
        link.click();
        link.remove();
        window.setTimeout(() => URL.revokeObjectURL(url), 1000);
    }

    els.refreshButton.addEventListener("click", fetchSessions);
    els.generateButton.addEventListener("click", generateMasterCSV);
    if (!resizeObserver) window.addEventListener("resize", renderSelectedGraphs);
    fetchSessions();
})();
