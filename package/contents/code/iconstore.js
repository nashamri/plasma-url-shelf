.pragma library
.import QtQuick.LocalStorage as Sql

// Icons are kept in SQLite so that they don't bloat Plasma's config file.

function db() {
    var d = Sql.LocalStorage.openDatabaseSync("urlshelf", "", "URL Shelf icons", 20000000);
    d.transaction(function (tx) {
        tx.executeSql("CREATE TABLE IF NOT EXISTS icons (id TEXT PRIMARY KEY, data TEXT NOT NULL)");
    });
    return d;
}

function load(id) {
    var data = "";
    db().readTransaction(function (tx) {
        var r = tx.executeSql("SELECT data FROM icons WHERE id = ?", [id]);
        if (r.rows.length > 0)
            data = r.rows.item(0).data;
    });
    return data;
}

function save(id, data) {
    db().transaction(function (tx) {
        tx.executeSql("INSERT OR REPLACE INTO icons (id, data) VALUES (?, ?)", [id, data]);
    });
}

function remove(id) {
    db().transaction(function (tx) {
        tx.executeSql("DELETE FROM icons WHERE id = ?", [id]);
    });
}
