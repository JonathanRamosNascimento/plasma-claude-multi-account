.pragma library
.import "i18n.js" as I18n

function pad(n) {
    return (n < 10 ? "0" : "") + n
}

function percentText(win) {
    return win && win.percent !== null ? Math.round(win.percent) + "%" : "—"
}

function fraction(win) {
    return win && win.percent !== null ? Math.max(0, Math.min(1, win.percent / 100)) : 0
}

// "14:30" se for hoje, senão com o dia ("02/12 14:30" ou "Dec 2, 14:30").
// Tempos em segundos.
function clock(ts, now) {
    var d = new Date(ts * 1000)
    var time = pad(d.getHours()) + ":" + pad(d.getMinutes())
    if (d.toDateString() === new Date(now * 1000).toDateString()) return time
    if (I18n.isPortuguese) return pad(d.getDate()) + "/" + pad(d.getMonth() + 1) + " " + time
    var months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
    return months[d.getMonth()] + " " + d.getDate() + ", " + time
}

function duration(seconds) {
    var minutes = Math.max(0, Math.round(seconds / 60))
    var days = Math.floor(minutes / 1440)
    var hours = Math.floor(minutes % 1440 / 60)
    if (days > 0) return days + "d " + hours + "h"
    if (hours > 0) return hours + "h " + pad(minutes % 60) + "min"
    return minutes + "min"
}

function resetText(win, now) {
    if (!win || !win.resets_at) return ""
    if (win.resets_at <= now) return I18n.tr("window has reset")
    return I18n.tr("resets in %1 (%2)", duration(win.resets_at - now), clock(win.resets_at, now))
}

function errorText(detail) {
    switch (detail && detail.code) {
    case "offline": return I18n.tr("Could not reach the API (%1)", detail.arg)
    case "bad_response": return I18n.tr("Unexpected API response")
    case "http": return I18n.tr("The API returned HTTP %1", detail.arg)
    case "script": return I18n.tr("The script failed (check the journal)")
    default: return I18n.tr("Query failed")
    }
}

function statusText(data, now) {
    if (!data) return I18n.tr("Loading…")
    switch (data.status) {
    case "ok":
        return data.fetched_at ? I18n.tr("Updated %1", clock(data.fetched_at, now)) : ""
    case "expired":
        return data.expires_at && data.expires_at <= now
            ? I18n.tr("Session expired since %1", clock(data.expires_at, now))
            : I18n.tr("Session expired")
    case "rate_limited":
        return data.retry_at
            ? I18n.tr("The API asked to wait: next try %1", clock(data.retry_at, now))
            : I18n.tr("The API asked to wait")
    case "no_credentials":
        return I18n.tr("No login in this folder")
    default:
        return errorText(data.detail)
    }
}

function money(value, currency) {
    return currency + " " + value.toFixed(2)
}

// Contas salvas como JSON na configuração. Entradas sem pasta são ignoradas;
// nome e sigla vazios são deduzidos da pasta.
function parseAccounts(json) {
    var list
    try {
        list = JSON.parse(json)
    } catch (e) {
        return []
    }
    if (!Array.isArray(list)) return []

    return list.filter(a => a && String(a.dir || "").trim() !== "").map(a => {
        var dir = String(a.dir).trim()
        var folder = dir.replace(/\/+$/, "").split("/").pop()
        var label = String(a.label || "").trim()
            || folder.replace(/^\.?(claude[-_]?)?/, "") || "claude"
        var tag = String(a.short || "").trim() || label.slice(0, 3).toUpperCase()
        return { label: label, short: tag, dir: dir }
    })
}

// Matiz (0 a 1) conforme o consumo: verde até 50%, depois vai passando por
// amarelo (70%) e laranja (85%) até o vermelho, a partir de 95%.
function usageHue(fraction) {
    var stops = [[0.50, 130], [0.70, 52], [0.85, 28], [0.95, 0]]
    if (fraction <= stops[0][0]) return stops[0][1] / 360
    for (var i = 1; i < stops.length; i++) {
        var from = stops[i - 1], to = stops[i]
        if (fraction <= to[0])
            return (from[1] + (to[1] - from[1]) * (fraction - from[0]) / (to[0] - from[0])) / 360
    }
    return 0
}

// Cor do número: a do texto normal enquanto há folga, depois a escala da barra,
// mais clara em tema escuro e mais escura em tema claro para continuar legível.
function percentColor(win, normal, background) {
    var used = fraction(win)
    if (used <= 0.5) return normal
    return Qt.hsla(usageHue(used), 0.9, background.hslLightness < 0.5 ? 0.62 : 0.32, 1)
}
