import QtQuick
import QtTest
import "../package/contents/code/web.js" as Web

TestCase {
    name: "Web"

    function test_normalize() {
        compare(Web.normalizeUrl("  HTTPS://kde.org/a?b=1#c \n"), "https://kde.org/a?b=1#c");
        compare(Web.normalizeUrl("kde.org/products"), "https://kde.org/products");
        compare(Web.normalizeUrl("http://localhost:8080/"), "http://localhost:8080/");
        for (const bad of ["", "hello", "hello world", "file:///etc/passwd", "javascript:alert(1)", "http://", "a@b.com"])
            compare(Web.normalizeUrl(bad), "", bad);
        compare(Web.parseUrls("kde.org\nnope\nhttps://kde.org\n").length, 1);
    }

    function test_items() {
        compare(Web.localPath("file:///home/a/My%20Project/"), "/home/a/My Project");
        compare(Web.localPath(Qt.url("file:///tmp/50%25 off").toString()), "/tmp/50% off");
        compare(Web.localPath(" ~/code "), "~/code");
        compare(Web.localPath("/"), "/");
        for (const bad of ["kde.org", "https://kde.org/a", "//cdn.org/x", "relative/path", "~user"])
            compare(Web.localPath(bad), "", bad);
        const items = Web.parseItems("/a b\nkde.org\nfile:///a%20b\nrubbish");
        compare(items.paths.join("|"), "/a b");
        compare(items.urls.join("|"), "https://kde.org");
        verify(Web.isFolder("/x"));
        verify(!Web.isFolder("https://x.org"));
        compare(Web.folderName("/a/b c"), "b c");
    }

    function test_resolve() {
        const base = "https://x.org/a/b/page.html?q=/z";
        compare(Web.resolve(base, "i.png"), "https://x.org/a/b/i.png");
        compare(Web.resolve(base, "../i.png"), "https://x.org/a/i.png");
        compare(Web.resolve(base, "/i.png?v=2"), "https://x.org/i.png?v=2");
        compare(Web.resolve(base, "//cdn.org/i.png"), "https://cdn.org/i.png");
        compare(Web.resolve("https://x.org", "i.png"), "https://x.org/i.png");
        compare(Web.resolve(base, "file:///etc/passwd"), "");
    }

    function test_parsePage() {
        const page = Web.parsePage('<head><title> A &amp;\n B </title><!-- <link rel=icon href=no.png> -->'
            + '<meta property="og:site_name" content="Site"><link rel="shortcut icon" href="/f.ico">'
            + "<link rel='apple-touch-icon' href='touch.png'><link rel=manifest href=/m.json>"
            + '<link rel="mask-icon" href="mask.svg"></head>', "https://x.org/d/");
        compare(page.title, "A & B");
        compare(page.siteName, "Site");
        compare(page.manifest, "https://x.org/m.json");
        compare(page.icons.length, 2);
        compare(Web.rankIcons(page.icons, "https://x.org/d/")[0], "https://x.org/d/touch.png");
    }

    function test_manifest() {
        const icons = Web.parseManifest('{"icons":[{"src":"a.png","sizes":"512x512"},{"src":"m.png","sizes":"512x512","purpose":"monochrome"}]}',
                                        "https://x.org/s/m.json");
        compare(icons.length, 1);
        compare(icons[0].url, "https://x.org/s/a.png");
        compare(Web.parseManifest("<html>", "https://x.org/").length, 0);
    }

    function test_bytes() {
        compare(Web.base64([77, 97, 110]), "TWFu");
        compare(Web.base64([77]), "TQ==");
        compare(Web.dataUri(new Uint8Array([60, 104, 116, 109, 108, 62, 32, 32, 32])), "");
        for (const bytes of [[], [1], [1, 2], [0, 128, 255], [255, 254, 253, 252, 251]])
            compare(Array.from(Web.base64Decode(Web.base64(bytes))).join(), bytes.join());
        // Two frames (16px and 32px); the 32px one must be kept.
        const ico = new Uint8Array([0,0,1,0,2,0,
            16,16,0,0,1,0,32,0, 2,0,0,0, 38,0,0,0,
            32,32,0,0,1,0,32,0, 3,0,0,0, 40,0,0,0,
            1,1, 7,8,9]);
        const out = Web.largestIcoFrame(ico);
        compare(out.length, 25);
        compare(out[6], 32);
        compare(out[22], 7);
        compare(out[24], 9);
    }
}
