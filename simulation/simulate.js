// Имитация бортовых устройств. Для каждого транспортного средства
// строится маршрут через Mapbox Directions API, после чего точки
// маршрута по очереди отправляются на сервер системы.
//
// Запуск (Node.js 18+):
//   MAPBOX_TOKEN=<ключ> DEVICE_PASSWORD=<пароль> node simulate.js

const API_URL = process.env.API_URL ?? 'http://localhost:8080/api';
const DEVICE_LOGIN = process.env.DEVICE_LOGIN ?? 'Устройство';
const DEVICE_PASSWORD = process.env.DEVICE_PASSWORD;
const MAPBOX_TOKEN = process.env.MAPBOX_TOKEN;
const STEP_MS = Number(process.env.STEP_MS ?? 2000);

// id ТС, начало и конец маршрута в формате [долгота, широта]
const TRIPS = [
  { carId: 1,  from: [43.937408, 56.219904], to: [44.079786, 56.298771] },
  { carId: 2,  from: [43.983279, 56.316664], to: [43.858164, 56.345193] },
  { carId: 3,  from: [44.009619, 56.257559], to: [44.031928, 56.300267] },
  { carId: 4,  from: [44.057927, 56.352712], to: [43.851628, 56.293964] },
  { carId: 5,  from: [43.892313, 56.288791], to: [44.102454, 56.209763] },
  { carId: 6,  from: [43.768631, 56.309760], to: [43.950451, 56.325273] },
  { carId: 7,  from: [43.890134, 56.200315], to: [43.936946, 56.218987] },
  { carId: 8,  from: [44.085328, 56.243411], to: [44.049560, 56.276179] },
  { carId: 9,  from: [44.066605, 56.299817], to: [44.100259, 56.238347] },
  { carId: 10, from: [43.924463, 56.339637], to: [43.804546, 56.382661] },
];

const RETRIES = 3;

const pause = (ms) => new Promise((resolve) => setTimeout(resolve, ms));

class HttpError extends Error {
  constructor(method, url, status) {
    super(`${method} ${url}: HTTP ${status}`);
    this.status = status;
  }
}

// Запрос с повтором при сетевой ошибке или сбое сервера (5xx)
async function requestJson(url, options = {}) {
  const method = options.method ?? 'GET';
  for (let attempt = 1; ; attempt++) {
    try {
      const response = await fetch(url, options);
      if (!response.ok) throw new HttpError(method, url, response.status);
      return await response.json();
    } catch (error) {
      const temporary =
        !(error instanceof HttpError) || error.status >= 500;
      if (!temporary || attempt === RETRIES) throw error;
      await pause(500 * attempt);
    }
  }
}

// Получение JWT для учетной записи устройства. Токен общий для всех
// маршрутов; при истечении срока он запрашивается заново один раз.
let session = null;

async function authorize() {
  const { token } = await requestJson(`${API_URL}/auth/login`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      username: DEVICE_LOGIN,
      password: DEVICE_PASSWORD,
    }),
  });
  return token;
}

// Маршрут по дорогам между двумя точками -> массив { latitude, longitude }
async function loadRoute(from, to) {
  const points = `${from.join(',')};${to.join(',')}`;
  const url = new URL(
    `https://api.mapbox.com/directions/v5/mapbox/driving/${points}`);
  url.searchParams.set('geometries', 'geojson');
  url.searchParams.set('overview', 'full');
  url.searchParams.set('access_token', MAPBOX_TOKEN);

  const data = await requestJson(url);
  const route = data.routes?.[0];
  if (!route) {
    const why = data.message ?? data.code;
    throw new Error(`Mapbox не нашел маршрут: ${why}`);
  }
  // в GeoJSON точка записана как [долгота, широта]
  return route.geometry.coordinates
    .map(([longitude, latitude]) => ({ latitude, longitude }));
}

function sendPosition(token, carId, position) {
  return requestJson(`${API_URL}/cars/coordinates/${carId}`, {
    method: 'PATCH',
    headers: {
      'Content-Type': 'application/json',
      Authorization: `Bearer ${token}`,
    },
    body: JSON.stringify(position),
  });
}

async function reportPosition(carId, position) {
  const current = session;
  const token = await current;
  let car;
  try {
    car = await sendPosition(token, carId, position);
  } catch (error) {
    if (error.status !== 401 && error.status !== 403) throw error;
    // срок действия токена истек: один общий повторный вход
    if (session === current) session = authorize();
    car = await sendPosition(await session, carId, position);
  }
  console.log(`ТС ${car.id}: пробег ${car.kilometrage} км, `
    + `координаты ${car.latitude}, ${car.longitude}`);
}

async function drive({ carId, from, to }) {
  const route = await loadRoute(from, to);
  for (const position of route) {
    try {
      await reportPosition(carId, position);
    } catch (error) {
      console.warn(`ТС ${carId}: ${error.message}`);
    }
    await pause(STEP_MS);
  }
}

async function main() {
  if (!MAPBOX_TOKEN || !DEVICE_PASSWORD) {
    console.error(
      'Задайте переменные окружения MAPBOX_TOKEN и DEVICE_PASSWORD');
    process.exit(1);
  }
  session = authorize();
  await session;
  const results = await Promise.allSettled(TRIPS.map(drive));
  results
    .filter((result) => result.status === 'rejected')
    .forEach((result) => console.error(result.reason.message));
}

main();
