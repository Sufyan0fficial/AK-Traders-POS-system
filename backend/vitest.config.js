import { defineConfig } from "vitest/config";
export default defineConfig({
  test: {
    testTimeout: 60000, hookTimeout: 120000,
    // Each test file starts its own in-memory MongoDB; run files serially.
    fileParallelism: false,
    env: { NODE_ENV: "test", JWT_SECRET: "test-secret" },
  },
});
