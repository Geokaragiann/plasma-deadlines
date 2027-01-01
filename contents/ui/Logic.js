.pragma library

var minute = 60000
var day = 1440
var presets = [10080, 1440, 60, 15, 0]
var maxLead = 5256000 // ten years, in minutes

function pad(n) {
    return n < 10 ? "0" + n : String(n)
}

function dateText(ms) {
    var d = new Date(ms)
    return d.getFullYear() + "-" + pad(d.getMonth() + 1) + "-" + pad(d.getDate())
}

function timeText(ms) {
    var d = new Date(ms)
    return pad(d.getHours()) + ":" + pad(d.getMinutes())
}

function parseDue(date, time) {
    var d = /^(\d{4})-(\d{2})-(\d{2})$/.exec(date.trim())
    var t = /^(\d{1,2}):(\d{2})$/.exec(time.trim() || "23:59")
    if (!d || !t)
        return NaN
    var y = Number(d[1]), m = Number(d[2]), a = Number(d[3])
    var h = Number(t[1]), n = Number(t[2])
    if (y < 1000 || m < 1 || m > 12 || a < 1 || a > 31 || h > 23 || n > 59)
        return NaN
    var value = new Date(y, m - 1, a, h, n, 0, 0)
    // Reject invalid dates and times skipped by daylight saving.
    if (value.getFullYear() !== y || value.getMonth() !== m - 1 ||
            value.getDate() !== a || value.getHours() !== h || value.getMinutes() !== n)
        return NaN
    return value.getTime()
}

function countdown(due, now) {
    if (due <= now)
        return "Expired"
    var left = Math.ceil((due - now) / minute)
    return Math.floor(left / day) + "d " + pad(Math.floor(left % day / 60)) + "h " + pad(left % 60) + "m"
}

function normalizeOffsets(values) {
    var unique = []
    for (var i = 0; i < values.length; i++) {
        var value = values[i]
        if (typeof value !== "number" || !isFinite(value) || Math.floor(value) !== value || value < 0 || value > maxLead)
            throw new Error("Reminders must be whole minutes between 0 and 10 years.")
        if (unique.indexOf(value) === -1)
            unique.push(value)
    }
    return unique.sort(function(a,b) { return b - a })
}

function parseCustom(input) {
    if (input.length > 1024)
        throw new Error("Please shorten the list of custom reminders.")
    if (!input.trim())
        return []
    var entries = input.split(",")
    var offsets = []
    for (var i = 0; i < entries.length; i++) {
        var match = /^(\d+)\s*([mhd])$/i.exec(entries[i].trim())
        if (!match)
            throw new Error("Use comma-separated values such as 30m, 2h, 3d.")
        var scale = {m: 1, h: 60, d: day}[match[2].toLowerCase()]
        offsets.push(Number(match[1]) * scale)
    }
    return normalizeOffsets(offsets)
}

function offsetText(offset) {
    if (offset > 0 && offset % day === 0)
        return offset / day + "d"
    if (offset > 0 && offset % 60 === 0)
        return offset / 60 + "h"
    return offset + "m"
}

function active(event, now) {
    return !event.completed && event.due > now
}

function tagsFrom(text, known) {
    var names = [], keys = []
    var choices = (known || []).map(function(t) { return t.toLowerCase() })
    text.split(",").forEach(function(part) {
        var name = part.replace(/[<>]/g, "").trim().replace(/\s+/g, " ")
        if (/^internship$/i.test(name)) name = "Internships"
        if (/^exam$/i.test(name)) name = "Exams"
        var key = name.toLowerCase()
        if (!key || keys.indexOf(key) >= 0)
            return
        keys.push(key)
        var i = choices.indexOf(key)
        names.push(i < 0 ? name : known[i])
    })
    return names
}

function tagList(events) {
    return tagsFrom("University,Internships,Exams,Projects," + events.map(function(e) { return (e.tags || []).join(",") }).join(","))
        .sort(function(a,b) { return a.localeCompare(b) })
}

function visibleEvents(events, now, showPast, tag, query) {
    query = (query || "").trim().toLowerCase()
    return events.filter(function(e) {
        if (query && (e.title + " " + (e.tags || []).join(" ")).toLowerCase().indexOf(query) < 0)
            return false
        if (tag && !(e.tags || []).some(function(t) { return t.toLowerCase() === tag.toLowerCase() }))
            return false
        return showPast ? !active(e, now) : active(e, now)
    }).sort(function(a,b) {
        return showPast ? b.due - a.due : a.due - b.due
    })
}

function decode(serialized) {
    if (typeof serialized !== "string")
        throw new Error("Event storage is unavailable.")
    var events = JSON.parse(serialized || "[]")
    if (!Array.isArray(events))
        throw new Error("Invalid event storage.")
    var ids = []
    return events.map(function(e) {
        if (!e || typeof e.id !== "string" || !e.id || ids.indexOf(e.id) !== -1 ||
                typeof e.title !== "string" || !e.title.trim() ||
                typeof e.due !== "number" || !isFinite(new Date(e.due).getTime()) ||
                typeof e.completed !== "boolean" ||
                !Array.isArray(e.reminders) || !Array.isArray(e.sent))
            throw new Error("Invalid event data.")
        ids.push(e.id)
        return {
            id: e.id, title: e.title, due: e.due, repeat: ["daily", "weekly", "monthly", "yearly"].indexOf(e.repeat) >= 0 ? e.repeat : "", repeatDay: e.repeatDay || new Date(e.due).getDate(), link: typeof e.link === "string" ? e.link : "",
            tags: Array.isArray(e.tags) ? tagsFrom(e.tags.join(",")) : [],
            color: typeof e.color === "string" && /^#[0-9a-f]{6}$/i.test(e.color) ? e.color : "",
            completed: !!e.completed,
            reminders: normalizeOffsets(e.reminders),
            sent: normalizeOffsets(e.sent)
        }
    })
}

// Editing a date re-arms reminders. Adding an already elapsed lead time does not
// produce a stale alert. A reminder whose threshold is in the current minute
// can still fire immediately.
function prepareEvent(draft, previous, now) {
    var reminders = normalizeOffsets(draft.reminders)
    var sameDate = previous && previous.due === draft.due
    var completed = typeof draft.completed === "boolean" ? draft.completed : !!(previous && previous.completed)
    var reopening = previous && previous.completed && !completed
    var sent = reminders.filter(function(offset) {
        var alreadySent = sameDate && previous.sent.indexOf(offset) !== -1
        var existingReminder = sameDate && previous.reminders.indexOf(offset) !== -1
        var threshold = draft.due - offset * minute
        return alreadySent || (reopening && threshold < now) ||
               (!existingReminder && threshold < Math.floor(now / minute) * minute)
    })
    return {
        id: previous ? previous.id : String(now) + "-" + Math.random().toString(36).slice(2),
        title: draft.title.trim(),
        link: draft.link || "",
        repeat: draft.repeat || "",
        repeatDay: sameDate && previous ? (previous.repeatDay || new Date(draft.due).getDate()) : new Date(draft.due).getDate(),
        tags: draft.tags || (previous ? previous.tags : []) || [],
        due: draft.due,
        color: draft.color || "",
        completed: completed,
        reminders: reminders,
        sent: sent
    }
}

// Mark all crossed thresholds, but send only the most recent reminder per
// event after waking/restarting. A deadline alert can catch up within five
// minutes of expiry. Older alerts for expired events are discarded.
function nextOccurrence(due, repeat, repeatDay) {
    var date = new Date(due)
    if (repeat === "daily") date.setDate(date.getDate() + 1)
    else if (repeat === "weekly") date.setDate(date.getDate() + 7)
    else if (repeat === "monthly" || repeat === "yearly") {
        var originalDay = repeatDay || date.getDate()
        date.setDate(1)
        if (repeat === "monthly") date.setMonth(date.getMonth() + 1)
        else date.setFullYear(date.getFullYear() + 1)
        var lastDay = new Date(date.getFullYear(), date.getMonth() + 1, 0).getDate()
        date.setDate(Math.min(originalDay, lastDay))
    }
    return date.getTime()
}

function collectReminders(events, now) {
    var alerts = []
    var changed = false
    var updated = events.map(function(e) {
        if (e.completed)
            return e
        if (e.repeat && now >= e.due + 5 * minute) {
            var next = e.due
            while (next <= now) {
                var following = nextOccurrence(next, e.repeat, e.repeatDay)
                if (!isFinite(following) || following <= next) break
                next = following
            }
            if (next > now) {
                e = Object.assign({}, e, {due: next, sent: e.reminders.filter(function(offset) { return next - offset * minute < now })})
                changed = true
            }
        }
        var crossed = e.reminders.filter(function(offset) {
            return e.sent.indexOf(offset) === -1 && e.due - offset * minute <= now
        })
        if (!crossed.length)
            return e
        changed = true
        var latest = Math.min.apply(null, crossed)
        if (now < e.due || (latest === 0 && now - e.due <= 5 * minute))
            alerts.push({title: e.title, due: e.due, offset: latest})
        return {
            id: e.id, title: e.title, due: e.due, repeat: e.repeat || "", repeatDay: e.repeatDay, link: e.link || "", color: e.color, tags: e.tags || [],
            completed: e.completed, reminders: e.reminders,
            sent: normalizeOffsets(e.sent.concat(crossed))
        }
    })
    return {events: updated, alerts: alerts, changed: changed}
}
