import { defineConfig } from "vitest/config";

// Temporal values compared by every matcher (tests/src/temporal-equality.ts).
export default defineConfig({
  test: { include: ["src/**/*.test.ts"], setupFiles: ["../../tests/src/temporal-equality.ts"] },
});
