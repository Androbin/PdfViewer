import { describe, expect, it } from "vitest";
import {
    buildPageSlots,
    pagesToKeepLive,
    pickCurrentPage,
} from "./continuous.js";

describe("buildPageSlots", () => {
    it("creates one slot per page with stable numbering", () => {
        const slots = buildPageSlots(3, (pageNumber) => ({ pageNumber }));
        expect(slots.map((slot) => slot.pageNumber)).toEqual([1, 2, 3]);
    });
});

describe("pickCurrentPage", () => {
    it("picks the page whose center is closest to the viewport center", () => {
        const metrics = [
            { pageNumber: 1, top: 0, bottom: 100 },
            { pageNumber: 2, top: 108, bottom: 208 },
            { pageNumber: 3, top: 216, bottom: 316 },
        ];
        expect(pickCurrentPage(metrics, 50)).toBe(1);
        expect(pickCurrentPage(metrics, 160)).toBe(2);
        expect(pickCurrentPage(metrics, 300)).toBe(3);
    });

    it("returns null when there are no metrics", () => {
        expect(pickCurrentPage([], 10)).toBeNull();
    });
});

describe("pagesToKeepLive", () => {
    it("keeps nearby pages and respects the live cap", () => {
        const metrics = [
            { pageNumber: 1, top: 0, bottom: 100 },
            { pageNumber: 2, top: 100, bottom: 200 },
            { pageNumber: 3, top: 200, bottom: 300 },
            { pageNumber: 4, top: 300, bottom: 400 },
            { pageNumber: 5, top: 1000, bottom: 1100 },
        ];
        expect(pagesToKeepLive(metrics, 0, 150, 50, 2)).toEqual([1, 2]);
        // Viewport [250, 350] intersects pages 3 and 4 only when margin is 0.
        expect(pagesToKeepLive(metrics, 250, 100, 0, 3)).toEqual([3, 4]);
    });
});

