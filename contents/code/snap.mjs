export const EDGE_THRESHOLD = 32;
export const OFFSCREEN_LIMIT = 200;
export const SIDE_FRACTION = 0.3;

function axisOf(half) {
    return half === "left" || half === "right" ? "x" : "y";
}

function edgeHits(cursor, frame, area) {
    const top = area.y;
    const bottom = area.y + area.height;
    const left = area.x;
    const right = area.x + area.width;
    const frameRight = frame.x + frame.width;
    const frameBottom = frame.y + frame.height;
    const cursorNearLeft = cursor.x <= left + EDGE_THRESHOLD;
    const cursorNearRight = cursor.x >= right - EDGE_THRESHOLD;
    const cursorNearTop = cursor.y <= top + EDGE_THRESHOLD;
    const cursorNearBottom = cursor.y >= bottom - EDGE_THRESHOLD;
    const frameNearLeft = frame.x >= left - OFFSCREEN_LIMIT && frame.x <= left + EDGE_THRESHOLD;
    const frameNearRight = frameRight >= right - EDGE_THRESHOLD && frameRight <= right + OFFSCREEN_LIMIT;
    const frameNearTop = frame.y >= top - OFFSCREEN_LIMIT && frame.y <= top + EDGE_THRESHOLD;
    const frameNearBottom = frameBottom >= bottom - EDGE_THRESHOLD && frameBottom <= bottom + OFFSCREEN_LIMIT;
    return {
        left: cursorNearLeft || frameNearLeft,
        right: cursorNearRight || frameNearRight,
        top: cursorNearTop || frameNearTop,
        bottom: cursorNearBottom || frameNearBottom,
        cursorNearLeft: cursorNearLeft,
        cursorNearRight: cursorNearRight
    };
}

function columnOf(cursor, area) {
    const leftEnd = area.x + area.width * SIDE_FRACTION;
    const rightStart = area.x + area.width * (1 - SIDE_FRACTION);
    if (cursor.x < leftEnd)
        return "left";
    if (cursor.x >= rightStart)
        return "right";
    return "center";
}

// Portrait: the horizontal middle 40% stacks rows, the outer 30% columns.
// Near the top edge the outer bands split left/right in half; near the bottom
// edge they start a 2x2 grid anchored in that corner.
export function pickPortraitZone(cursor, frame, area) {
    const hits = edgeHits(cursor, frame, area);
    const column = columnOf(cursor, area);
    const anyHit = hits.left || hits.right || hits.top || hits.bottom;
    if (!anyHit)
        return null;

    let vertical = "";
    if (hits.top && hits.bottom)
        vertical = cursor.y < area.y + area.height / 2 ? "top" : "bottom";
    else if (hits.top)
        vertical = "top";
    else if (hits.bottom)
        vertical = "bottom";

    if (vertical === "top")
        return column === "center" ? { edge: "top", grid: false } : { edge: column, grid: false };
    if (vertical === "bottom") {
        if (column === "center")
            return { edge: "bottom", grid: false };
        return { edge: "bottom", grid: true, dropSide: column, dropRow: "bottom" };
    }
    if (column === "center")
        return null;
    return { edge: column, grid: false };
}

function pickLandscapeEdge(cursor, frame, area, preferredAxis = "") {
    const left = area.x;
    const right = area.x + area.width;
    const frameRight = frame.x + frame.width;

    // Pointer in the narrow side bands always means a side split.
    if (cursor.x <= left + EDGE_THRESHOLD)
        return "left";
    if (cursor.x >= right - EDGE_THRESHOLD)
        return "right";

    const verticalDrag = preferredAxis === "y";
    const hits = [];
    function addHit(half, cursorNear, cursorGap, frameGap) {
        hits.push({
            half: half,
            cursorNear: cursorNear,
            distance: Math.min(Math.max(0, cursorGap), Math.max(0, frameGap))
        });
    }

    // A wide window can touch the left/right edges while being dragged
    // straight up or down. Ignore frame-derived side hits for vertical drags
    // so a top/bottom gesture is never stolen by a side split.
    if (!verticalDrag) {
        const frameNearLeft = frame.x >= left - OFFSCREEN_LIMIT && frame.x <= left + EDGE_THRESHOLD;
        const frameNearRight = frameRight >= right - EDGE_THRESHOLD && frameRight <= right + OFFSCREEN_LIMIT;
        if (frameNearLeft)
            addHit("left", false, cursor.x - left, frame.x - left);
        if (frameNearRight)
            addHit("right", false, right - cursor.x, right - frameRight);
    }

    if (hits.length === 0)
        return null;
    if (hits.length === 1)
        return hits[0].half;

    let candidates = hits;
    if (preferredAxis === "x" || preferredAxis === "y") {
        const aligned = hits.filter(hit => axisOf(hit.half) === preferredAxis);
        if (aligned.length > 0)
            candidates = aligned;
    }
    if (candidates === hits) {
        const pointerHits = hits.filter(hit => hit.cursorNear);
        if (pointerHits.length > 0)
            candidates = pointerHits;
    }

    let bestDistance = Infinity;
    for (let i = 0; i < candidates.length; ++i)
        bestDistance = Math.min(bestDistance, candidates[i].distance);
    const tied = candidates.filter(hit => hit.distance <= bestDistance + 0.5);
    if (tied.length === 1)
        return tied[0].half;

    const hasLeft = tied.some(hit => hit.half === "left");
    const hasRight = tied.some(hit => hit.half === "right");
    if (hasLeft && hasRight)
        return cursor.x < left + area.width / 2 ? "left" : "right";

    return tied[0].half;
}

// Returns a zone descriptor: { edge, grid, dropSide?, dropRow? } or null.
// Landscape: top half of a side edge starts columns, bottom half starts a 2x2
// grid anchored in that bottom corner. Portrait: the middle 40% of the top or
// bottom edge stacks rows; the outer 30% bands split columns, and near the
// bottom edge they start a 2x2 grid.
export function pickZone(cursor, frame, area, portraitScreen = true, preferredAxis = "") {
    if (portraitScreen)
        return pickPortraitZone(cursor, frame, area);

    const edge = pickLandscapeEdge(cursor, frame, area, preferredAxis);
    if (!edge)
        return null;
    const row = cursor.y < area.y + area.height / 2 ? "top" : "bottom";
    return { edge: edge, grid: row === "bottom", dropRow: row, dropSide: edge };
}

export function oppositeHalf(half) {
    switch (half) {
    case "top":
        return "bottom";
    case "bottom":
        return "top";
    case "left":
        return "right";
    case "right":
        return "left";
    default:
        return "";
    }
}

export function slotRects(area, axis, count) {
    const vertical = axis === "y";
    const length = vertical ? area.height : area.width;
    const safeCount = count === 4 ? 4 : count === 3 ? 3 : 2;
    let cuts;
    if (safeCount === 4) {
        cuts = [1, 2, 3].map(function(i) { return Math.floor(length * i / 4); });
    } else if (safeCount === 3) {
        const first = Math.floor(length / 3);
        cuts = [first, length - first];
    } else {
        cuts = [Math.floor(length / 2)];
    }
    const bounds = [0].concat(cuts, [length]);
    const slots = [];
    for (let i = 0; i + 1 < bounds.length; ++i) {
        const offset = bounds[i];
        const size = bounds[i + 1] - bounds[i];
        slots.push(vertical
            ? { x: area.x, y: area.y + offset, width: area.width, height: size }
            : { x: area.x + offset, y: area.y, width: size, height: area.height });
    }
    return slots;
}

export function pendingSlotIndices(count, anchorIndex) {
    const result = [];
    if (anchorIndex <= 0) {
        for (let i = 1; i < count; ++i)
            result.push(i);
    } else if (anchorIndex >= count - 1) {
        for (let i = count - 2; i >= 0; --i)
            result.push(i);
    } else {
        for (let i = anchorIndex - 1; i >= 0; --i)
            result.push(i);
        for (let i = anchorIndex + 1; i < count; ++i)
            result.push(i);
    }
    return result;
}

export function quadrantPlan(area, edge, crossSide = "") {
    const leftWidth = Math.floor(area.width / 2);
    const rightWidth = area.width - leftWidth;
    const topHeight = Math.floor(area.height / 2);
    const bottomHeight = area.height - topHeight;
    const midX = area.x + leftWidth;
    const midY = area.y + topHeight;
    const slots = [
        { x: area.x, y: area.y, width: leftWidth, height: topHeight },
        { x: midX, y: area.y, width: rightWidth, height: topHeight },
        { x: area.x, y: midY, width: leftWidth, height: bottomHeight },
        { x: midX, y: midY, width: rightWidth, height: bottomHeight }
    ];
    const verticalEdge = edge === "top" || edge === "bottom";
    const row = verticalEdge
        ? (edge === "bottom" ? 1 : 0)
        : (crossSide === "bottom" ? 1 : 0);
    const column = verticalEdge
        ? (crossSide === "right" ? 1 : 0)
        : (edge === "right" ? 1 : 0);
    const otherRow = 1 - row;
    const anchorIndex = row * 2 + column;
    const pendingIndices = [
        row * 2 + (1 - column),
        otherRow * 2,
        otherRow * 2 + 1
    ];
    return {
        axis: verticalEdge ? "y" : "x",
        edge: edge,
        count: 4,
        slots: slots,
        anchorIndex: anchorIndex,
        anchorRect: slots[anchorIndex],
        pendingIndices: pendingIndices,
        pendingRects: pendingIndices.map(function(index) { return slots[index]; }),
        quadrant: true,
        row: row,
        column: column
    };
}

export function partitionPlan(area, edge, count, crossSide = "left", quadrant = false) {
    const axis = axisOf(edge);
    if (count === 4 && (quadrant || axis === "y"))
        return quadrantPlan(area, edge, crossSide);
    const safeCount = count === 4 ? 4 : count === 3 ? 3 : 2;
    const slots = slotRects(area, axis, safeCount);
    const anchorIndex = edge === "top" || edge === "left" ? 0 : safeCount - 1;
    const pendingIndices = pendingSlotIndices(safeCount, anchorIndex);
    return {
        axis: axis,
        edge: edge,
        count: safeCount,
        slots: slots,
        anchorIndex: anchorIndex,
        anchorRect: slots[anchorIndex],
        pendingIndices: pendingIndices,
        pendingRects: pendingIndices.map(function(index) { return slots[index]; }),
        quadrant: false
    };
}

export function boundingRect(rects) {
    if (!rects || rects.length === 0)
        return null;
    let left = rects[0].x;
    let top = rects[0].y;
    let right = left + rects[0].width;
    let bottom = top + rects[0].height;
    for (let i = 1; i < rects.length; ++i) {
        left = Math.min(left, rects[i].x);
        top = Math.min(top, rects[i].y);
        right = Math.max(right, rects[i].x + rects[i].width);
        bottom = Math.max(bottom, rects[i].y + rects[i].height);
    }
    return { x: left, y: top, width: right - left, height: bottom - top };
}

export function halfGeometry(area, half) {
    if (half !== "top" && half !== "bottom" && half !== "left" && half !== "right")
        return null;
    return partitionPlan(area, half, 2).anchorRect;
}
