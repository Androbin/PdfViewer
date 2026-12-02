/**
 * Virtualized continuous (vertical) page layout.
 *
 * Every page gets a lightweight placeholder so scroll height stays accurate. Only pages near the
 * viewport receive a canvas/text layer. That avoids the "hundreds of pages exhaust scroll space /
 * memory" failure mode of rendering every page up front.
 */

export const PAGE_GAP_PX = 8;
export const RENDER_MARGIN_PX = 1200;
export const MAX_LIVE_PAGES = 8;

/**
 * @param {number} numPages
 * @param {(pageNumber: number) => HTMLElement} createSlot
 * @returns {HTMLElement[]}
 */
export function buildPageSlots(numPages, createSlot) {
    const slots = new Array(numPages);
    for (let i = 0; i < numPages; i++) {
        slots[i] = createSlot(i + 1);
    }
    return slots;
}

/**
 * Prefer the page whose vertical center is closest to the viewport center.
 *
 * @param {Array<{ pageNumber: number, top: number, bottom: number }>} metrics
 * @param {number} viewportCenter
 * @returns {number | null}
 */
export function pickCurrentPage(metrics, viewportCenter) {
    if (metrics.length === 0) {
        return null;
    }
    let best = metrics[0].pageNumber;
    let bestDistance = Infinity;
    for (const metric of metrics) {
        const center = (metric.top + metric.bottom) / 2;
        const distance = Math.abs(center - viewportCenter);
        if (distance < bestDistance) {
            bestDistance = distance;
            best = metric.pageNumber;
        }
    }
    return best;
}

/**
 * Decide which page numbers should keep a live render given the current viewport.
 *
 * @param {Array<{ pageNumber: number, top: number, bottom: number }>} metrics
 * @param {number} scrollTop
 * @param {number} viewportHeight
 * @param {number} margin
 * @param {number} maxLive
 * @returns {number[]}
 */
export function pagesToKeepLive(metrics, scrollTop, viewportHeight, margin, maxLive) {
    const viewTop = scrollTop - margin;
    const viewBottom = scrollTop + viewportHeight + margin;
    const nearby = [];
    for (const metric of metrics) {
        if (metric.bottom >= viewTop && metric.top <= viewBottom) {
            nearby.push({
                pageNumber: metric.pageNumber,
                distance: Math.abs((metric.top + metric.bottom) / 2 - (scrollTop + viewportHeight / 2))
            });
        }
    }
    nearby.sort((a, b) => a.distance - b.distance);
    return nearby.slice(0, maxLive).map((entry) => entry.pageNumber);
}
