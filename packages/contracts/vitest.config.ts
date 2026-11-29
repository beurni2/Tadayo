import { defineConfig } from "vitest/config";

// The mock smoke test starts Prism, which takes a few seconds to read the document.
// Temporal values compared by every matcher (tests/src/temporal-equality.ts).
export default defineConfig({
  test: {
    include: ["src/**/*.test.ts"],
    setupFiles: ["../../tests/src/temporal-equality.ts"],
    testTimeout: 60_000,
    hookTimeout: 60_000,
  },
});
