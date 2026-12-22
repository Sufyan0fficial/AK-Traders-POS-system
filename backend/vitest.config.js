import { defineConfig } from "vitest/config";
export default defineConfig({
  test: { testTimeout: 60000, hookTimeout: 120000, env: { NODE_ENV: "test", JWT_SECRET: "test-secret" } },
});
