.pragma library

// Pure helpers: URL handling, HTML parsing and image bytes. No I/O here.

// Returns a cleaned http(s) URL, or "" if the text is not a web address.
function normalizeUrl(text) {
    var s = String(text).trim().replace(/^<(.*)>$/, "$1");
    if (s === "" || /[\s<>"\\^`{|}\x00-\x1f]/.test(s))
        return "";
    var m = s.match(/^(https?):\/\/(.+)$/i);
    if (m) {
        s = m[1].toLowerCase() + "://" + m[2];
    } else {
        // Accept bare addresses such as "kde.org/products".
        if (!/^([a-z0-9-]+\.)+[a-z]{2,}(:\d+)?([\/?#].*)?$/i.test(s))
            return "";
        s = "https://" + s;
    }
    return host(s) === "" ? "" : s;
}

function parseUrls(text) {
    var result = [];
    String(text).split(/[\r\n]+/).forEach(function (line) {
        var url = normalizeUrl(line);
        if (url !== "" && result.indexOf(url) === -1)
            result.push(url);
    });
    return result;
}

function origin(url) {
    var m = String(url).match(/^https?:\/\/[^\/?#]+/i);
    return m ? m[0] : "";
}

function host(url) {
    return origin(url).replace(/^https?:\/\//i, "").replace(/^.*@/, "").replace(/:\d*$/, "");
}

function displayHost(url) {
    return host(url).replace(/^www\./i, "");
}

function isSiteRoot(url) {
    return /^\/?$/.test(String(url).slice(origin(url).length));
}

function removeDotSegments(path) {
    var out = [];
    var parts = path.split("/");
    for (var i = 1; i < parts.length; ++i) {
        var last = i === parts.length - 1;
        if (parts[i] === "." || parts[i] === "..") {
            if (parts[i] === "..")
                out.pop();
            if (last)
                out.push("");
        } else {
            out.push(parts[i]);
        }
    }
    return "/" + out.join("/");
}

// Resolves href against base. Returns "" for anything other than http(s) and data:image.
function resolve(base, href) {
    var h = String(href).trim();
    if (h === "")
        return "";
    if (/^data:image\//i.test(h))
        return h;
    if (/^https?:\/\//i.test(h))
        return h;
    if (/^[a-z][a-z0-9+.-]*:/i.test(h))
        return "";
    if (h.indexOf("//") === 0)
        return base.slice(0, base.indexOf(":") + 1) + h;

    var root = origin(base);
    var basePath = base.slice(root.length).replace(/[?#].*$/, "") || "/";
    var cut = h.search(/[?#]/);
    var path = cut === -1 ? h : h.slice(0, cut);
    var tail = cut === -1 ? "" : h.slice(cut);

    if (path === "")
        path = basePath;
    else if (path.charAt(0) !== "/")
        path = basePath.slice(0, basePath.lastIndexOf("/") + 1) + path;
    return root + removeDotSegments(path) + tail;
}

function decodeEntities(text) {
    var named = { amp: "&", lt: "<", gt: ">", quot: "\"", apos: "'", nbsp: " ",
                  ndash: "\u2013", mdash: "\u2014", middot: "\u00b7", bull: "\u2022",
                  rsquo: "\u2019", lsquo: "\u2018", hellip: "\u2026", raquo: "\u00bb", laquo: "\u00ab" };
    return text.replace(/&(#x[0-9a-f]+|#\d+|[a-z]+);/gi, function (all, e) {
        if (e.charAt(0) !== "#")
            return named.hasOwnProperty(e.toLowerCase()) ? named[e.toLowerCase()] : all;
        var hex = e.charAt(1).toLowerCase() === "x";
        var code = parseInt(e.slice(hex ? 2 : 1), hex ? 16 : 10);
        return code <= 0x10ffff ? String.fromCodePoint(code) : all;
    });
}

function attributes(tag) {
    var result = {};
    var re = /([^\s=\/<>"']+)\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s"'>]+))/g;
    var m;
    while ((m = re.exec(tag)) !== null) {
        var value = m[2] !== undefined ? m[2] : (m[3] !== undefined ? m[3] : m[4]);
        result[m[1].toLowerCase()] = decodeEntities(value || "");
    }
    return result;
}

function largestSize(sizes) {
    var best = 0;
    String(sizes || "").split(/\s+/).forEach(function (s) {
        var n = parseInt(s, 10);
        if (n > best)
            best = n;
    });
    return best;
}

// Higher is better. Large bitmaps come first because Qt only renders a subset of SVG.
function score(kind, url, size, type) {
    if (/svg/i.test(type || "") || /\.svg([?#]|$)/i.test(url) || /^data:image\/svg/i.test(url))
        return 800;
    if (kind === "apple")
        size = size || 180;
    if (size >= 128)
        return 900 + Math.min(size, 512) / 10 - (size > 512 ? 20 : 0);
    if (kind === "ico" || /\.ico([?#]|$)/i.test(url))
        return 200 + size;
    return 300 + (size || 32);
}

function parsePage(html, pageUrl) {
    var head = String(html).replace(/<!--[\s\S]*?-->/g, "")
                           .replace(/<(script|style)\b[\s\S]*?<\/\1\s*>/gi, "");
    var page = { title: "", siteName: "", manifest: "", icons: [] };

    var baseTag = head.match(/<base\b[^>]*>/i);
    var base = (baseTag && resolve(pageUrl, attributes(baseTag[0]).href || "")) || pageUrl;

    var title = head.match(/<title\b[^>]*>([\s\S]*?)<\/title\s*>/i);
    if (title)
        page.title = decodeEntities(title[1]).replace(/\s+/g, " ").trim();

    var tags = head.match(/<(link|meta)\b(?:[^>"']|"[^"]*"|'[^']*')*>/gi) || [];
    tags.forEach(function (tag) {
        var a = attributes(tag);
        if (/^<meta/i.test(tag)) {
            var key = (a.property || a.name || "").toLowerCase();
            if ((key === "og:site_name" || key === "application-name") && !page.siteName)
                page.siteName = (a.content || "").trim();
            return;
        }
        var rel = (a.rel || "").toLowerCase().split(/\s+/);
        var url = resolve(base, a.href || "");
        if (url === "")
            return;
        if (rel.indexOf("manifest") !== -1) {
            page.manifest = url;
            return;
        }
        var apple = rel.indexOf("apple-touch-icon") !== -1 || rel.indexOf("apple-touch-icon-precomposed") !== -1;
        if (apple || rel.indexOf("icon") !== -1) {
            page.icons.push({ url: url, score: score(apple ? "apple" : "icon", url, largestSize(a.sizes), a.type) });
        }
    });
    return page;
}

function parseManifest(text, manifestUrl) {
    var data;
    try {
        data = JSON.parse(text);
    } catch (e) {
        return [];
    }
    if (!data || !Array.isArray(data.icons))
        return [];
    var result = [];
    data.icons.forEach(function (icon) {
        if (!icon || typeof icon.src !== "string")
            return;
        var purpose = String(icon.purpose || "any");
        if (!/\bany\b|\bmaskable\b/.test(purpose))
            return; // monochrome
        var url = resolve(manifestUrl, icon.src);
        if (url === "")
            return;
        var s = score("icon", url, largestSize(icon.sizes), icon.type);
        // Maskable-only icons have wide padding.
        result.push({ url: url, score: /\bany\b/.test(purpose) ? s : s - 150 });
    });
    return result;
}

function rankIcons(icons, pageUrl) {
    var all = icons.concat([
        { url: origin(pageUrl) + "/apple-touch-icon.png", score: 700 },
        { url: origin(pageUrl) + "/favicon.ico", score: 100 }
    ]);
    all.sort(function (a, b) { return b.score - a.score; });
    var seen = {};
    return all.filter(function (icon) {
        if (seen.hasOwnProperty(icon.url))
            return false;
        seen[icon.url] = true;
        return true;
    }).map(function (icon) { return icon.url; });
}

function imageType(b) {
    if (b.length < 8)
        return "";
    if (b[0] === 0x89 && b[1] === 0x50 && b[2] === 0x4e && b[3] === 0x47)
        return "image/png";
    if (b[0] === 0xff && b[1] === 0xd8 && b[2] === 0xff)
        return "image/jpeg";
    if (b[0] === 0x47 && b[1] === 0x49 && b[2] === 0x46 && b[3] === 0x38)
        return "image/gif";
    if (b[0] === 0 && b[1] === 0 && b[2] === 1 && b[3] === 0)
        return "image/x-icon";
    if (b[0] === 0x52 && b[1] === 0x49 && b[2] === 0x46 && b[3] === 0x46 && b[8] === 0x57 && b[9] === 0x45)
        return "image/webp";
    var start = "";
    for (var i = 0; i < Math.min(b.length, 1024); ++i)
        start += String.fromCharCode(b[i]);
    start = start.replace(/^\xef\xbb\xbf/, "").trim();
    if (start.charAt(0) === "<" && /<svg[\s>]/i.test(start) && !/<html[\s>]/i.test(start))
        return "image/svg+xml";
    return "";
}

// An .ico file holds several sizes and Qt shows the first, so keep only the best one.
function largestIcoFrame(b) {
    var count = b[4] | (b[5] << 8);
    if (count < 2 || 6 + count * 16 > b.length)
        return b;
    var best = -1, bestRank = -1;
    for (var i = 0; i < count; ++i) {
        var p = 6 + i * 16;
        var rank = (b[p] || 256) * 100 + (b[p + 6] | (b[p + 7] << 8));
        if (rank > bestRank) {
            bestRank = rank;
            best = p;
        }
    }
    var size = (b[best + 8] | (b[best + 9] << 8) | (b[best + 10] << 16)) + b[best + 11] * 0x1000000;
    var offset = (b[best + 12] | (b[best + 13] << 8) | (b[best + 14] << 16)) + b[best + 15] * 0x1000000;
    if (size <= 0 || offset + size > b.length)
        return b;
    var out = new Uint8Array(22 + size);
    out[2] = 1;
    out[4] = 1;
    for (var k = 0; k < 12; ++k)
        out[6 + k] = b[best + k];
    out[18] = 22;
    for (var j = 0; j < size; ++j)
        out[22 + j] = b[offset + j];
    return out;
}

function base64(b) {
    var abc = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    var parts = [];
    for (var i = 0; i < b.length; i += 3) {
        var n = (b[i] << 16) | ((b[i + 1] || 0) << 8) | (b[i + 2] || 0);
        parts.push(abc[n >> 18], abc[(n >> 12) & 63],
                   i + 1 < b.length ? abc[(n >> 6) & 63] : "=",
                   i + 2 < b.length ? abc[n & 63] : "=");
    }
    return parts.join("");
}

function base64Decode(text) {
    var abc = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    var s = String(text).replace(/=+$/, "");
    var out = new Uint8Array(Math.floor(s.length * 3 / 4));
    var buffer = 0, bits = 0, n = 0;
    for (var i = 0; i < s.length; ++i) {
        buffer = ((buffer << 6) | abc.indexOf(s.charAt(i))) & 0xffffff;
        bits += 6;
        if (bits >= 8) {
            bits -= 8;
            out[n++] = (buffer >> bits) & 255;
        }
    }
    return out;
}

// Returns a data: URI for the bytes, or "" if they are not an image.
function dataUri(bytes) {
    var type = imageType(bytes);
    if (type === "")
        return "";
    if (type === "image/x-icon")
        bytes = largestIcoFrame(bytes);
    return "data:" + type + ";base64," + base64(bytes);
}

// Folders are stored as paths, which is how they are told apart from web addresses.
function isFolder(address) {
    return /^(\/|~(\/|$))/.test(address);
}

// Returns the path if the text is a folder-like path or file: URL, otherwise "".
// Whether it exists, and is a folder, has to be checked separately.
function localPath(text) {
    var s = String(text).replace(/^[ \t\r\n]+|[ \t\r\n]+$/g, "");
    var m = s.match(/^file:(?:\/\/(?:localhost)?)?(\/.*)$/i);
    if (m) {
        try {
            s = decodeURIComponent(m[1]);
        } catch (e) {
            s = m[1];
        }
    }
    if (!isFolder(s) || /[\x00-\x1f]/.test(s) || s.indexOf("//") === 0)
        return "";
    return s.length > 1 ? s.replace(/\/+$/, "") || "/" : s;
}

function folderName(path) {
    return path === "/" ? "/" : path.slice(path.lastIndexOf("/") + 1);
}

// Splits pasted or dropped text into web addresses and local paths.
function parseItems(text) {
    var urls = [], paths = [];
    String(text).split(/[\r\n]+/).forEach(function (line) {
        var path = localPath(line);
        var url = path === "" ? normalizeUrl(line) : "";
        if (path !== "" && paths.indexOf(path) === -1)
            paths.push(path);
        else if (url !== "" && urls.indexOf(url) === -1)
            urls.push(url);
    });
    return { urls: urls, paths: paths };
}
