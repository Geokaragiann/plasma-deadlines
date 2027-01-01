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
        if (/^internships?$/i.test(name)) name = "Internships"
        if (/^exams?$/i.test(name)) name = "Exams"
        var key = name.toLowerCase()
        if (!key || keys.indexOf(key) >= 0)
            return
        keys.push(key)
        var i = choices.indexOf(key)
        names.push(i < 0 ? name : known[i])
    })
    return names
}

var defaultTags = ["University", "Internships", "Exams", "Projects"]
var palette = ["#9dc5ff", "#9bd5ae", "#ff8e8e", "#cfb0fc", "#edc584", "#82d9d4", "#f0a8cf", "#a9b5ed", "#b9d985", "#ffc29a", "#e4e6ea"]

function tagList(events) {
    return tagsFrom(events.map(function(e) { return (e.tags || []).join(",") }).join(","))
        .sort(function(a,b) { return a.localeCompare(b) })
}

function tagIndex(catalog, name) {
    return catalog.findIndex(function(t) { return t.name.toLowerCase() === name.toLowerCase() })
}

function ensureTags(catalog, names) {
    var next = catalog.slice()
    tagsFrom(names.join(",")).forEach(function(name) {
        if (tagIndex(next, name) >= 0) return
        var used = next.map(function(t) { return t.color })
        var color = palette.find(function(c) { return used.indexOf(c) < 0 }) || palette[next.length % palette.length]
        next.push({name: name, color: color})
    })
    return next
}

function decodeCatalog(raw, events, legacy) {
    var result = []
    if (raw === "") {
        result = ensureTags([], defaultTags)
        if (legacy && typeof legacy === "object")
            Object.keys(legacy).forEach(function(name) {
                if (/^#[0-9a-f]{6}$/i.test(legacy[name])) {
                    result = ensureTags(result, [name])
                    var i = tagIndex(result, tagsFrom(name)[0] || "")
                    if (i >= 0) result[i] = {name: result[i].name, color: legacy[name]}
                }
            })
    } else {
        var items = JSON.parse(raw)
        if (!Array.isArray(items)) throw new Error("Invalid tags")
        items.forEach(function(t) {
            if (!t || typeof t.name !== "string" || !/^#[0-9a-f]{6}$/i.test(t.color))
                throw new Error("Invalid tag")
            var name = tagsFrom(t.name)[0]
            if (!name || tagIndex(result, name) >= 0) return
            result.push({name: name, color: t.color})
        })
    }
    return ensureTags(result, tagList(events))
}

// Ignore reminder bookkeeping when detecting concurrent edits.
function editFingerprint(e) {
    if (!e) return ""
    return JSON.stringify([e.id, e.title, e.due, e.tags, e.link || "", e.repeat || "",
        e.repeatUntil || "", e.repeatDay, e.repeatTime, e.completed, e.reminders])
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
            id: e.id, title: e.title, due: e.due, repeat: ["daily", "weekly", "monthly", "yearly"].indexOf(e.repeat) >= 0 ? e.repeat : "", repeatDay: Number.isInteger(e.repeatDay) && e.repeatDay >= 1 && e.repeatDay <= 31 ? e.repeatDay : new Date(e.due).getDate(),
            repeatTime: typeof e.repeatTime === "string" && /^([01]\d|2[0-3]):[0-5]\d$/.test(e.repeatTime) ? e.repeatTime : timeText(e.due),
            repeatUntil: typeof e.repeatUntil === "string" && isFinite(parseDue(e.repeatUntil, "12:00")) ? e.repeatUntil : "",
            repeatSent: reminderCursors(e.repeatSent, e.reminders),
            link: typeof e.link === "string" ? e.link : "",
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
    var sameSeries = sameDate && previous.repeat === (draft.repeat || "")
    var completed = typeof draft.completed === "boolean" ? draft.completed : !!(previous && previous.completed)
    var reopening = previous && previous.completed && !completed
    var sent = reminders.filter(function(offset) {
        var alreadySent = sameDate && previous.sent.indexOf(offset) !== -1
        var existingReminder = sameDate && previous.reminders.indexOf(offset) !== -1
        var threshold = draft.due - offset * minute
        return alreadySent || (reopening && threshold < now) ||
               (!existingReminder && threshold < Math.floor(now / minute) * minute)
    })
    var entry = {
        id: previous ? previous.id : String(now) + "-" + Math.random().toString(36).slice(2),
        title: draft.title.trim(),
        link: draft.link || "",
        repeat: draft.repeat || "",
        repeatDay: sameSeries ? (previous.repeatDay || new Date(draft.due).getDate()) : new Date(draft.due).getDate(),
        repeatTime: sameSeries ? (previous.repeatTime || timeText(draft.due)) : timeText(draft.due),
        repeatUntil: draft.repeat ? (draft.repeatUntil || "") : "",
        repeatSent: sameDate && previous && previous.repeat === draft.repeat ?
                    reminderCursors(previous.repeatSent, reminders) : {},
        tags: draft.tags || (previous ? previous.tags : []) || [],
        due: draft.due,
        color: draft.color || "",
        completed: completed,
        reminders: reminders,
        sent: sent
    }
    if (entry.repeat) {
        // Suppress stale thresholds on creation/reschedule, including overlapping future occurrences.
        var boundary = Math.floor(now / minute) * minute - 1
        entry.reminders.forEach(function(offset) {
            if (sameDate && previous.repeat === entry.repeat && previous.reminders.indexOf(offset) >= 0 && !reopening)
                return
            var latest = latestCrossed(entry, offset, boundary)
            if (latest !== null) entry.repeatSent[offset] = latest
        })
    }
    return entry
}

// Mark all crossed thresholds, but send only the most recent reminder per
// event after waking/restarting. A deadline alert can catch up within five
// minutes of expiry. Older alerts for expired events are discarded.
function reminderCursors(raw, reminders) {
    var next = {}
    if (raw && typeof raw === "object") reminders.forEach(function(offset) {
        var value = raw[offset]
        if (typeof value === "number" && isFinite(new Date(value).getTime())) next[offset] = value
    })
    return next
}

function nextOccurrence(due, repeat, repeatDay, repeatTime) {
    var date = new Date(due)
    // Move the calendar at noon before applying the intended wall-clock time.
    var clock = (repeatTime || timeText(due)).split(":")
    date.setHours(12, 0, 0, 0)
    if (repeat === "daily") date.setDate(date.getDate() + 1)
    else if (repeat === "weekly") date.setDate(date.getDate() + 7)
    else if (repeat === "monthly" || repeat === "yearly") {
        var originalDay = repeatDay || date.getDate()
        date.setDate(1)
        if (repeat === "monthly") date.setMonth(date.getMonth() + 1)
        else date.setFullYear(date.getFullYear() + 1)
        var lastDay = new Date(date.getFullYear(), date.getMonth() + 1, 0).getDate()
        date.setDate(Math.min(originalDay, lastDay))
    } else return NaN
    date.setHours(Number(clock[0]), Number(clock[1]), 0, 0)
    return date.getTime()
}

function nextFor(e, due) {
    var next = nextOccurrence(due, e.repeat, e.repeatDay, e.repeatTime)
    return isFinite(next) && next > due && (!e.repeatUntil || dateText(next) <= e.repeatUntil) ? next : NaN
}

function latestCrossed(e, offset, now) {
    var limit = now + offset * minute
    if (e.due > limit) return null
    var due = e.due
    // Fast-forward long gaps for daily/weekly series while keeping the local clock.
    if (e.repeat === "daily" || e.repeat === "weekly") {
        var step = e.repeat === "daily" ? 1 : 7
        var end = e.repeatUntil ? Math.min(limit, parseDue(e.repeatUntil, "23:59")) : limit
        var jumps = Math.max(0, Math.floor((end - due) / (step * day * minute)) - 2)
        if (jumps) {
            var date = new Date(due), clock = (e.repeatTime || timeText(due)).split(":")
            date.setHours(12, 0, 0, 0)
            date.setDate(date.getDate() + jumps * step)
            date.setHours(Number(clock[0]), Number(clock[1]), 0, 0)
            if (date.getTime() <= limit) due = date.getTime()
        }
    }
    while (true) {
        var next = nextFor(e, due)
        if (!isFinite(next) || next > limit) return due
        due = next
    }
}

function completeOccurrence(e, now) {
    var next = nextFor(e, e.due)
    if (!isFinite(next)) return Object.assign({}, e, {completed: true})
    // Previously delivered advance reminders are retained for the next occurrence.
    return Object.assign({}, e, {due: next, sent: [], completed: false})
}

function collectReminders(events, now) {
    var alerts = []
    var changed = false
    var updated = events.map(function(e) {
        if (e.completed) return e
        if (e.repeat) {
            var cursors = reminderCursors(e.repeatSent, e.reminders)
            var byDue = {}
            e.reminders.forEach(function(offset) {
                var last = cursors[offset] || (e.sent.indexOf(offset) >= 0 ? e.due : -Infinity)
                var due = latestCrossed(e, offset, now)
                if (due === null || due <= last) return
                cursors[offset] = due
                changed = true
                if (due > now || (offset === 0 && now - due <= 5 * minute)) {
                    var existing = byDue[due]
                    if (!existing || offset < existing.offset)
                        byDue[due] = {title: e.title, due: due, offset: offset}
                }
            })
            Object.keys(byDue).forEach(function(key) { alerts.push(byDue[key]) })
            var current = e.due
            if (current <= now) {
                var latest = latestCrossed(e, 0, now)
                var following = nextFor(e, latest)
                current = isFinite(following) ? following : latest
            }
            if (current !== e.due) changed = true
            return Object.assign({}, e, {due: current, repeatSent: cursors,
                sent: e.reminders.filter(function(offset) { return cursors[offset] >= current ||
                    (current === e.due && e.sent.indexOf(offset) >= 0) })})
        }
        var crossed = e.reminders.filter(function(offset) {
            return e.sent.indexOf(offset) === -1 && e.due - offset * minute <= now
        })
        if (!crossed.length) return e
        changed = true
        var latestOffset = Math.min.apply(null, crossed)
        if (now < e.due || (latestOffset === 0 && now - e.due <= 5 * minute))
            alerts.push({title: e.title, due: e.due, offset: latestOffset})
        return Object.assign({}, e, {sent: normalizeOffsets(e.sent.concat(crossed))})
    })
    return {events: updated, alerts: alerts, changed: changed}
}

// The event list, tag catalog and durable reminder outbox are one atomic state.
function encodeState(events, tags, pending) {
    return JSON.stringify({events: events, tags: tags, pending: pending})
}

function decodeState(raw) {
    var data = JSON.parse(raw)
    if (!data || !Array.isArray(data.events) || !Array.isArray(data.tags) || !Array.isArray(data.pending))
        throw new Error("Invalid deadline storage.")
    var events = decode(JSON.stringify(data.events))
    var tags = decodeCatalog(JSON.stringify(data.tags), events)
    var pending = data.pending.map(function(alert) {
        if (!alert || typeof alert.title !== "string" || typeof alert.message !== "string")
            throw new Error("Invalid pending reminder.")
        return {title: alert.title, message: alert.message}
    })
    return {events: events, tags: tags, pending: pending}
}
