import react from "@vitejs/plugin-react";
import { defineConfig } from "vitest/config";

export default defineConfig({
  plugins: [react()],
  resolve: {
    tsconfigPaths: true,
  },
  test: {
    environment: "jsdom",
    include: ["src/**/*.test.{ts,tsx}"],
    setupFiles: ["./vitest.setup.ts"],
    coverage: {
      provider: "v8",
      include: ["src/shared/**/*.ts"],
      exclude: ["**/*.test.ts", "src/generated/**"],
      thresholds: {
        lines: 80,
        branches: 75,
      },
    },
  },
});
