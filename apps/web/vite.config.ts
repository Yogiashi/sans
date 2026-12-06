import babel from "@rolldown/plugin-babel";
import react, { reactCompilerPreset } from "@vitejs/plugin-react";
import { defineConfig } from "vite";

export default defineConfig({
  // React Compiler は Babel 版を使う（plugin-react の Rust 版は試験的なため）
  plugins: [react(), babel({ presets: [reactCompilerPreset()] })],
});
