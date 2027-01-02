// These tests need no database. Fake keys are enough.
process.env.SUPABASE_URL = "http://localhost:1";
process.env.SUPABASE_ANON_KEY = "test-key";

const request = require("supertest");
const app = require("../src/app");

describe("basics", () => {
    test("health check works", async () => {
        const res = await request(app).get("/api/v1/health");
        expect(res.status).toBe(200);
        expect(res.body.success).toBe(true);
    });

    test("unknown address gives 404", async () => {
        const res = await request(app).get("/api/v1/nothing-here");
        expect(res.status).toBe(404);
    });
});

describe("private data needs a login", () => {
    const paths = [
        "/auth/me", "/users", "/roles", "/academic-years", "/classes", "/sections",
        "/subjects", "/class-subjects", "/staff", "/teacher-assignments", "/students",
        "/guardians", "/student-guardians", "/enrollments", "/school/settings",
        "/leave", "/leave-types", "/leave-balances", "/my/profile"
    ];

    test.each(paths)("%s is blocked without a token", async (path) => {
        const res = await request(app).get(`/api/v1${path}`);
        expect(res.status).toBe(401);
    });

    test("Super Admin pages are blocked without a token", async () => {
        const res = await request(app).get("/api/v1/platform/schools");
        expect(res.status).toBe(401);
    });
});

describe("login", () => {
    test("empty login is rejected", async () => {
        const res = await request(app).post("/api/v1/auth/login").send({});
        expect(res.status).toBe(400);
    });

    test("sixth wrong attempt is blocked", async () => {
        const body = { email: "limit@test.com" };
        for (let i = 0; i < 5; i += 1) {
            await request(app).post("/api/v1/auth/login").send(body);
        }
        const res = await request(app).post("/api/v1/auth/login").send(body);
        expect(res.status).toBe(429);
    });
});