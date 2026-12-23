.pragma library
// Which player to ask for the time. On music.apple.com Plasma's browser extension mistakes the looping animated cover for the
// song. Chrome's own player has the right time once kde/chrome-extension is installed (then both name the same song); without it
// nobody knows, and null is better than a wrong length.
function of(pl, players) {
    if (!pl) return null;
    var md = pl.metadata || {};
    if (!/^https:\/\/(beta\.)?music\.apple\.com\//.test(String(md["xesam:url"] || ""))) return pl;
    for (var i = 0; i < players.length; i++) {
        var p = players[i];
        if (/chromium\.instance/.test(String(p.dbusName)) && p.trackTitle !== "" && p.trackTitle === pl.trackTitle && p.length > 0) return p;
    }
    return null;
}
