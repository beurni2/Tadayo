import { temporalValuesCompared } from "../temporal-canary.ts";

// vitest.privacy.config.ts loads ../temporal-equality.ts, so every matcher compares Temporal values.
temporalValuesCompared();
