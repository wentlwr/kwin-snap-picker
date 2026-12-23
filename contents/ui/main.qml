pragma ComponentBehavior: Bound
import QtQuick
import org.kde.kwin
import org.kde.plasma.core as PlasmaCore
import "../code/snap.mjs" as Snap

Item {
    id: root

    property var movingClient: null
    property var pickerClient: null
    property var pickerCandidates: []
    property var pickerFullArea: Qt.rect(0, 0, 0, 0)
    property var pickerRect: Qt.rect(0, 0, 0, 0)
    property string pickerEdge: ""
    property string pickerAxis: ""
    property int pickerCount: 2
    property int pickerAnchorIndex: 0
    property var pickerSlots: []
    property var pickerPendingIndices: []
    property var pickerPlacedClients: []
    property var pickerPlacedIndices: []
    property bool pickerAllowsCountChoice: false
    property bool pickerGrid: false
    property string pickerDropSide: "left"
    property string pickerDropRow: "top"
    property bool pickerCountLocked: false
    property string pickerSnappedCaption: ""
    property string pickerTitleText: ""
    property string pickerPlacedText: ""
    property string pickerActionText: ""
    property string pickerFooterBase: ""
    property var recentWindows: []
    property int pickerPositionAttempts: 0
    property var dragStartCursor: Qt.point(0, 0)
    property var splitGroups: []

    readonly property string pickerCaption: "Portrait Snap Thumbnail Picker"
    readonly property int candidateCount: pickerCandidates.length
    readonly property bool pickerCountEditable: pickerAllowsCountChoice && !pickerCountLocked
    readonly property bool pickerQuadrantMode: pickerCount === 4 && pickerGrid
    readonly property int pickerModeCount: pickerAxis === "x" ? 4 : 3
    readonly property real pickerModeButtonWidth: {
        const titleMin = Math.min(140, pickerContent.width * 0.22);
        const rowMax = pickerContent.width - 58 - titleMin - 12 - 100 - 36;
        const raw = (rowMax - 8 * (pickerModeCount - 1)) / pickerModeCount;
        return Math.max(44, Math.min(96, raw));
    }
    readonly property real pickerModeRowWidth: pickerModeCount * pickerModeButtonWidth + 8 * (pickerModeCount - 1)
    readonly property int pickerTitleReserve: !pickerAllowsCountChoice
        ? 160
        : Math.round(36 + 100 + 12 + pickerModeRowWidth + 12)
    readonly property bool wideGrid: gridFlick.width >= 900
    readonly property int gridColumns: {
        const n = candidateCount;
        if (n <= 1)
            return 1;
        if (!wideGrid) {
            if (pickerQuadrantMode)
                return 2;
            return n <= 6 ? 1 : 2;
        }
        const preferred = n <= 4 ? 2 : n <= 9 ? 3 : 4;
        const maxFit = Math.max(1, Math.floor((gridFlick.width + cellGap) / (310 + cellGap)));
        return Math.max(1, Math.min(preferred, maxFit));
    }
    readonly property int gridRows: Math.max(1, Math.ceil(candidateCount / gridColumns))
    readonly property real cellGap: 20

    property real cardWidth: {
        const w = gridFlick.width;
        if (w <= 0)
            return 320;
        if (gridColumns === 1)
            return Math.min(w, wideGrid ? 1040 : 660);
        return Math.max(140, (w - cellGap * (gridColumns - 1)) / gridColumns);
    }
    property real cardHeight: {
        const h = gridFlick.height;
        if (h <= 0)
            return 260;
        const rowHeight = (h - cellGap * (gridRows - 1)) / gridRows;
        const cap = gridColumns === 1 ? (wideGrid ? 760 : 470)
            : gridColumns === 2 ? (wideGrid ? 540 : 330)
            : gridColumns === 3 ? 440 : 360;
        return Math.max(140, Math.min(rowHeight, cap));
    }

    function slotName(slotIndex) {
        if (slotIndex < 0)
            return "";
        if (pickerQuadrantMode) {
            switch (slotIndex) {
            case 0:
                return "左上";
            case 1:
                return "右上";
            case 2:
                return "左下";
            case 3:
                return "右下";
            default:
                return "";
            }
        }
        if (pickerAxis === "y") {
            if (pickerCount === 2)
                return slotIndex === 0 ? "上半屏" : "下半屏";
            if (slotIndex === 0)
                return "上方 1/3";
            if (slotIndex === 2)
                return "下方 1/3";
            return "中间 1/3";
        }
        if (pickerCount === 4) {
            switch (slotIndex) {
            case 0:
                return "左侧 1/4";
            case 1:
                return "中左 1/4";
            case 2:
                return "中右 1/4";
            case 3:
                return "右侧 1/4";
            default:
                return "";
            }
        }
        if (pickerCount === 2)
            return slotIndex === 0 ? "左半屏" : "右半屏";
        if (slotIndex === 0)
            return "左侧 1/3";
        if (slotIndex === 2)
            return "右侧 1/3";
        return "中间 1/3";
    }

    function placedSummary() {
        const parts = [];
        if (pickerClient)
            parts.push((pickerClient.caption || "(无标题窗口)") + "（" + slotName(pickerAnchorIndex) + "）");
        for (let i = 0; i < pickerPlacedClients.length; ++i) {
            const client = pickerPlacedClients[i];
            parts.push((client.caption || "(无标题窗口)") + "（" + slotName(pickerPlacedIndices[i]) + "）");
        }
        return parts.join("、");
    }

    function updatePickerTexts() {
        if (!pickerClient) {
            pickerTitleText = "";
            pickerPlacedText = "";
            pickerActionText = "";
            pickerFooterBase = "";
            return;
        }
        const next = pickerPendingIndices.length > 0 ? pickerPendingIndices[0] : -1;
        const nextName = next >= 0 ? slotName(next) : "";
        pickerPlacedText = "已放置：" + placedSummary();

        if (pickerCount === 4) {
            pickerTitleText = pickerQuadrantMode
                ? (pickerAxis === "x" ? "四宫格分屏" : "四屏分屏")
                : "四列分屏";
            pickerActionText = next < 0 ? ""
                : "第 " + (pickerPlacedClients.length + 2) + " 个窗口 → " + nextName;
        } else if (pickerAllowsCountChoice) {
            pickerTitleText = pickerAxis === "y" ? "竖向分屏" : "横向分屏";
            if (next < 0)
                pickerActionText = "";
            else if (pickerCount === 3)
                pickerActionText = "第 " + (pickerPlacedClients.length + 2) + " 个窗口 → " + nextName;
            else
                pickerActionText = "选择窗口填满" + nextName;
        } else {
            pickerTitleText = next >= 0 ? "选择窗口填满" + nextName : "选择窗口";
            pickerActionText = next >= 0 ? "点击下方缩略图，把它放入" + nextName : "";
        }

        let cancelHint = "Esc / 取消：保留当前窗口，其余位置留空";
        if (pickerCount === 4) {
            cancelHint = pickerPlacedClients.length === 0
                ? "Esc / 取消：把首窗还原为半屏并关闭"
                : "Esc / 取消：保留已放窗口，剩余" + (pickerQuadrantMode ? "象限" : "位置") + "留空";
        } else if (pickerAllowsCountChoice && pickerCount === 3) {
            cancelHint = pickerPlacedClients.length === 0
                ? "Esc / 取消：把首窗还原为半屏并关闭"
                : "Esc / 取消：保留已放窗口，剩余位置留空";
        }
        pickerFooterBase = pickerCandidates.length + " 个可选窗口 · " + cancelHint;
    }

    function isEligible(client) {
        return !!client && client.normalWindow && !client.popupWindow && !client.skipTaskbar;
    }

    function resetPickerState() {
        pickerClient = null;
        pickerCandidates = [];
        pickerFullArea = Qt.rect(0, 0, 0, 0);
        pickerRect = Qt.rect(0, 0, 0, 0);
        pickerEdge = "";
        pickerAxis = "";
        pickerCount = 2;
        pickerAnchorIndex = 0;
        pickerSlots = [];
        pickerPendingIndices = [];
        pickerPlacedClients = [];
        pickerPlacedIndices = [];
        pickerAllowsCountChoice = false;
        pickerGrid = false;
        pickerDropSide = "left";
        pickerDropRow = "top";
        pickerCountLocked = false;
        pickerSnappedCaption = "";
        pickerTitleText = "";
        pickerPlacedText = "";
        pickerActionText = "";
        pickerFooterBase = "";
    }

    function closePicker() {
        positionTimer.stop();
        resetPickerState();
        if (pickerDialog.visible)
            pickerDialog.visible = false;
    }

    function onWindowActivated(win) {
        if (!win || win === pickerClient || win.caption === pickerCaption)
            return;
        const i = recentWindows.indexOf(win);
        if (i >= 0)
            recentWindows.splice(i, 1);
        recentWindows.unshift(win);
        if (recentWindows.length > 64)
            recentWindows.length = 64;
    }

    function onSameDesktop(client) {
        if (client.onAllDesktops)
            return true;
        if (!client.desktops || client.desktops.length === 0)
            return true;
        const current = Workspace.currentDesktop;
        for (let i = 0; i < client.desktops.length; ++i) {
            if (client.desktops[i] === current)
                return true;
        }
        return false;
    }

    function isCandidate(client) {
        if (!isEligible(client))
            return false;
        if (client === movingClient || client === pickerClient)
            return false;
        if (pickerPlacedClients.indexOf(client) !== -1)
            return false;
        if (!client.caption || client.caption.trim().length === 0)
            return false;
        if (client.caption === pickerCaption || client.hidden)
            return false;
        if (!onSameDesktop(client))
            return false;
        return true;
    }

    function buildCandidates(exclude) {
        const result = [];
        function add(client) {
            if (client !== exclude && isCandidate(client) && result.indexOf(client) === -1)
                result.push(client);
        }
        for (let i = 0; i < recentWindows.length; ++i)
            add(recentWindows[i]);
        for (let i = Workspace.stackingOrder.length - 1; i >= 0; --i)
            add(Workspace.stackingOrder[i]);
        return result;
    }

    function dissolveGroupsForClient(client) {
        if (!client || splitGroups.length === 0)
            return;
        const groups = splitGroups.slice();
        let changed = false;
        for (let i = groups.length - 1; i >= 0; --i) {
            if (groups[i].clients.indexOf(client) !== -1) {
                groups.splice(i, 1);
                changed = true;
            }
        }
        if (changed)
            splitGroups = groups;
    }

    function trackSplitGroup(orderedClients, area, axis, count, quadrant) {
        const clients = orderedClients.slice();
        for (let i = 0; i < clients.length; ++i)
            dissolveGroupsForClient(clients[i]);
        splitGroups = splitGroups.concat([{
            area: Qt.rect(area.x, area.y, area.width, area.height),
            axis: axis,
            count: count,
            quadrant: !!quadrant,
            clients: clients
        }]);
        console.log("PortraitSnapThumb: group tracked", count + "-part", axis,
            "quadrant=" + !!quadrant,
            clients.map(function(c) { return JSON.stringify(c.caption); }).join(", "));
    }

    function reflowGroupsAfterClose(client) {
        if (!client || splitGroups.length === 0)
            return;
        const groups = splitGroups.slice();
        const kept = [];
        let handled = false;
        for (let i = 0; i < groups.length; ++i) {
            const group = groups[i];
            if (group.clients.indexOf(client) === -1) {
                kept.push(group);
                continue;
            }
            handled = true;
            const remaining = [];
            for (let j = 0; j < group.clients.length; ++j) {
                const member = group.clients[j];
                if (!member || member === client || !isEligible(member))
                    continue;
                remaining.push(member);
            }
            if (remaining.length < 2)
                continue;
            const slots = Snap.slotRects(group.area, group.axis, remaining.length);
            for (let j = 0; j < remaining.length; ++j) {
                const target = tileClientToRect(remaining[j], slots[j]);
                if (target) {
                    console.log("PortraitSnapThumb: rebalanced", remaining.length + "-part",
                        group.axis, j, target.width + "x" + target.height,
                        JSON.stringify(remaining[j].caption));
                }
            }
            kept.push({
                area: group.area,
                axis: group.axis,
                count: remaining.length,
                quadrant: false,
                clients: remaining
            });
        }
        if (handled) {
            splitGroups = kept;
            console.log("PortraitSnapThumb: close reflow done");
        }
    }

    function tileClientToRect(client, target) {
        if (!client || !target)
            return null;
        if (client.fullScreen)
            client.fullScreen = false;
        client.setMaximize(false, false);
        client.frameGeometry = Qt.rect(target.x, target.y, target.width, target.height);
        return target;
    }

    function onStarted(client) {
        movingClient = null;
        dissolveGroupsForClient(client);
        dismissPickerForNewDrag();
        dragStartCursor = Qt.point(Workspace.cursorPos.x, Workspace.cursorPos.y);
        if (!isEligible(client) || !client.move || !client.resizeable)
            return;
        movingClient = client;
    }

    function onFinished(client) {
        if (movingClient !== client)
            return;
        movingClient = null;
        snapClient(client);
    }

    function snapClient(client) {
        if (!isEligible(client) || !client.moveable || !client.resizeable)
            return;

        const cursor = Workspace.cursorPos;
        const output = Workspace.screenAt(cursor);
        if (!output)
            return;

        const screenGeometry = output.geometry;
        const portraitScreen = screenGeometry.height > screenGeometry.width;

        let area = Workspace.clientArea(Workspace.MaximizeArea, output, Workspace.currentDesktop);
        if (!area || area.width <= 0 || area.height <= 0)
            area = screenGeometry;

        const dx = cursor.x - dragStartCursor.x;
        const dy = cursor.y - dragStartCursor.y;
        let preferredAxis = "";
        if (Math.abs(dx) > Math.abs(dy) * 1.25)
            preferredAxis = "x";
        else if (Math.abs(dy) > Math.abs(dx) * 1.25)
            preferredAxis = "y";

        const zone = Snap.pickZone(cursor, client.frameGeometry, area, portraitScreen, preferredAxis);
        if (!zone)
            return;

        const dropSide = zone.dropSide || (cursor.x <= area.x + area.width / 2 ? "left" : "right");
        const dropRow = zone.dropRow || (cursor.y <= area.y + area.height / 2 ? "top" : "bottom");
        const crossSide = zone.edge === "left" || zone.edge === "right" ? dropRow : dropSide;
        const initialCount = zone.grid ? 4 : 2;
        const plan = Snap.partitionPlan(area, zone.edge, initialCount, crossSide, !!zone.grid);
        const target = tileClientToRect(client, plan.anchorRect);
        console.log("PortraitSnapThumb: snapped", zone.edge, zone.grid ? "grid" : "split",
            target.width + "x" + target.height, JSON.stringify(client.caption));
        openPicker(client, zone, area, portraitScreen);
    }

    function openPicker(client, zone, area, portraitScreen) {
        const cursor = Workspace.cursorPos;
        const edge = zone.edge;
        const dropSide = zone.dropSide || (cursor.x <= area.x + area.width / 2 ? "left" : "right");
        const dropRow = zone.dropRow || (cursor.y <= area.y + area.height / 2 ? "top" : "bottom");
        const crossSide = edge === "left" || edge === "right" ? dropRow : dropSide;
        const grid = !!zone.grid;
        const initialCount = grid ? 4 : 2;
        const plan = Snap.partitionPlan(area, edge, initialCount, crossSide, grid);
        const candidates = buildCandidates(client);
        const allowsChoice = plan.axis === "y" || !portraitScreen;
        const region = grid ? plan.pendingRects[0] : Snap.boundingRect(plan.pendingRects);
        if (!region)
            return;

        dissolveGroupsForClient(client);
        pickerClient = client;
        pickerSnappedCaption = client.caption;
        pickerCandidates = candidates;
        pickerFullArea = area;
        pickerEdge = edge;
        pickerAxis = plan.axis;
        pickerCount = initialCount;
        pickerAnchorIndex = plan.anchorIndex;
        pickerSlots = plan.slots;
        pickerPendingIndices = plan.pendingIndices;
        pickerPlacedClients = [];
        pickerPlacedIndices = [];
        pickerAllowsCountChoice = allowsChoice;
        pickerGrid = grid;
        pickerDropSide = dropSide;
        pickerDropRow = dropRow;
        pickerCountLocked = false;
        pickerRect = Qt.rect(region.x, region.y, region.width, region.height);
        updatePickerTexts();

        console.log("PortraitSnapThumb: candidates=" + candidates.length + " ["
            + candidates.map(function(c) { return JSON.stringify(c.caption); }).join(", ") + "]");

        pickerDialog.setWidth(region.width);
        pickerDialog.setHeight(region.height);
        pickerDialog.visible = true;
        applyPickerPosition();
        pickerDialog.requestActivate();
        pickerContent.forceActiveFocus();
        pickerPositionAttempts = 3;
        positionTimer.restart();
        console.log("PortraitSnapThumb: picker open", edge,
            region.x + "," + region.y + " " + region.width + "x" + region.height,
            "countChoice=" + allowsChoice + " grid=" + grid + " axis=" + plan.axis
            + " dropSide=" + dropSide + " dropRow=" + dropRow);
    }

    function applyPickerPosition() {
        if (!pickerClient)
            return;
        pickerDialog.x = pickerRect.x;
        pickerDialog.y = pickerRect.y;
    }

    function pendingPickerRegion() {
        if (!pickerClient || pickerPendingIndices.length === 0)
            return null;
        if (pickerQuadrantMode) {
            const slot = pickerSlots[pickerPendingIndices[0]];
            return slot ? { x: slot.x, y: slot.y, width: slot.width, height: slot.height } : null;
        }
        const rects = [];
        for (let i = 0; i < pickerPendingIndices.length; ++i)
            rects.push(pickerSlots[pickerPendingIndices[i]]);
        return Snap.boundingRect(rects);
    }

    function updatePickerRegionWithPending(resetScroll) {
        const region = pendingPickerRegion();
        if (!region)
            return null;

        pickerRect = Qt.rect(region.x, region.y, region.width, region.height);
        pickerDialog.setWidth(region.width);
        pickerDialog.setHeight(region.height);
        applyPickerPosition();
        if (resetScroll) {
            gridFlick.contentY = 0;
            gridFlick.contentX = 0;
        }
        pickerDialog.requestActivate();
        pickerContent.forceActiveFocus();
        pickerPositionAttempts = 3;
        positionTimer.restart();
        console.log("PortraitSnapThumb: picker region",
            region.x + "," + region.y + " " + region.width + "x" + region.height);
        return region;
    }

    function setSplitCount(count, grid) {
        if (count !== 2 && count !== 3 && count !== 4)
            return;
        if (!pickerClient || !pickerAllowsCountChoice || pickerCountLocked)
            return;
        const useGrid = count === 4 && (grid === undefined ? pickerAxis === "y" : !!grid);
        if (count === pickerCount && useGrid === pickerGrid)
            return;
        if (!isEligible(pickerClient)) {
            closePicker();
            return;
        }
        const crossSide = useGrid && pickerAxis === "x" ? pickerDropRow : pickerDropSide;
        const plan = Snap.partitionPlan(pickerFullArea, pickerEdge, count, crossSide, useGrid);
        if (!plan || !plan.anchorRect)
            return;

        pickerCount = count;
        pickerGrid = useGrid;
        pickerAnchorIndex = plan.anchorIndex;
        pickerSlots = plan.slots;
        pickerPendingIndices = plan.pendingIndices;
        pickerPlacedClients = [];
        pickerPlacedIndices = [];
        pickerCandidates = buildCandidates(pickerClient);
        const target = tileClientToRect(pickerClient, plan.anchorRect);
        updatePickerTexts();
        updatePickerRegionWithPending(true);
        console.log("PortraitSnapThumb: split count", count, "anchor",
            target.width + "x" + target.height, "candidates=" + pickerCandidates.length,
            "grid=" + useGrid, "quadrant=" + !!plan.quadrant);
    }

    function selectCandidate(client) {
        if (!pickerClient || !client)
            return;
        if (client === pickerClient || pickerPlacedClients.indexOf(client) !== -1)
            return;
        if (!isEligible(client) || !client.moveable || !client.resizeable)
            return;
        if (pickerPendingIndices.length === 0)
            return;

        dissolveGroupsForClient(client);
        const slotIndex = pickerPendingIndices[0];
        const slotRect = pickerSlots[slotIndex];
        if (!slotRect)
            return;

        if (client.minimized)
            client.minimized = false;
        const target = tileClientToRect(client, slotRect);
        Workspace.raiseWindow(client);

        const anchor = pickerClient;
        const placedClients = pickerPlacedClients.concat([client]);
        const placedIndices = pickerPlacedIndices.concat([slotIndex]);
        const pending = pickerPendingIndices.slice(1);
        const splitCount = pickerCount;
        pickerPlacedClients = placedClients;
        pickerPlacedIndices = placedIndices;
        pickerPendingIndices = pending;
        pickerCountLocked = true;

        console.log("PortraitSnapThumb: filled slot", slotIndex + "/" + splitCount,
            slotName(slotIndex), target.width + "x" + target.height, JSON.stringify(client.caption));

        if (pending.length === 0) {
            const ordered = [];
            for (let i = 0; i < splitCount; ++i)
                ordered.push(null);
            ordered[pickerAnchorIndex] = anchor;
            for (let i = 0; i < placedIndices.length; ++i)
                ordered[placedIndices[i]] = placedClients[i];
            const groupArea = Qt.rect(pickerFullArea.x, pickerFullArea.y, pickerFullArea.width, pickerFullArea.height);
            const groupAxis = pickerAxis;
            const groupQuadrant = pickerQuadrantMode;
            const finalClients = [anchor].concat(placedClients);
            closePicker();
            for (let i = 0; i < finalClients.length; ++i)
                Workspace.raiseWindow(finalClients[i]);
            Workspace.activeWindow = client;
            const orderedClients = ordered.filter(function(c) { return !!c; });
            if (orderedClients.length === splitCount)
                trackSplitGroup(orderedClients, groupArea, groupAxis, splitCount, groupQuadrant);
            console.log("PortraitSnapThumb: split complete", splitCount + "-part",
                JSON.stringify(client.caption));
            return;
        }

        pickerCandidates = buildCandidates(pickerClient);
        updatePickerTexts();
        updatePickerRegionWithPending(true);
        console.log("PortraitSnapThumb: remaining slots", pending.length,
            "candidates=" + pickerCandidates.length);
    }

    function restoreAnchorForCancel() {
        if (!pickerClient)
            return false;
        if (pickerClient.maximizeMode === 3)
            return false;
        if (!pickerAllowsCountChoice || pickerPlacedClients.length !== 0)
            return false;
        if (pickerCount !== 3 && pickerCount !== 4)
            return false;
        if (!isEligible(pickerClient))
            return false;
        const plan = Snap.partitionPlan(pickerFullArea, pickerEdge, 2, pickerDropSide);
        if (!plan || !plan.anchorRect)
            return false;
        tileClientToRect(pickerClient, plan.anchorRect);
        console.log("PortraitSnapThumb: restored anchor to half", plan.anchorRect.width + "x" + plan.anchorRect.height);
        return true;
    }

    function cancelPicker() {
        if (!pickerDialog.visible && !pickerClient)
            return;
        const previous = pickerClient;
        restoreAnchorForCancel();
        closePicker();
        if (previous && isEligible(previous))
            Workspace.activeWindow = previous;
        console.log("PortraitSnapThumb: picker cancelled");
    }

    function finishExternalHide() {
        if (!pickerClient)
            return;
        restoreAnchorForCancel();
        resetPickerState();
        console.log("PortraitSnapThumb: picker hidden");
    }

    function dismissPickerForNewDrag() {
        if (!pickerClient)
            return;
        restoreAnchorForCancel();
        closePicker();
        console.log("PortraitSnapThumb: picker dismissed for new drag");
    }

    function onClientMaximizedChanged(client) {
        if (!pickerClient || client !== pickerClient)
            return;
        if (client.maximizeMode !== 3)
            return;
        const previous = pickerClient;
        closePicker();
        if (previous && isEligible(previous))
            Workspace.activeWindow = previous;
        console.log("PortraitSnapThumb: picker closed because anchor was maximized");
    }

    property var attachedWindows: []

    function forgetWindow(client) {
        const i = attachedWindows.indexOf(client);
        if (i >= 0)
            attachedWindows.splice(i, 1);

        reflowGroupsAfterClose(client);

        if (!pickerClient)
            return;
        if (client === pickerClient) {
            closePicker();
            console.log("PortraitSnapThumb: anchor window closed, picker closed");
            return;
        }

        const placedIndex = pickerPlacedClients.indexOf(client);
        if (placedIndex !== -1) {
            const slotIndex = pickerPlacedIndices[placedIndex];
            const placedClients = pickerPlacedClients.slice();
            const placedIndices = pickerPlacedIndices.slice();
            placedClients.splice(placedIndex, 1);
            placedIndices.splice(placedIndex, 1);
            pickerPlacedClients = placedClients;
            pickerPlacedIndices = placedIndices;
            pickerPendingIndices = [slotIndex].concat(pickerPendingIndices);
            pickerCandidates = buildCandidates(pickerClient).filter(function(c) { return c !== client; });
            updatePickerTexts();
            updatePickerRegionWithPending(true);
            console.log("PortraitSnapThumb: placed window closed, slot returned to pending", slotIndex);
            return;
        }

        const candidateIndex = pickerCandidates.indexOf(client);
        if (candidateIndex !== -1) {
            const candidates = pickerCandidates.slice();
            candidates.splice(candidateIndex, 1);
            pickerCandidates = candidates;
            updatePickerTexts();
        }
    }

    function attach(client) {
        if (!client || attachedWindows.indexOf(client) !== -1)
            return;
        attachedWindows.push(client);
        client.onInteractiveMoveResizeStarted.connect(function() { onStarted(client); });
        client.onInteractiveMoveResizeFinished.connect(function() { onFinished(client); });
        client.maximizedChanged.connect(function() { onClientMaximizedChanged(client); });
        if (client.closed)
            client.closed.connect(function() { forgetWindow(client); });
    }

    Component.onCompleted: {
        Workspace.windowAdded.connect(attach);
        Workspace.windowActivated.connect(onWindowActivated);
        if (Workspace.activeWindow)
            onWindowActivated(Workspace.activeWindow);
        let eligible = 0;
        for (let i = 0; i < Workspace.stackingOrder.length; i++) {
            const client = Workspace.stackingOrder[i];
            if (isEligible(client))
                eligible++;
            attach(client);
        }
        console.log("PortraitSnapThumb picker loaded:", eligible, "eligible windows");
    }

    Timer {
        id: positionTimer
        interval: 50
        repeat: true
        running: false
        onTriggered: {
            if (!root.pickerClient) {
                stop();
                return;
            }
            root.applyPickerPosition();
            root.pickerPositionAttempts -= 1;
            if (root.pickerPositionAttempts <= 0) {
                stop();
                console.log("PortraitSnapThumb: picker positioned", root.pickerRect.x + "," + root.pickerRect.y,
                    root.pickerRect.width + "x" + root.pickerRect.height);
            }
        }
    }

    PlasmaCore.Dialog {
        id: pickerDialog
        title: root.pickerCaption
        location: PlasmaCore.Types.Desktop
        type: PlasmaCore.Dialog.Normal
        backgroundHints: PlasmaCore.Types.NoBackground
        flags: Qt.FramelessWindowHint | Qt.WindowStaysOnTopHint
        hideOnWindowDeactivate: true
        visible: false
        outputOnly: false
        opacity: 1
        width: 100
        height: 100

        onVisibleChanged: {
            if (!visible) {
                positionTimer.stop();
                if (root.pickerClient)
                    root.finishExternalHide();
            }
        }

        FocusScope {
            id: pickerContent
            width: pickerDialog.width
            height: pickerDialog.height
            focus: true

            Keys.onEscapePressed: root.cancelPicker()
            Keys.onReturnPressed: {
                if (root.pickerCandidates.length > 0)
                    root.selectCandidate(root.pickerCandidates[0]);
            }
            Keys.onEnterPressed: {
                if (root.pickerCandidates.length > 0)
                    root.selectCandidate(root.pickerCandidates[0]);
            }
            Keys.onPressed: function(event) {
                if (event.key === Qt.Key_2 && root.pickerCountEditable) {
                    root.setSplitCount(2);
                    event.accepted = true;
                } else if (event.key === Qt.Key_3 && root.pickerCountEditable) {
                    root.setSplitCount(3);
                    event.accepted = true;
                } else if (event.key === Qt.Key_4 && root.pickerCountEditable) {
                    root.setSplitCount(4, root.pickerAxis === "y");
                    event.accepted = true;
                } else if (event.key === Qt.Key_5 && root.pickerCountEditable && root.pickerAxis === "x") {
                    root.setSplitCount(4, true);
                    event.accepted = true;
                }
            }

            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0.0; color: "#F7171D27" }
                    GradientStop { position: 0.55; color: "#F5131821" }
                    GradientStop { position: 1.0; color: "#F40F141C" }
                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.cancelPicker()
                }
            }

            Rectangle {
                x: 36
                y: 30
                width: 6
                height: 34
                radius: 3
                color: "#3DAEE9"
                opacity: 0.95
            }

            Text {
                id: titleText
                x: 58
                y: 22
                width: Math.max(0, pickerContent.width - 58 - root.pickerTitleReserve)
                text: root.pickerTitleText
                elide: Text.ElideRight
                color: "#FFFFFF"
                font.pixelSize: pickerContent.width < 700 ? 26 : 32
                font.bold: true
            }

            Text {
                x: 58
                y: 68
                width: pickerContent.width - 58 - 36
                text: root.pickerPlacedText
                elide: Text.ElideRight
                color: "#9FB0C8"
                font.pixelSize: 18
            }

            Text {
                x: 58
                y: 98
                width: pickerContent.width - 58 - 36
                text: root.pickerActionText
                elide: Text.ElideRight
                color: "#BFE2FF"
                font.pixelSize: 22
                font.weight: Font.Medium
            }

            Rectangle {
                id: cancelButton
                anchors.right: parent.right
                anchors.rightMargin: 36
                y: 24
                width: 100
                height: 44
                radius: 22
                color: cancelArea.containsMouse ? "#3A4254" : "#252D3A"
                border.width: 1
                border.color: "#4A596E"

                Text {
                    anchors.centerIn: parent
                    text: "取消"
                    color: "#E8EEF7"
                    font.pixelSize: 19
                    font.weight: Font.Medium
                }

                MouseArea {
                    id: cancelArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.cancelPicker()
                }
            }

            Row {
                id: countButtonRow
                anchors.right: cancelButton.left
                anchors.rightMargin: 12
                y: 24
                spacing: 8
                visible: root.pickerAllowsCountChoice

                Rectangle {
                    id: twoButton
                    width: root.pickerModeButtonWidth
                    height: 44
                    radius: 22
                    opacity: root.pickerCountLocked ? 0.72 : 1.0
                    color: root.pickerCount === 2
                        ? "#3DAEE9"
                        : (twoArea.containsMouse && root.pickerCountEditable ? "#344052" : "#252D3A")
                    border.width: root.pickerCount === 2 ? 0 : 1
                    border.color: "#4A596E"

                    Text {
                        anchors.centerIn: parent
                        text: "两屏"
                        color: root.pickerCount === 2 ? "#06121B" : "#D6E2F0"
                        font.pixelSize: 19
                        font.weight: root.pickerCount === 2 ? Font.DemiBold : Font.Medium
                    }

                    MouseArea {
                        id: twoArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: root.pickerCountEditable ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: root.setSplitCount(2)
                    }
                }

                Rectangle {
                    id: threeButton
                    width: root.pickerModeButtonWidth
                    height: 44
                    radius: 22
                    opacity: root.pickerCountLocked ? 0.72 : 1.0
                    color: root.pickerCount === 3
                        ? "#3DAEE9"
                        : (threeArea.containsMouse && root.pickerCountEditable ? "#344052" : "#252D3A")
                    border.width: root.pickerCount === 3 ? 0 : 1
                    border.color: "#4A596E"

                    Text {
                        anchors.centerIn: parent
                        text: "三屏"
                        color: root.pickerCount === 3 ? "#06121B" : "#D6E2F0"
                        font.pixelSize: 19
                        font.weight: root.pickerCount === 3 ? Font.DemiBold : Font.Medium
                    }

                    MouseArea {
                        id: threeArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: root.pickerCountEditable ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: root.setSplitCount(3)
                    }
                }

                Rectangle {
                    id: fourButton
                    width: root.pickerModeButtonWidth
                    height: 44
                    radius: 22
                    visible: root.pickerAllowsCountChoice
                    opacity: root.pickerCountLocked ? 0.72 : 1.0
                    color: root.pickerCount === 4 && (root.pickerAxis === "y" || !root.pickerGrid)
                        ? "#3DAEE9"
                        : (fourArea.containsMouse && root.pickerCountEditable ? "#344052" : "#252D3A")
                    border.width: root.pickerCount === 4 && (root.pickerAxis === "y" || !root.pickerGrid) ? 0 : 1
                    border.color: "#4A596E"

                    Text {
                        anchors.centerIn: parent
                        text: root.pickerAxis === "x" ? "四列" : "四屏"
                        color: root.pickerCount === 4 && (root.pickerAxis === "y" || !root.pickerGrid) ? "#06121B" : "#D6E2F0"
                        font.pixelSize: 19
                        font.weight: root.pickerCount === 4 && (root.pickerAxis === "y" || !root.pickerGrid) ? Font.DemiBold : Font.Medium
                    }

                    MouseArea {
                        id: fourArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: root.pickerCountEditable ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: root.setSplitCount(4, root.pickerAxis === "y")
                    }
                }

                Rectangle {
                    id: gridButton
                    width: root.pickerModeButtonWidth
                    height: 44
                    radius: 22
                    visible: root.pickerAllowsCountChoice && root.pickerAxis === "x"
                    opacity: root.pickerCountLocked ? 0.72 : 1.0
                    color: root.pickerQuadrantMode
                        ? "#3DAEE9"
                        : (gridArea.containsMouse && root.pickerCountEditable ? "#344052" : "#252D3A")
                    border.width: root.pickerQuadrantMode ? 0 : 1
                    border.color: "#4A596E"

                    Text {
                        anchors.centerIn: parent
                        text: "四宫"
                        color: root.pickerQuadrantMode ? "#06121B" : "#D6E2F0"
                        font.pixelSize: 19
                        font.weight: root.pickerQuadrantMode ? Font.DemiBold : Font.Medium
                    }

                    MouseArea {
                        id: gridArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: root.pickerCountEditable ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: root.setSplitCount(4, true)
                    }
                }
            }

            Flickable {
                id: gridFlick
                x: 36
                y: 144
                width: pickerContent.width - 72
                height: pickerContent.height - 144 - 56
                contentWidth: width
                contentHeight: Math.max(height, gridLayout.height)
                clip: true
                interactive: contentHeight > height
                boundsBehavior: Flickable.StopAtBounds

                Item {
                    id: gridHost
                    width: gridFlick.width
                    height: Math.max(gridFlick.height, gridLayout.height)

                    Grid {
                        id: gridLayout
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: Math.max(0, (parent.height - height) / 2)
                        columns: root.gridColumns
                        columnSpacing: root.cellGap
                        rowSpacing: root.cellGap

                        Repeater {
                            model: root.pickerCandidates

                            delegate: Rectangle {
                                id: card
                                required property var modelData
                                required property int index
                                width: root.cardWidth
                                height: root.cardHeight
                                radius: 18
                                color: cardArea.containsMouse ? "#223044" : "#1B2330"
                                border.width: 1.5
                                border.color: cardArea.containsMouse ? "#3DAEE9" : "#334154"
                                scale: cardArea.containsMouse ? 1.012 : 1.0
                                transformOrigin: Item.Center

                                Behavior on scale { NumberAnimation { duration: 90; easing.type: Easing.OutCubic } }
                                Behavior on color { ColorAnimation { duration: 90 } }
                                Behavior on border.color { ColorAnimation { duration: 90 } }

                                Rectangle {
                                    id: previewBox
                                    x: 10
                                    y: 10
                                    width: card.width - 20
                                    height: Math.max(50, card.height - 74)
                                    radius: 11
                                    color: "#0C1118"
                                    border.width: 1
                                    border.color: cardArea.containsMouse ? "#2E4D68" : "#263243"
                                    clip: true

                                    WindowThumbnail {
                                        anchors.fill: parent
                                        anchors.margins: 2
                                        client: card.modelData
                                    }

                                    Rectangle {
                                        x: 12
                                        y: 12
                                        width: 42
                                        height: 42
                                        radius: 21
                                        color: "#D90C121B"
                                        border.width: 1
                                        border.color: cardArea.containsMouse ? "#3DAEE9" : "#42536A"

                                        Text {
                                            anchors.centerIn: parent
                                            text: card.index + 1
                                            color: cardArea.containsMouse ? "#FFFFFF" : "#D8E4F2"
                                            font.pixelSize: 21
                                            font.bold: true
                                        }
                                    }
                                }

                                Text {
                                    id: captionText
                                    anchors.left: parent.left
                                    anchors.leftMargin: 16
                                    anchors.right: parent.right
                                    anchors.rightMargin: 16
                                    anchors.bottom: classText.top
                                    anchors.bottomMargin: 3
                                    text: card.modelData.caption || "(无标题窗口)"
                                    elide: Text.ElideRight
                                    color: "#FFFFFF"
                                    font.pixelSize: card.width < 380 ? 20 : 24
                                    font.weight: Font.Medium
                                }

                                Text {
                                    id: classText
                                    anchors.left: parent.left
                                    anchors.leftMargin: 16
                                    anchors.right: parent.right
                                    anchors.rightMargin: 16
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: 13
                                    text: card.modelData.resourceClass || card.modelData.resourceName || "应用窗口"
                                    elide: Text.ElideRight
                                    color: "#8FA3BD"
                                    font.pixelSize: card.width < 380 ? 14 : 16
                                }

                                MouseArea {
                                    id: cardArea
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.selectCandidate(card.modelData)
                                }
                            }
                        }
                    }
                }
            }

            Text {
                visible: root.candidateCount === 0
                anchors.centerIn: gridFlick
                width: gridFlick.width - 40
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.WordWrap
                text: "没有其他可选窗口\n可以点“取消”关闭面板"
                color: "#8FA3BD"
                font.pixelSize: 22
            }

            Text {
                x: 38
                width: pickerContent.width - 76
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 18
                text: root.pickerFooterBase
                    + (gridFlick.contentHeight > gridFlick.height + 1 ? " · 滚轮查看更多" : "")
                elide: Text.ElideRight
                color: "#8798AE"
                font.pixelSize: 17
            }
        }
    }
}
