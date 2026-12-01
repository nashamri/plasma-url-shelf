import QtQuick
import "../code/web.js" as Web

// Fetches a page's title and best icon, directly from the site itself.
QtObject {
    id: fetcher

    property int timeout: 10000
    readonly property int maxIconBytes: 1024 * 1024

    property Component timerComponent: Component { Timer {} }

    // done({ title: string, icon: string }); either may be empty.
    function fetch(url, done) {
        request(url, false, function (html) {
            const page = Web.parsePage(html || "", url);
            const name = Web.isSiteRoot(url) && page.siteName ? page.siteName : page.title;
            const finish = icons => tryIcons(Web.rankIcons(icons, url), 0,
                                             icon => done({ title: name.slice(0, 200), icon: icon }));
            if (!page.manifest) {
                finish(page.icons);
                return;
            }
            request(page.manifest, false, function (text) {
                finish(page.icons.concat(Web.parseManifest(text || "", page.manifest)));
            });
        });
    }

    function tryIcons(urls, index, done) {
        if (index >= urls.length || index >= 8) {
            done("");
            return;
        }
        if (urls[index].startsWith("data:")) {
            done(urls[index]);
            return;
        }
        request(urls[index], true, function (buffer) {
            let icon = "";
            if (buffer && buffer.byteLength <= maxIconBytes)
                icon = Web.dataUri(new Uint8Array(buffer));
            if (icon)
                done(icon);
            else
                tryIcons(urls, index + 1, done);
        });
    }

    // Calls done once, with null on any failure.
    function request(url, binary, done) {
        const xhr = new XMLHttpRequest();
        const timer = timerComponent.createObject(fetcher, { interval: timeout });
        let finished = false;
        const finish = result => {
            if (finished)
                return;
            finished = true;
            timer.stop();
            timer.destroy();
            done(result);
        };
        timer.triggered.connect(() => {
            finish(null);
            xhr.abort();
        });
        xhr.onreadystatechange = () => {
            if (xhr.readyState !== XMLHttpRequest.DONE)
                return;
            const ok = xhr.status >= 200 && xhr.status < 300;
            finish(ok ? (binary ? xhr.response : xhr.responseText) : null);
        };
        try {
            xhr.open("GET", url);
            if (binary)
                xhr.responseType = "arraybuffer";
            xhr.setRequestHeader("User-Agent", "Mozilla/5.0 (X11; Linux x86_64) URLShelf/0.1");
            xhr.setRequestHeader("Accept", binary ? "image/*" : "text/html,application/json");
            timer.start();
            xhr.send();
        } catch (e) {
            finish(null);
        }
    }
}
