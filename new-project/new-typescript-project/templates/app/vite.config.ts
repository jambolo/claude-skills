import { defineConfig } from 'vitest/config';

// Relative asset paths so the build works under a GitHub Pages project path
// (https://<owner>.github.io/<repo>/). Imported from "vitest/config" so the
// `test` block is typed.
export default defineConfig({
  base: './',
  build: {
    outDir: 'dist',
    emptyOutDir: true,
  },
  test: {
    include: ['src/**/*.test.ts'],
  },
});
