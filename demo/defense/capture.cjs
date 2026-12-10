const assert = require('node:assert/strict');
const path = require('node:path');
const {mkdir} = require('node:fs/promises');
const {chromium} = require(process.env.PLAYWRIGHT_PACKAGE || 'playwright');

const url = new URL(process.env.DEFENSE_FRONTEND_URL || 'http://127.0.0.1:3000');
const output = path.resolve(process.env.DEFENSE_SCREENSHOTS || 'defense-screens');
const password = process.env.DEFENSE_PASSWORD;
assert(password, 'Set DEFENSE_PASSWORD');
assert(['127.0.0.1', 'localhost', '[::1]'].includes(url.hostname), 'Use an isolated local frontend');

const labels = {
    admin: 'Технический директор', dispatcher: 'Диспетчер',
    inspector: 'Контролер', medic: 'Медик', mechanic: 'Мастер',
};
const errors = [];

async function photo(page, name) {
    await page.evaluate(() => document.fonts.ready.then(() => true));
    await page.screenshot({path: path.join(output, name + '.png'), animations: 'disabled'});
    console.log(name);
}

async function login(browser, role) {
    const page = await browser.newPage({
        viewport: {width: 1920, height: 1080}, deviceScaleFactor: 1, locale: 'ru-RU',
    });
    page.on('pageerror', error => errors.push(error.message));
    await page.goto(url.href);
    await page.locator('#username').waitFor();
    if (role === 'admin') {
        await page.locator('#username').fill(labels.admin);
        await photo(page, '13-login');
    }
    await page.locator('#username').fill(labels[role]);
    await page.locator('#password').fill(password);
    const response = page.waitForResponse(result => new URL(result.url()).pathname === '/api/auth/login');
    await page.getByRole('button', {name: 'Войти'}).click();
    assert.equal((await response).status(), 200);
    await page.getByText(labels[role], {exact: true}).waitFor();
    return page;
}

async function section(page, id, selector) {
    await page.locator('#mySidenav #' + id).click();
    if (selector) await page.locator(selector).first().waitFor();
}

async function waitForVisibleTiles(page) {
    const active = await page.waitForFunction(() => {
        const layer = document.querySelector('.leaflet-tile-pane');
        const main = document.querySelector('#main');
        if (!layer || !main || document.querySelector('.leaflet-zoom-anim')) return false;

        const menu = document.querySelector('#mySidenav').getBoundingClientRect();
        const header = document.querySelector('.main-header').getBoundingClientRect();
        const tiles = [...layer.querySelectorAll('.leaflet-tile-container:last-child img.leaflet-tile')];
        const visible = tiles.filter(tile => {
            const bounds = tile.getBoundingClientRect();
            return bounds.right > menu.right && bounds.left < innerWidth
                && bounds.bottom > header.bottom && bounds.top < innerHeight;
        });
        if (visible.length < 20 || visible.some(tile =>
            !tile.complete || !tile.naturalWidth || !tile.classList.contains('leaflet-tile-loaded'))) return false;
        return visible.length;
    }, null, {timeout: 35000});
    return active.jsonValue();
}

async function captureMap(page) {
    // Some managed environments need Node's trusted HTTPS proxy to deliver the
    // original provider images to Chromium. This never substitutes tiles.
    if (process.env.DEFENSE_OSM_RELAY === '1') {
        await page.route('https://tile.openstreetmap.org/**', async route => {
            try {
                const result = await fetch(route.request().url(), {
                    headers: {'User-Agent': 'Autopark-Thesis-Defense/1.0 (Chromium capture)', Referer: url.origin + '/'},
                    signal: AbortSignal.timeout(15000),
                });
                const contentType = result.headers.get('content-type') || '';
                if (!result.ok || !contentType.startsWith('image/')) throw Error('OSM tile unavailable');
                await route.fulfill({status: result.status, contentType, body: Buffer.from(await result.arrayBuffer())});
            } catch {
                await route.abort();
            }
        });
    }
    await section(page, 'map', '.leaflet-marker-icon');
    await page.locator('.leaflet-control-zoom-in').click();
    await waitForVisibleTiles(page);
    await page.mouse.move(970, 510);
    await page.mouse.down();
    await page.mouse.move(1225, 507, {steps: 24});
    await page.mouse.up();
    const tiles = await waitForVisibleTiles(page);
    const markers = page.locator('img.leaflet-marker-icon');
    await page.waitForFunction(() => [...document.querySelectorAll('img.leaflet-marker-icon')]
        .every(icon => icon.complete && icon.naturalWidth));
    const colors = await markers.evaluateAll(icons => icons.map(icon => {
        const canvas = document.createElement('canvas');
        canvas.width = icon.naturalWidth;
        canvas.height = icon.naturalHeight;
        const context = canvas.getContext('2d');
        context.drawImage(icon, 0, 0);
        const pixels = context.getImageData(0, 0, canvas.width, canvas.height).data;
        const counts = {green: 0, yellow: 0, red: 0};
        for (let i = 0; i < pixels.length; i += 4) {
            const [red, green, blue, alpha] = pixels.subarray(i, i + 4);
            if (alpha < 128 || blue > 80) continue;
            if (red > 150 && green > 150) counts.yellow++;
            else if (red > 150 && green < 80) counts.red++;
            else if (green > 150 && red < 80) counts.green++;
        }
        return Object.entries(counts).sort((first, second) => second[1] - first[1])[0][0];
    }));
    assert.equal(colors.length, 10);
    const colorCounts = Object.fromEntries(['green', 'yellow', 'red'].map(color =>
        [color, colors.filter(value => value === color).length]));
    assert.deepEqual(colorCounts, {green: 5, yellow: 3, red: 2});
    for (const marker of await markers.all()) {
        const bounds = await marker.boundingBox();
        assert(bounds.x >= 160 && bounds.x + bounds.width < 1920 && bounds.y >= 60 && bounds.y + bounds.height < 1080);
    }
    await photo(page, '15-map');
    await markers.nth(colors.indexOf('yellow')).click();
    const popup = page.locator('.leaflet-popup-content');
    for (const field of ['Номер:', 'ТО-1 через:', 'ТО-2 через:', 'КР через:']) {
        await popup.getByText(field, {exact: true}).waitFor();
    }
    const popupTiles = await waitForVisibleTiles(page);
    await photo(page, '15-map-card');
    console.log('Visible OSM tiles loaded in full:', tiles, popupTiles, 'marker counts:', colorCounts);
}

async function run() {
    await mkdir(output, {recursive: true});
    const browser = await chromium.launch({executablePath: process.env.CHROMIUM_BINARY || undefined});
    try {
        const admin = await login(browser, 'admin');
        const dispatcher = await login(browser, 'dispatcher');
        const inspector = await login(browser, 'inspector');
        const medic = await login(browser, 'medic');
        const mechanic = await login(browser, 'mechanic');

        await section(dispatcher, 'release', '.rl-table');
        const release = dispatcher.locator('.rl-table').first();
        await release.getByText('227', {exact: true}).waitFor();
        await release.getByText('Просрочено техническое обслуживание или ремонт').first().waitFor();
        assert.equal(await release.getByRole('button', {name: 'Вернуть с линии'}).count(), 2);
        await photo(dispatcher, '14-release');
        const waybills = dispatcher.locator('.rl-table').nth(1);
        await waybills.locator('tr').nth(4).scrollIntoViewIfNeeded();
        await photo(dispatcher, '14-waybills');
        await captureMap(dispatcher);

        await section(admin, 'cars', '.cars-table tr.row');
        await admin.locator('.cars-table tr.row').filter({hasText: '3205'}).click();
        await admin.locator('.info-container').waitFor();
        await admin.locator('.chart-container canvas, .chart-container svg').first().waitFor();
        await photo(admin, '16-cars');

        await section(admin, 'drivers', '.table-container');
        await admin.getByText('Лапшин', {exact: true}).waitFor();
        await photo(admin, '17-drivers');

        await section(inspector, 'inspection', '.insp-car');
        await inspector.locator('.insp-car').filter({hasText: 'Т307АК152'}).click();
        await inspector.getByRole('button', {name: 'Всё исправно', exact: true}).click();
        await inspector.locator('.insp-item').filter({hasText: 'Тормозная система'})
            .getByRole('button', {name: 'Неисправно', exact: true}).click();
        await inspector.getByPlaceholder('Что именно неисправно?').fill('Падение давления при удержании педали');
        await photo(inspector, '18-inspection');

        await section(medic, 'medical', '.rl-table');
        await medic.getByText('не проводился', {exact: true}).first().waitFor();
        await medic.getByText(/^не допущен в/).first().waitFor();
        await photo(medic, '19-medical');

        await section(mechanic, 'orders', '.wo');
        await mechanic.locator('.wo.plan').getByText('Взять в работу').first().waitFor();
        await photo(mechanic, '20-orders-active');
        const cancelled = mechanic.getByText('Отменена после изменения нормативов', {exact: true});
        await cancelled.scrollIntoViewIfNeeded();
        await mechanic.getByText('ТО выполнено', {exact: true}).first().waitFor();
        await photo(mechanic, '20-orders-closed');

        await section(admin, 'users', '.users-table');
        await admin.getByRole('cell', {name: 'Устройство', exact: true}).waitFor();
        assert.equal(await admin.locator('.users-table tr').count(), 7);
        await photo(admin, '21-users');

        await section(admin, 'correcting', '.correcting-btn:not([disabled])');
        assert.equal(await admin.getByLabel('Климатический район').inputValue(), 'TEMPERATE');
        await photo(admin, '22-correcting');

        await section(dispatcher, 'calendar', '.calendar-item');
        await dispatcher.locator('.calendar-item').nth(9).waitFor();
        await photo(dispatcher, '23-calendar');

        for (const [role, page] of [['admin', admin], ['dispatcher', dispatcher]]) {
            await section(page, 'report', '.financial-cars-table .row');
            await page.locator('.financial-cars-table .row').nth(9).waitFor();
            assert.equal(await page.getByLabel('Стоимость ТО-1').isDisabled(), role === 'dispatcher');
            await photo(page, '24-finance-' + role);
        }
        assert.deepEqual(errors, []);
    } finally {
        await browser.close();
    }
}

run().catch(error => {
    console.error(error);
    process.exitCode = 1;
});
