'use strict';

const { after, before, test } = require('node:test');
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const { app } = require('../server');

let server;
let baseUrl;

before(async () => {
  server = app.listen(0, '127.0.0.1');
  await new Promise((resolve, reject) => {
    server.once('listening', resolve);
    server.once('error', reject);
  });
  baseUrl = `http://127.0.0.1:${server.address().port}`;
});

after(async () => {
  if (server) await new Promise((resolve, reject) => server.close((error) => error ? reject(error) : resolve()));
});

function companyDate(date = new Date()) {
  const parts = new Intl.DateTimeFormat('en-CA', {
    timeZone: 'Asia/Kolkata',
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).formatToParts(date);
  const value = Object.fromEntries(parts.map((part) => [part.type, part.value]));
  return `${value.year}-${value.month}-${value.day}`;
}

async function request(path, options) {
  const response = await fetch(`${baseUrl}${path}`, options);
  return { status: response.status, body: await response.json() };
}

test('profile, attendance history, and leave information are available', async () => {
  const [profile, attendance, balance, requests] = await Promise.all([
    request('/employee/me'),
    request('/attendance'),
    request('/leave/balance'),
    request('/leave/requests'),
  ]);

  assert.equal(profile.status, 200);
  assert.equal(profile.body.data.id, 'EMP-1001');
  assert.equal(attendance.status, 200);
  assert.ok(attendance.body.data.records.length >= 5);
  const month = companyDate().slice(0, 7);
  const monthAttendance = await request(`/attendance?month=${month}`);
  assert.equal(monthAttendance.status, 200);
  assert.ok(monthAttendance.body.data.records.every((record) => record.date.startsWith(month)));
  assert.equal((await request('/attendance?month=2026-13')).status, 400);
  assert.equal(balance.body.data.balances.casual.available, 10);
  assert.equal(balance.body.data.balances.sick.available, 9);
  assert.equal(requests.body.data.requests.length, 2);
});

test('attendance enforces check-in order and replays an accepted UUID idempotently', async () => {
  const date = companyDate();
  const checkInId = crypto.randomUUID();
  const timestamp = new Date().toISOString();
  const body = {
    eventId: checkInId,
    type: 'check_in',
    timestamp,
    localDate: date,
    latitude: 10.0211,
    longitude: 76.9424,
  };
  const json = { 'content-type': 'application/json' };

  const checkoutFirst = await request('/attendance/events', {
    method: 'POST', headers: json,
    body: JSON.stringify({ ...body, eventId: crypto.randomUUID(), type: 'check_out' }),
  });
  assert.equal(checkoutFirst.status, 409);
  assert.equal(checkoutFirst.body.error.code, 'CHECK_IN_REQUIRED');

  const accepted = await request('/attendance/events', {
    method: 'POST', headers: json, body: JSON.stringify(body),
  });
  assert.equal(accepted.status, 201);

  const replay = await request('/attendance/events', {
    method: 'POST', headers: json, body: JSON.stringify(body),
  });
  assert.equal(replay.status, 200);
  assert.equal(replay.body.replayed, true);

  const duplicate = await request('/attendance/events', {
    method: 'POST', headers: json,
    body: JSON.stringify({ ...body, eventId: crypto.randomUUID() }),
  });
  assert.equal(duplicate.status, 409);
  assert.equal(duplicate.body.error.code, 'ALREADY_CHECKED_IN');

  const checkout = await request('/attendance/events', {
    method: 'POST', headers: json,
    body: JSON.stringify({
      ...body,
      eventId: crypto.randomUUID(),
      type: 'check_out',
      timestamp: new Date(Date.now() + 1000).toISOString(),
    }),
  });
  assert.equal(checkout.status, 201);
});

test('attendance rejects a location outside the office geofence', async () => {
  const result = await request('/attendance/events', {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify({
      eventId: crypto.randomUUID(),
      type: 'check_in',
      timestamp: new Date().toISOString(),
      localDate: companyDate(),
      latitude: 13.1,
      longitude: 77.7,
    }),
  });
  assert.equal(result.status, 422);
  assert.equal(result.body.error.code, 'OUTSIDE_OFFICE_GEOFENCE');
});

test('leave validates reason, counts calendar days, and rejects overlaps', async () => {
  const headers = { 'content-type': 'application/json' };
  const shortReason = await request('/leave/requests', {
    method: 'POST', headers,
    body: JSON.stringify({ type: 'casual', startDate: '2030-01-01', endDate: '2030-01-02', reason: 'Too short' }),
  });
  assert.equal(shortReason.status, 422);

  const startDate = new Date();
  startDate.setDate(startDate.getDate() + 30);
  const endDate = new Date(startDate);
  endDate.setDate(endDate.getDate() + 1);
  const toDate = (date) => date.toISOString().slice(0, 10);
  const body = {
    type: 'casual',
    startDate: toDate(startDate),
    endDate: toDate(endDate),
    reason: 'Family commitment out of town',
  };

  const created = await request('/leave/requests', {
    method: 'POST', headers, body: JSON.stringify(body),
  });
  assert.equal(created.status, 201);
  assert.equal(created.body.data.numberOfDays, 2);

  const overlap = await request('/leave/requests', {
    method: 'POST', headers, body: JSON.stringify(body),
  });
  assert.equal(overlap.status, 409);
  assert.equal(overlap.body.error.code, 'OVERLAPPING_LEAVE');
});

test('request scenarios return the configured conflict, validation, server, slow, and timeout results', async () => {
  const attendance = {
    method: 'POST',
    headers: { 'content-type': 'application/json', 'x-mock-scenario': 'duplicate_conflict' },
    body: JSON.stringify({}),
  };
  assert.equal((await request('/attendance/events', attendance)).status, 409);

  const leave = await request('/leave/requests', {
    method: 'POST',
    headers: { 'content-type': 'application/json', 'x-mock-scenario': 'leave_validation_rejection' },
    body: JSON.stringify({}),
  });
  assert.equal(leave.status, 422);

  const serverError = await request('/employee/me', { headers: { 'x-mock-scenario': 'server_error' } });
  assert.equal(serverError.status, 500);

  const originalSlowDelay = process.env.MOCK_SLOW_DELAY_MS;
  const originalTimeoutDelay = process.env.MOCK_TIMEOUT_DELAY_MS;
  process.env.MOCK_SLOW_DELAY_MS = '20';
  process.env.MOCK_TIMEOUT_DELAY_MS = '40';
  try {
    const slow = await request('/health', { headers: { 'x-mock-scenario': 'slow' } });
    assert.equal(slow.status, 200);

    const timeoutScenario = await request('/health', { headers: { 'x-mock-scenario': 'timeout' } });
    assert.equal(timeoutScenario.status, 200);
  } finally {
    if (originalSlowDelay === undefined) delete process.env.MOCK_SLOW_DELAY_MS;
    else process.env.MOCK_SLOW_DELAY_MS = originalSlowDelay;
    if (originalTimeoutDelay === undefined) delete process.env.MOCK_TIMEOUT_DELAY_MS;
    else process.env.MOCK_TIMEOUT_DELAY_MS = originalTimeoutDelay;
  }
});
