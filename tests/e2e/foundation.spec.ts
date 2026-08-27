import AxeBuilder from "@axe-core/playwright";
import { expect, test } from "@playwright/test";

test("renders the public foundation page without serious accessibility violations", async ({
  page,
}) => {
  await page.goto("/");

  await expect(
    page.getByRole("heading", {
      level: 1,
      name: "Carbon reporting built on auditable evidence.",
    }),
  ).toBeVisible();

  const scan = await new AxeBuilder({ page }).analyze();
  const blockingViolations = scan.violations.filter(
    ({ impact }) => impact === "critical" || impact === "serious",
  );

  expect(blockingViolations).toEqual([]);
});

test("exposes a minimal liveness response", async ({ request }) => {
  const response = await request.get("/api/health/live");

  expect(response.ok()).toBe(true);
  await expect(response.json()).resolves.toEqual({ status: "ok" });
});
