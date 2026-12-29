import { defineConfig } from 'vitest/config';

export default defineConfig({
  base: './',
  envDir: false,
  define: {
    'import.meta.env.VITE_ENABLE_TEST_HOOKS': JSON.stringify(process.env.VITE_ENABLE_TEST_HOOKS ?? 'false'),
  },
  test: { include: ['tests/unit/**/*.test.ts'] },
  build: { target: 'es2022', chunkSizeWarningLimit: 750 },
});
