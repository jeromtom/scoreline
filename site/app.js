/* Scoreline landing page: one fetch feeds the hero statusline and the scorebug strip.
   Any failure leaves the static fallback markup untouched. */

(function () {
  var API = "https://site.api.espn.com/apis/site/v2/sports/soccer/fifa.world/scoreboard";
  var REFRESH_MS = 60000;

  var slScore = document.getElementById("sl-score");
  var slClock = document.getElementById("sl-clock");
  var bugsEl = document.getElementById("scorebugs");
  var noteEl = document.getElementById("strip-note");
  var chipEl = document.getElementById("hero-chip");

  function pad(n) { return (n < 10 ? "0" : "") + n; }

  function localKickoff(iso) {
    var d = new Date(iso);
    var today = new Date();
    var hm = pad(d.getHours()) + ":" + pad(d.getMinutes());
    if (d.toDateString() === today.toDateString()) return hm;
    return d.toLocaleDateString(undefined, { weekday: "short" }) + " " + hm;
  }

  function teams(ev) {
    var comp = ev.competitions && ev.competitions[0];
    if (!comp || !comp.competitors) return null;
    var home, away;
    comp.competitors.forEach(function (c) {
      if (c.homeAway === "home") home = c; else away = c;
    });
    if (!home || !away) return null;
    return { home: home, away: away };
  }

  function pens(t) {
    if (t.home.shootoutScore != null && t.away.shootoutScore != null) {
      return " (" + t.home.shootoutScore + "-" + t.away.shootoutScore + "p)";
    }
    return "";
  }

  function segmentText(events) {
    var live = events.filter(function (e) { return e.status.type.state === "in"; });
    if (live.length) {
      var t = teams(live[0]);
      if (t) {
        return "⚽ " + t.home.team.abbreviation + " " + t.home.score + "-" +
          t.away.score + pens(t) + " " + t.away.team.abbreviation + " " +
          live[0].status.displayClock;
      }
    }
    var pre = events.filter(function (e) { return e.status.type.state === "pre"; })
      .sort(function (a, b) { return a.date < b.date ? -1 : 1; });
    if (pre.length) {
      var tp = teams(pre[0]);
      if (tp) {
        return "⚽ " + tp.home.team.abbreviation + " v " +
          tp.away.team.abbreviation + " " + localKickoff(pre[0].date);
      }
    }
    var post = events.filter(function (e) { return e.status.type.state === "post"; })
      .sort(function (a, b) { return a.date < b.date ? -1 : 1; });
    if (post.length) {
      var last = post[post.length - 1];
      var tl = teams(last);
      if (tl) {
        return "⚽ " + tl.home.team.abbreviation + " " + tl.home.score + "-" +
          tl.away.score + pens(tl) + " " + tl.away.team.abbreviation + " " +
          last.status.type.shortDetail;
      }
    }
    return null;
  }

  function bugHtml(ev) {
    var t = teams(ev);
    if (!t) return "";
    var state = ev.status.type.state;
    var cls, status, score;
    if (state === "in") {
      cls = "bug bug-live";
      status = '<span class="live-dot"></span>' + ev.status.displayClock;
      score = t.home.score + "-" + t.away.score + pens(t);
    } else if (state === "post") {
      cls = "bug bug-post";
      status = ev.status.type.shortDetail;
      score = t.home.score + "-" + t.away.score + pens(t);
    } else {
      cls = "bug bug-pre";
      status = "KO";
      score = localKickoff(ev.date);
    }
    return '<div class="' + cls + '"><span class="bug-status">' + status +
      '</span><span class="bug-team">' + t.home.team.abbreviation +
      '</span><span class="bug-score">' + score +
      '</span><span class="bug-team">' + t.away.team.abbreviation + "</span></div>";
  }

  function render(data) {
    if (!data || !data.events || !data.events.length) return;
    var events = data.events.slice().sort(function (a, b) { return a.date < b.date ? -1 : 1; });

    var seg = segmentText(events);
    if (seg && slScore) {
      slScore.textContent = seg;
      var anyLive = events.some(function (e) { return e.status.type.state === "in"; });
      slScore.className = anyLive ? "t-green sl-score" : "t-dim sl-score";
      if (chipEl) {
        chipEl.textContent = anyLive
          ? events.filter(function (e) { return e.status.type.state === "in"; })[0].status.displayClock
          : "KO";
      }
    }

    if (bugsEl) {
      var html = events.map(bugHtml).join("");
      if (html) {
        bugsEl.innerHTML = html;
        if (noteEl) noteEl.textContent = "Live from the same feed the tool uses. Updates every minute.";
      }
    }
  }

  function tick() {
    if (document.hidden) return;
    fetch(API)
      .then(function (r) { return r.ok ? r.json() : null; })
      .then(render)
      .catch(function () { /* keep fallback content */ });
  }

  if (slClock) {
    var now = new Date();
    slClock.innerHTML = "&#128336; " + pad(now.getHours()) + ":" + pad(now.getMinutes());
  }

  tick();
  setInterval(tick, REFRESH_MS);
  document.addEventListener("visibilitychange", function () { if (!document.hidden) tick(); });

  var copyBtn = document.getElementById("copy-btn");
  if (copyBtn) {
    copyBtn.addEventListener("click", function () {
      var cmd = document.getElementById("install-cmd").textContent;
      navigator.clipboard.writeText(cmd).then(function () {
        copyBtn.textContent = "copied";
        setTimeout(function () { copyBtn.textContent = "copy"; }, 1600);
      });
    });
  }
})();
