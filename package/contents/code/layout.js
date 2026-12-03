.pragma library

// Where each tile goes. Grouping only changes the view; the model keeps its order.

var groupTitles = ["Files and Folders", "Web Links"];

// isPath has one entry per item, in model order. Returns:
//   positions: {x, y, group} by model index
//   rows:      model indices of each visual row, top to bottom
//   headers:   {title, y} of each non-empty group, when grouped
//   height:    total height
function compute(isPath, grouped, columns, cellWidth, cellHeight, headerHeight) {
    var groups = grouped ? [[], []] : [[]];
    for (var i = 0; i < isPath.length; ++i)
        groups[grouped && !isPath[i] ? 1 : 0].push(i);

    var result = { positions: [], rows: [], headers: [], height: 0 };
    var y = 0;
    groups.forEach(function (members, group) {
        if (members.length === 0)
            return;
        if (grouped) {
            result.headers.push({ title: groupTitles[group], y: y });
            y += headerHeight;
        }
        for (var start = 0; start < members.length; start += columns) {
            var row = members.slice(start, start + columns);
            row.forEach(function (index, column) {
                result.positions[index] = { x: column * cellWidth, y: y, group: group };
            });
            result.rows.push(row);
            y += cellHeight;
        }
    });
    result.height = y;
    return result;
}

// The item whose place a dragged item of this group should take, for a pointer at (x, y).
// Points outside the group give its nearest place.
function dropTarget(layout, group, x, y, cellWidth, cellHeight) {
    var rows = layout.rows.filter(function (row) {
        return layout.positions[row[0]].group === group;
    });
    if (rows.length === 0)
        return -1;
    var r = 0;
    while (r < rows.length - 1 && y >= layout.positions[rows[r][0]].y + cellHeight)
        ++r;
    var column = Math.max(0, Math.min(rows[r].length - 1, Math.floor(x / cellWidth)));
    return rows[r][column];
}

// The item reached from index with an arrow key: dx moves along the reading order,
// dy moves between rows.
function neighbour(layout, index, dx, dy) {
    var order = [];
    var row = -1, column = -1;
    layout.rows.forEach(function (members, r) {
        var c = members.indexOf(index);
        if (c !== -1) {
            row = r;
            column = c;
        }
        order = order.concat(members);
    });
    if (order.length === 0)
        return -1;
    if (row === -1)
        return order[0];
    if (dx !== 0)
        return order[Math.max(0, Math.min(order.length - 1, order.indexOf(index) + dx))];
    var target = layout.rows[row + dy];
    return target ? target[Math.min(column, target.length - 1)] : index;
}
