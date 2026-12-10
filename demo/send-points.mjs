// Fixed synthetic points for two vehicles created by prepare.sql.
const base = (process.env.API_URL || "http://localhost:8080/api").replace(/\/$/, "");
const password = process.env.DEMO_PASSWORD;
if (!password) throw new Error("Set DEMO_PASSWORD in the environment");

async function request(path, method, payload, token) {
    const headers = {"Content-Type": "application/json"};
    if (token) headers.Authorization = "Bearer " + token;
    const response = await fetch(base + path, {
        method, headers, body: JSON.stringify(payload), signal: AbortSignal.timeout(12000)
    });
    if (!response.ok) throw new Error(method + " " + path + " returned HTTP " + response.status);
    return response.json();
}

const {token} = await request("/auth/login", "POST", {username: "demo-device", password});
const trips = [
    {id: 1, latitude: 56.220904, longitude: 43.937408},
    {id: 2, latitude: 56.317664, longitude: 43.983279}
];
await Promise.all(trips.map(async ({id, ...position}) => {
    const car = await request("/cars/coordinates/" + id, "PATCH", position, token);
    console.log(`ТС ${id}: пробег ${car.kilometrage} км, остаток до ТО-1 ${car.kmBeforeTo1} км`);
}));
