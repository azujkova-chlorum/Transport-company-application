import assert from 'node:assert/strict';

const baseUrl = new URL(process.env.DEFENSE_API_URL || 'http://127.0.0.1:8080/api');
const password = process.env.DEFENSE_PASSWORD;
assert(['127.0.0.1', 'localhost', '[::1]'].includes(baseUrl.hostname),
    'Verify the demonstration on an isolated local backend');
assert(baseUrl.pathname === '/api' && !baseUrl.username && !baseUrl.password
    && !baseUrl.search && !baseUrl.hash, 'Use the backend API root');
assert(password, 'Set DEFENSE_PASSWORD');

const logins = {
    admin: 'Технический директор',
    dispatcher: 'Диспетчер',
    inspector: 'Контролер',
    medic: 'Медик',
    mechanic: 'Мастер',
    device: 'Устройство',
};

async function request(method, path, expectedStatus, token, data) {
    const headers = {};
    if (token) headers.Authorization = 'Bearer ' + token;
    if (data !== undefined) headers['Content-Type'] = 'application/json';
    const response = await fetch(baseUrl.href + path, {
        method, headers, body: data === undefined ? undefined : JSON.stringify(data),
        signal: AbortSignal.timeout(15000),
    });
    assert.equal(response.status, expectedStatus, method + ' ' + path);
    if (response.headers.get('content-type')?.includes('json')) return response.json();
    await response.arrayBuffer();
    return undefined;
}

const tokens = {};
for (const [role, username] of Object.entries(logins)) {
    const auth = await request('POST', '/auth/login', 200, undefined, {username, password});
    assert.equal(auth.username, username);
    assert(auth.token);
    tokens[role] = auth.token;
}
const users = await request('GET', '/users', 200, tokens.admin);
assert.deepEqual(users.map(user => user.login).sort(), Object.values(logins).sort());
const board = await request('GET', '/release/board', 200, tokens.dispatcher);
assert.deepEqual(board.map(car => car.garageNo).sort(),
    ['101', '115', '203', '227', '304', '318', '417', '426', '508', '519']);
assert.equal(board.filter(car => car.status === 'ON_LINE').length, 2);
assert.equal(board.find(car => car.garageNo === '318').status, 'BLOCKED');
assert(board.find(car => car.garageNo === '417').reasons.some(reason => reason.includes('повторный')));
assert(board.find(car => car.garageNo === '203').reasons.some(reason => reason.includes('Просрочено')));
const waybills = await request('GET', '/waybills', 200, tokens.dispatcher);
assert.equal(waybills.length, 4);
assert.equal(waybills.filter(waybill => waybill.closed).length, 2);
assert.equal((await request('GET', '/inspections/cars', 200, tokens.inspector)).length, 10);
const drivers = await request('GET', '/medical-checks', 200, tokens.medic);
assert.equal(drivers.length, 12);
const orders = await request('GET', '/work-orders', 200, tokens.mechanic);
assert(orders.some(order => order.source === 'PLAN' && order.closedReason === 'DONE'));
assert(orders.some(order => order.source === 'PLAN' && order.closedReason === 'CANCELLED'));
await request('GET', '/cars', 403, tokens.device);

console.log('Six distinct logins, 10 vehicles, 12 drivers, release board and four waybills verified.');

// Invoke the same application service that updates the averages after nightly history transfer.
await request('GET', '/cars/update-avg-km', 200, tokens.admin);
const [cars, data, report] = await Promise.all([
    request('GET', '/cars', 200, tokens.admin),
    request('GET', '/financial-report/data', 200, tokens.admin),
    request('GET', '/financial-report', 200, tokens.dispatcher),
]);
await request('PUT', '/financial-report/data', 403, tokens.dispatcher, data);
await request('GET', '/correcting', 403, tokens.dispatcher);
assert.equal(report.carFinancialReports.length, cars.length);
assert.equal((await request('GET', '/calendar/maint-cars', 200, tokens.dispatcher)).calendar.length, cars.length);

const actions = [
    ['To1', 'factTo1', 'kmBeforeTo1', data.to1Cost],
    ['To2', 'factTo2', 'kmBeforeTo2', data.to2Cost],
    ['Kr', 'factKr', 'kmBeforeKr', data.krCost],
];
const summary = {year: 0, cost: 0};
for (const car of cars) {
    const row = report.carFinancialReports.find(entry => entry.id === car.id);
    assert(row);
    assert.equal(row.avgKilometrage, car.avgKilometrage);
    assert(car.avgKilometrage > 120 && car.avgKilometrage < 320);
    const year = car.avgKilometrage * data.numWorkingDays;
    assert(Math.abs(row.yearKilometrage - year) < 1e-8);
    summary.year += year;
    for (const [name, interval, remaining, price] of actions) {
        const number = Math.trunc(year / car[interval]) + Number(car[remaining] <= 0);
        assert.equal(row['numOf' + name], number);
        assert.equal(row['costOf' + name], number * price);
        summary.cost += number * price;
    }
}
assert(Math.abs(report.totalKilometrage - summary.year) < 1e-7);
assert.equal(report.totalCosts, summary.cost);
for (const [name] of actions) {
    assert.equal(report['totalNumOf' + name], report.carFinancialReports.reduce((total, row) => total + row['numOf' + name], 0));
    assert.equal(report['totalCost' + name], report.carFinancialReports.reduce((total, row) => total + row['costOf' + name], 0));
}
console.log('Annual forecast matched the inputs for every car and fleet totals.');
console.log(JSON.stringify({
    yearlyKm: Math.round(report.totalKilometrage * 1000) / 1000,
    maintenance: {to1: report.totalNumOfTo1, to2: report.totalNumOfTo2, kr: report.totalNumOfKr},
    rubles: report.totalCosts,
}));
