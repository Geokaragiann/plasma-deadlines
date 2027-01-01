const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

const source = fs.readFileSync(path.join(__dirname, "../contents/ui/Logic.js"), "utf8");
const logic = vm.createContext({});
vm.runInContext(source.replace(/^\.pragma library\s*/, ""), logic);
const plain = value => JSON.parse(JSON.stringify(value));
const min = 60_000;
const day = 1440 * min;
const now = new Date(2027, 0, 5, 12, 0).getTime();
const due = now + 3 * day;

assert.equal(logic.dateText(now), "2027-01-05");
assert.equal(logic.timeText(now), "12:00");
assert.equal(logic.parseDue("2027-01-05", ""), new Date(2027, 0, 5, 23, 59).getTime());
assert.equal(logic.parseDue("2028-02-29", "7:35"), new Date(2028, 1, 29, 7, 35).getTime());
for (const date of ["2027-02-29", "2027-04-31", "2027-00-01", "2027-13-01", "nope"])
    assert(Number.isNaN(logic.parseDue(date, "12:00")));
assert(Number.isNaN(logic.parseDue("2027-01-05", "24:00")));
assert(Number.isNaN(logic.parseDue("2027-01-05", "12:60")));
// Greece advances the clock from 03:00 to 04:00 in spring.
assert(Number.isNaN(logic.parseDue("2027-03-28", "03:30")));
assert.equal(logic.countdown(logic.parseDue("2027-03-29", "00:00"), logic.parseDue("2027-03-28", "00:00")), "0d 23h 00m");
assert.equal(logic.countdown(logic.parseDue("2027-11-01", "00:00"), logic.parseDue("2027-10-31", "00:00")), "1d 01h 00m");
assert.equal(logic.countdown(now + 2 * day + 4 * 60 * min + 12 * min, now), "2d 04h 12m");
assert.equal(logic.countdown(now + 1, now), "0d 00h 01m");
assert.equal(logic.countdown(now, now), "Expired");
assert.deepEqual(plain(logic.parseCustom("30m, 2h, 3d, 30m")), [4320, 120, 30]);
for (const text of ["2", "1.5h", "-1d", "30m,", "99999999d"])
    assert.throws(() => logic.parseCustom(text));

const draft = {title: " Exam ", due, color: "", reminders: [1440,60,15,0,60]};
const event = logic.prepareEvent(draft, null, now);
assert.equal(event.title, "Exam");
assert.deepEqual(plain(event.reminders), [1440,60,15,0]);
assert.deepEqual(plain(event.sent), []);
assert.equal(logic.collectReminders([event], due-day-1).alerts.length, 0);
let hit = logic.collectReminders([event], due-day);
assert.equal(hit.alerts.length, 1);
assert.equal(hit.alerts[0].offset, 1440);
assert.deepEqual(plain(hit.events[0].sent), [1440]);
assert.equal(logic.collectReminders(hit.events, due-day).alerts.length, 0);
hit = logic.collectReminders(hit.events, due - 10*min); // resume after 1h and 15m
assert.equal(hit.alerts.length, 1);
assert.equal(hit.alerts[0].offset, 15);
assert.deepEqual(plain(hit.events[0].sent), [1440,60,15]);
const decoded = logic.decode(JSON.stringify(hit.events));
assert.equal(logic.collectReminders(decoded, due - 10*min).alerts.length, 0);
hit = logic.collectReminders(decoded, due + min);
assert.equal(hit.alerts[0].offset, 0);
assert.equal(logic.collectReminders(hit.events, due+min).alerts.length, 0);
assert.equal(logic.collectReminders([event], due+6*min).alerts.length, 0);
assert.equal(logic.collectReminders([{...event,completed:true}],due-day).alerts.length,0);
const edit = logic.prepareEvent({...draft,title:"Edited"},hit.events[0],now);
assert.deepEqual(plain(edit.sent), [1440,60,15,0]);
const retime = logic.prepareEvent({...draft,due:due+day},hit.events[0],now);
assert.deepEqual(plain(retime.sent), []);
const near = logic.prepareEvent({...draft,due:now+30*min},null,now);
assert.deepEqual(plain(near.sent), [1440,60]);
const events = [
    {...event,id:"late",due:due+day},
    {...event,id:"expired",due:now},
    {...event,id:"nearest",due:now+min},
    {...event,id:"complete",due:due+2*day,completed:true},
];
assert.deepEqual(plain(logic.visibleEvents(events,now,false).map(e=>e.id)), ["nearest","late"]);
assert.deepEqual(plain(logic.visibleEvents(events,now,true).map(e=>e.id)), ["complete","expired"]);
assert.throws(()=>logic.decode("broken"));
assert.throws(()=>logic.decode(JSON.stringify([event,event])));
assert.throws(()=>logic.decode(undefined));
assert.throws(()=>logic.decode(JSON.stringify([{...event,completed:"false"}])));
assert.throws(()=>logic.parseCustom("1h,".repeat(500)+"2h"));
const complete = logic.prepareEvent({...draft,title:"Άσκηση",completed:true},event,now);
assert.equal(complete.completed,true);
assert.equal(logic.collectReminders([complete], due-min).alerts.length,0);
const reopened = logic.prepareEvent({...draft,completed:false},complete,due-30*min);
assert.deepEqual(plain(reopened.sent),[1440,60]);
assert.equal(reopened.completed,false);
assert.equal(logic.collectReminders([reopened], due-30*min).alerts.length,0);
assert.deepEqual(plain(logic.collectReminders([reopened], due-15*min).alerts),
                 [{title:"Exam",due,offset:15}]);
const noReminders = logic.prepareEvent({...draft,reminders:[]},event,now);
assert.equal(logic.collectReminders([noReminders],due).alerts.length,0);
assert.equal(logic.collectReminders([event, {...event,id:"second"}],due-day).alerts.length,2);
assert.deepEqual(plain(logic.decode(JSON.stringify([complete]))[0]),plain(complete));
console.log("PASS: date/time, DST, countdown, validation, sorting, expiry, reminder catch-up, deduplication and persistence");
