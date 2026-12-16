'use strict';

const crypto = require('node:crypto');
const express = require('express');

const app = express();
const port = Number(process.env.PORT || 3000);
const companyTimeZone = 'Asia/Kolkata';

function environmentNumber(name, fallback, min, max) {
  const raw = process.env[name];
  if (raw === undefined || raw.trim() === '') return fallback;
  const value = Number(raw);
  if (!Number.isFinite(value) || value < min || value > max) {
    throw new Error(`${name} must be a number between ${min} and ${max}.`);
  }
  return value;
}

const officeLatitude = environmentNumber('OFFICE_LATITUDE', 10.0211, -90, 90);
const officeLongitude = environmentNumber('OFFICE_LONGITUDE', 76.9424, -180, 180);
const officeRadiusMeters = environmentNumber('OFFICE_RADIUS_METERS', 200, 1, 100000);

const employee = {
  id: 'EMP-1001',
  employeeCode: 'REBS-1001',
  firstName: 'Aarav',
  lastName: 'Mehta',
  fullName: 'Aarav Mehta',
  email: 'aarav.mehta@example.com',
  phone: '+91 98765 43210',
  jobTitle: 'People Operations Associate',
  department: 'People & Culture',
  manager: 'Nisha Kapoor',
  office: {
    name: process.env.OFFICE_NAME || 'REBS Corporate Office',
    address: process.env.OFFICE_ADDRESS || 'Demo office GPS location (10.0211, 76.9424)',
    latitude: officeLatitude,
    longitude: officeLongitude,
    allowedRadiusMeters: officeRadiusMeters,
    timeZone: companyTimeZone,
  },
};

function companyDate(date = new Date()) {
  const parts = new Intl.DateTimeFormat('en-CA', {
    timeZone: companyTimeZone,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).formatToParts(date);
  const value = Object.fromEntries(parts.map((part) => [part.type, part.value]));
  return `${value.year}-${value.month}-${value.day}`;
}

function shiftDate(dateString, days) {
  const date = new Date(`${dateString}T12:00:00Z`);
  date.setUTCDate(date.getUTCDate() + days);
  return date.toISOString().slice(0, 10);
}

function timestampAt(dateString, hour, minute) {
  const paddedHour = String(hour).padStart(2, '0');
  const paddedMinute = String(minute).padStart(2, '0');
  return new Date(`${dateString}T${paddedHour}:${paddedMinute}:00+05:30`).toISOString();
}

const today = companyDate();
const attendanceRecords = [
  { date: shiftDate(today, -1), checkIn: timestampAt(shiftDate(today, -1), 9, 2), checkOut: timestampAt(shiftDate(today, -1), 18, 6), status: 'complete' },
  { date: shiftDate(today, -2), checkIn: timestampAt(shiftDate(today, -2), 9, 11), checkOut: timestampAt(shiftDate(today, -2), 18, 18), status: 'complete' },
  { date: shiftDate(today, -3), checkIn: timestampAt(shiftDate(today, -3), 8, 56), checkOut: timestampAt(shiftDate(today, -3), 17, 52), status: 'complete' },
  { date: shiftDate(today, -4), checkIn: timestampAt(shiftDate(today, -4), 9, 7), checkOut: timestampAt(shiftDate(today, -4), 18, 2), status: 'complete' },
  { date: shiftDate(today, -5), checkIn: timestampAt(shiftDate(today, -5), 9, 0), checkOut: timestampAt(shiftDate(today, -5), 17, 45), status: 'complete' },
].sort((a, b) => b.date.localeCompare(a.date));

const leaveRequests = [
  {
    id: 'LEV-2001',
    employeeId: employee.id,
    type: 'casual',
    startDate: shiftDate(today, 8),
    endDate: shiftDate(today, 9),
    numberOfDays: 2,
    reason: 'Family commitment out of town',
    status: 'pending',
    submittedAt: timestampAt(today, 10, 15),
  },
  {
    id: 'LEV-1994',
    employeeId: employee.id,
    type: 'sick',
    startDate: shiftDate(today, -10),
    endDate: shiftDate(today, -10),
    numberOfDays: 1,
    reason: 'Recovery from seasonal fever',
    status: 'approved',
    submittedAt: timestampAt(shiftDate(today, -12), 11, 20),
  },
];

const leaveEntitlements = { casual: 12, sick: 10 };
const attendanceEventResults = new Map();

app.disable('x-powered-by');
app.use(express.json({ limit: '64kb' }));

function errorResponse(res, status, code, message, details) {
  return res.status(status).json({
    success: false,
    error: { code, message, ...(details ? { details } : {}) },
  });
}

function scenarioFor(req) {
  return String(req.get('x-mock-scenario') || req.query.scenario || 'success')
    .trim()
    .toLowerCase();
}

function scenarioMiddleware(req, res, next) {
  const scenario = scenarioFor(req);
  req.mockScenario = scenario;

  if (scenario === 'server_error' || scenario === 'http_500') {
    return errorResponse(res, 500, 'MOCK_SERVER_ERROR', 'Simulated server error.');
  }

  if (
    ['duplicate_conflict', 'duplicate_attendance_conflict'].includes(scenario) &&
    req.method === 'POST' &&
    req.path === '/attendance/events'
  ) {
    return errorResponse(
      res,
      409,
      'DUPLICATE_ATTENDANCE_EVENT',
      'The scenario simulates an attendance event conflict.',
    );
  }

  if (
    scenario === 'leave_validation_rejection' &&
    req.method === 'POST' &&
    req.path === '/leave/requests'
  ) {
    return errorResponse(
      res,
      422,
      'LEAVE_VALIDATION_REJECTED',
      'The scenario simulates a leave validation rejection.',
    );
  }

  const delayMs = scenario === 'slow' || scenario === 'slow_response'
    ? Number(process.env.MOCK_SLOW_DELAY_MS || 2000)
    : scenario === 'timeout'
      ? Number(process.env.MOCK_TIMEOUT_DELAY_MS || 15000)
      : 0;

  if (delayMs > 0) {
    return setTimeout(() => {
      if (!res.destroyed) next();
    }, delayMs);
  }

  return next();
}

app.use(scenarioMiddleware);

app.get('/health', (req, res) => {
  res.json({ success: true, data: { status: 'ok', timeZone: companyTimeZone } });
});

app.get('/employee/me', (req, res) => {
  res.json({ success: true, data: employee });
});

app.get('/attendance', (req, res) => {
  const month = req.query.month;
  if (month !== undefined && !/^\d{4}-(0[1-9]|1[0-2])$/.test(month)) {
    return errorResponse(res, 400, 'INVALID_MONTH', 'month must use YYYY-MM format.');
  }

  const todayRecord = attendanceRecords.find((record) => record.date === companyDate()) || null;
  const records = month === undefined
    ? attendanceRecords.slice(0, 30)
    : attendanceRecords.filter((record) => record.date.startsWith(month)).slice(0, 30);
  res.json({
    success: true,
    data: {
      records,
      today: todayRecord || { date: companyDate(), checkIn: null, checkOut: null, status: 'not_started' },
      timeZone: companyTimeZone,
    },
  });
});

app.post('/attendance/events', (req, res) => {
  const { eventId, type, timestamp, latitude, longitude } = req.body || {};

  if (typeof eventId !== 'string' || !/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(eventId)) {
    return errorResponse(res, 400, 'INVALID_EVENT_ID', 'eventId must be a UUID.');
  }

  if (attendanceEventResults.has(eventId)) {
    return res.status(200).json({
      success: true,
      data: attendanceEventResults.get(eventId),
      replayed: true,
    });
  }

  if (!['check_in', 'check_out'].includes(type)) {
    return errorResponse(res, 400, 'INVALID_ATTENDANCE_TYPE', 'type must be check_in or check_out.');
  }

  const occurredAt = new Date(timestamp);
  if (!timestamp || Number.isNaN(occurredAt.getTime())) {
    return errorResponse(res, 400, 'INVALID_TIMESTAMP', 'timestamp must be a valid ISO date-time.');
  }

  if (!Number.isFinite(latitude) || latitude < -90 || latitude > 90 || !Number.isFinite(longitude) || longitude < -180 || longitude > 180) {
    return errorResponse(res, 400, 'INVALID_COORDINATES', 'Valid latitude and longitude are required.');
  }

  const distanceMeters = distanceBetweenMeters(
    latitude,
    longitude,
    employee.office.latitude,
    employee.office.longitude,
  );
  if (distanceMeters > employee.office.allowedRadiusMeters) {
    return errorResponse(res, 422, 'OUTSIDE_OFFICE_GEOFENCE', `Attendance must be recorded within ${employee.office.allowedRadiusMeters} metres of the office.`, {
      distanceMeters: Math.round(distanceMeters),
      allowedRadiusMeters: employee.office.allowedRadiusMeters,
    });
  }

  const date = typeof req.body.localDate === 'string' && /^\d{4}-\d{2}-\d{2}$/.test(req.body.localDate)
    ? req.body.localDate
    : companyDate(occurredAt);
  let record = attendanceRecords.find((item) => item.date === date);

  if (type === 'check_in') {
    if (record?.checkIn) {
      return errorResponse(res, 409, 'ALREADY_CHECKED_IN', 'A check-in already exists for this working day.');
    }
    if (!record) {
      record = { date, checkIn: null, checkOut: null, status: 'in_progress' };
      attendanceRecords.push(record);
    }
    record.checkIn = occurredAt.toISOString();
    record.status = 'in_progress';
  } else {
    if (!record?.checkIn) {
      return errorResponse(res, 409, 'CHECK_IN_REQUIRED', 'Check in before checking out.');
    }
    if (record.checkOut) {
      return errorResponse(res, 409, 'ALREADY_CHECKED_OUT', 'A check-out already exists for this working day.');
    }
    if (occurredAt < new Date(record.checkIn)) {
      return errorResponse(res, 422, 'CHECK_OUT_BEFORE_CHECK_IN', 'Check-out time cannot be before check-in.');
    }
    record.checkOut = occurredAt.toISOString();
    record.status = 'complete';
  }

  attendanceRecords.sort((a, b) => b.date.localeCompare(a.date));
  const result = {
    eventId,
    employeeId: employee.id,
    type,
    timestamp: occurredAt.toISOString(),
    latitude,
    longitude,
    distanceFromOfficeMeters: Math.round(distanceMeters),
    date,
    status: 'accepted',
  };
  attendanceEventResults.set(eventId, result);
  return res.status(201).json({ success: true, data: result });
});

function leaveUsage(type) {
  return leaveRequests
    .filter((request) => request.type === type && ['pending', 'approved'].includes(request.status))
    .reduce((usage, request) => {
      usage[request.status] += request.numberOfDays;
      return usage;
    }, { pending: 0, approved: 0 });
}

function leaveBalance() {
  return Object.fromEntries(Object.entries(leaveEntitlements).map(([type, total]) => {
    const usage = leaveUsage(type);
    return [type, {
      total,
      approved: usage.approved,
      pending: usage.pending,
      available: Math.max(0, total - usage.approved - usage.pending),
    }];
  }));
}

app.get('/leave/balance', (req, res) => {
  res.json({ success: true, data: { employeeId: employee.id, balances: leaveBalance() } });
});

app.get('/leave/requests', (req, res) => {
  res.json({ success: true, data: { requests: leaveRequests } });
});

function isRealDate(value) {
  if (typeof value !== 'string' || !/^\d{4}-\d{2}-\d{2}$/.test(value)) return false;
  const date = new Date(`${value}T00:00:00Z`);
  return !Number.isNaN(date.getTime()) && date.toISOString().slice(0, 10) === value;
}

function inclusiveDays(startDate, endDate) {
  const start = Date.parse(`${startDate}T00:00:00Z`);
  const end = Date.parse(`${endDate}T00:00:00Z`);
  return Math.floor((end - start) / 86400000) + 1;
}

function rangesOverlap(startA, endA, startB, endB) {
  return startA <= endB && startB <= endA;
}

app.post('/leave/requests', (req, res) => {
  const { type, startDate, endDate, reason } = req.body || {};
  const issues = [];

  if (!['casual', 'sick'].includes(type)) issues.push('Choose casual or sick leave.');
  if (!isRealDate(startDate) || !isRealDate(endDate)) issues.push('Start and end dates must be valid YYYY-MM-DD dates.');
  if (isRealDate(startDate) && isRealDate(endDate) && startDate > endDate) issues.push('End date must be on or after start date.');
  if (isRealDate(startDate) && startDate < companyDate()) issues.push('Leave cannot start in the past.');
  if (typeof reason !== 'string' || reason.trim().length < 10) issues.push('Reason must contain at least 10 non-whitespace characters.');

  if (issues.length > 0) {
    return errorResponse(res, 422, 'LEAVE_VALIDATION_FAILED', 'Please correct the leave request.', issues);
  }

  const numberOfDays = inclusiveDays(startDate, endDate);
  const overlap = leaveRequests.find((request) =>
    ['pending', 'approved'].includes(request.status) &&
    rangesOverlap(startDate, endDate, request.startDate, request.endDate));
  if (overlap) {
    return errorResponse(res, 409, 'OVERLAPPING_LEAVE', 'The requested dates overlap a pending or approved leave request.', {
      conflictingRequestId: overlap.id,
    });
  }

  const balance = leaveBalance()[type];
  if (numberOfDays > balance.available) {
    return errorResponse(res, 422, 'INSUFFICIENT_LEAVE_BALANCE', 'The requested days exceed the available leave balance.', {
      available: balance.available,
      requested: numberOfDays,
    });
  }

  const request = {
    id: `LEV-${crypto.randomUUID()}`,
    employeeId: employee.id,
    type,
    startDate,
    endDate,
    numberOfDays,
    reason: reason.trim(),
    status: 'pending',
    submittedAt: new Date().toISOString(),
  };
  leaveRequests.unshift(request);
  return res.status(201).json({ success: true, data: request });
});

app.use((req, res) => {
  errorResponse(res, 404, 'NOT_FOUND', `No route for ${req.method} ${req.path}.`);
});

app.use((error, req, res, next) => {
  if (res.headersSent) return next(error);
  if (error instanceof SyntaxError && error.status === 400 && 'body' in error) {
    return errorResponse(res, 400, 'INVALID_JSON', 'Request body must be valid JSON.');
  }
  console.error(error);
  return errorResponse(res, 500, 'INTERNAL_SERVER_ERROR', 'An unexpected server error occurred.');
});

if (require.main === module) {
  app.listen(port, '0.0.0.0', () => {
    console.log(`REBS HRMS mock API listening on http://0.0.0.0:${port}`);
    console.log(`Company time zone: ${companyTimeZone}; office radius: ${employee.office.allowedRadiusMeters} metres`);
  });
}

function distanceBetweenMeters(latitudeA, longitudeA, latitudeB, longitudeB) {
  const radians = (degrees) => (degrees * Math.PI) / 180;
  const earthRadiusMeters = 6371000;
  const latitudeDelta = radians(latitudeB - latitudeA);
  const longitudeDelta = radians(longitudeB - longitudeA);
  const a = Math.sin(latitudeDelta / 2) ** 2 +
    Math.cos(radians(latitudeA)) * Math.cos(radians(latitudeB)) *
    Math.sin(longitudeDelta / 2) ** 2;
  return earthRadiusMeters * 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1 - a));
}

module.exports = { app };
