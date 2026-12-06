import babel from "@rolldown/plugin-babel";
import tailwindcss from "@tailwindcss/vite";
import { tanstackRouter } from "@tanstack/router-plugin/vite";
import react, { reactCompilerPreset } from "@vitejs/plugin-react";
import { defineConfig } from "vite";

export default defineConfig({
  plugins: [
    // src/routes/ からルートの定義（src/routeTree.gen.ts）を作る。react より前に置く必要がある。
    // 設定は tsr.config.json に置き、CI で生成し直す CLI（tsr generate）と共有する
    tanstackRouter(),
    react(),
    // React Compiler は Babel 版を使う（plugin-react の Rust 版は試験的なため）
    babel({ presets: [reactCompilerPreset()] }),
    tailwindcss(),
  ],
  // tsconfig の paths（@/ → src/）をそのまま使う
  resolve: { tsconfigPaths: true },
});
