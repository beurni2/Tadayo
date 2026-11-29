import { temporalValuesCompared } from "../../../tests/src/temporal-canary.ts";

// This package's vitest.config.ts loads tests/src/temporal-equality.ts, so every matcher compares
// Temporal values.
temporalValuesCompared();
