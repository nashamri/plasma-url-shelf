import QtQuick
import QtTest
import "../package/contents/code/layout.js" as Grid

TestCase {
    name: "Layout"

    // web, path, web, path, path
    readonly property var kinds: [false, true, false, true, true]

    function compute(grouped) {
        return Grid.compute(kinds, grouped, 2, 10, 20, 5);
    }

    function test_ungrouped() {
        const l = compute(false);
        compare(JSON.stringify(l.rows), "[[0,1],[2,3],[4]]");
        compare(l.headers.length, 0);
        compare(l.height, 60);
    }

    function test_grouped() {
        const l = compute(true);
        compare(JSON.stringify(l.rows), "[[1,3],[4],[0,2]]");
        compare(l.headers.map(h => h.y).join(), "0,45");
        compare(l.positions[0].y, 50);
        compare(l.height, 70);
        compare(Grid.compute([false], true, 2, 10, 20, 5).headers.length, 1);
        compare(Grid.compute([], true, 2, 10, 20, 5).height, 0);
    }

    function test_dropStaysInGroup() {
        const l = compute(true);
        compare(Grid.dropTarget(l, 0, 15, 10, 10, 20), 3);
        compare(Grid.dropTarget(l, 0, 15, 30, 10, 20), 4); // past the end of a short row
        compare(Grid.dropTarget(l, 0, 0, 65, 10, 20), 4);  // over the other group
        compare(Grid.dropTarget(l, 1, 15, 0, 10, 20), 2);
    }

    function test_arrows() {
        const l = compute(true);
        compare(Grid.neighbour(l, -1, 1, 0), 1);
        compare(Grid.neighbour(l, 4, 1, 0), 0);
        compare(Grid.neighbour(l, 3, 0, 1), 4);
        compare(Grid.neighbour(l, 4, 0, 1), 0);
        compare(Grid.neighbour(l, 1, 0, -1), 1);
    }
}
