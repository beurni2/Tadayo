import { temporalValuesCompared } from "../temporal-canary.ts";

// vitest.db.config.ts loads ../temporal-equality.ts, so every matcher compares Temporal values.
temporalValuesCompared();
