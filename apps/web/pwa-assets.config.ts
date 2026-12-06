import {
  defineConfig,
  minimal2023Preset,
} from "@vite-pwa/assets-generator/config";

// public/icon.svg から、同じ場所にアイコンを作る（pnpm pwa:icons）。生成した画像はコミットする
export default defineConfig({
  preset: minimal2023Preset,
  images: ["public/icon.svg"],
  headLinkOptions: { preset: "2023" },
});
