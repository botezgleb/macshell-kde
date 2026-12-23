// Apple Music's web player keeps the song's time to itself: Chrome reports the length of the sound buffered so far, and Plasma's
// browser extension the length of the animated cover. The page's own MusicKit knows; this passes it to the browser's media
// session, from where it reaches the desktop (MPRIS). Nothing leaves the page.
(() => {
    const ms = navigator.mediaSession;
    if (!ms || !window.MediaSession) return;
    const proto = MediaSession.prototype;
    const nativeMeta = Object.getOwnPropertyDescriptor(proto, "metadata");
    let sent = { dur: 0, pos: 0, at: 0, playing: null, meta: null, title: "" };

    function kit() { try { return window.MusicKit.getInstance(); } catch (e) { return null; } }

    function tick() {
        const mk = kit();
        if (!mk) return;
        const dur = Number(mk.currentPlaybackDuration) || 0, playing = !!mk.isPlaying;
        const pos = Math.max(0, Math.min(dur, Number(mk.currentPlaybackTime) || 0));

        // Plasma's extension keeps the title for itself; the browser needs it too, so the desktop can tell that both are the same song
        const meta = ms.metadata;
        if (meta instanceof MediaMetadata && (meta !== sent.meta || meta.title !== sent.title)) {
            try { nativeMeta.set.call(ms, meta); sent.meta = meta; sent.title = meta.title; sent.dur = 0; } catch (e) {}
        }
        if (!(dur > 0)) return;
        const now = performance.now() / 1000;
        const expected = sent.pos + (sent.playing ? now - sent.at : 0);
        if (dur === sent.dur && playing === sent.playing && Math.abs(pos - expected) < 1.2) return;
        try {
            proto.setPositionState.call(ms, { duration: dur, position: pos, playbackRate: 1 });
            proto.setActionHandler.call(ms, "seekto", d => { const k = kit(); if (k && d.seekTime >= 0) k.seekToTime(d.seekTime); });
            sent.dur = dur; sent.pos = pos; sent.at = now; sent.playing = playing;
        } catch (e) {}
    }
    setInterval(tick, 500);
})();
