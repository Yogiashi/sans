// ESLint の設定（apps/web・e2e・packages、ルートの playwright.config.ts）。規則を選んだ理由は .claude/rules/web.md
import js from "@eslint/js";
import pluginQuery from "@tanstack/eslint-plugin-query";
import pluginRouter from "@tanstack/eslint-plugin-router";
import prettier from "eslint-config-prettier";
import reactHooks from "eslint-plugin-react-hooks";
import reactRefresh from "eslint-plugin-react-refresh";
import unicorn from "eslint-plugin-unicorn";
import { defineConfig, globalIgnores } from "eslint/config";
import globals from "globals";
import tseslint from "typescript-eslint";

const DANGEROUS_HTML_MESSAGE =
  "dangerouslySetInnerHTML は XSS の原因になるため使わない。どうしても必要なら、理由を書いてその行だけ外す";

export default defineConfig([
  globalIgnores([
    "**/node_modules/",
    "**/dist/",
    "**/playwright-report/",
    "**/test-results/",
    // TanStack Router が生成する
    "apps/web/src/routeTree.gen.ts",
    // Hey API が生成する（docs/adr/0006-generate-api-client-from-openapi.md）
    "packages/api-client/src/client/",
  ]),
  {
    files: [
      "apps/web/**/*.{ts,tsx}",
      "e2e/**/*.ts",
      "packages/**/*.ts",
      "playwright.config.ts",
    ],
    extends: [js.configs.recommended, tseslint.configs.recommendedTypeChecked],
    languageOptions: {
      parserOptions: {
        projectService: {
          // ルートには tsconfig がないため、ルートの playwright.config.ts は e2e の tsconfig で型を読む
          allowDefaultProject: ["playwright.config.ts"],
          defaultProject: "e2e/tsconfig.json",
        },
        tsconfigRootDir: import.meta.dirname,
      },
    },
    plugins: { unicorn },
    rules: {
      "max-lines": [
        "error",
        { max: 500, skipBlankLines: false, skipComments: false },
      ],
      "max-lines-per-function": [
        "error",
        { max: 50, skipBlankLines: true, skipComments: true },
      ],
      complexity: ["error", 10],
      "unicorn/filename-case": [
        "error",
        {
          case: "kebabCase",
          // TanStack Router のファイル名の決まり（__root、$id など）
          ignore: [String.raw`^__root\.tsx$`, String.raw`^\$`],
        },
      ],
    },
  },
  {
    files: ["apps/web/src/**/*.{ts,tsx}"],
    extends: [
      reactHooks.configs.flat.recommended,
      reactRefresh.configs.vite,
      pluginQuery.configs["flat/recommended"],
      pluginRouter.configs["flat/recommended"],
    ],
    languageOptions: { globals: globals.browser },
    rules: {
      "no-restricted-syntax": [
        "error",
        {
          selector: "JSXAttribute[name.name='dangerouslySetInnerHTML']",
          message: DANGEROUS_HTML_MESSAGE,
        },
        {
          selector: "Property[key.name='dangerouslySetInnerHTML']",
          message: DANGEROUS_HTML_MESSAGE,
        },
      ],
    },
  },
  {
    // ルートのファイルは、TanStack Router のプラグインがコンポーネントを分けて（autoCodeSplitting）
    // 画面の自動更新を扱う。shadcn/ui のコンポーネントは、バリアントの定義も export する決まった形のため
    files: ["apps/web/src/routes/**", "apps/web/src/components/ui/**"],
    rules: { "react-refresh/only-export-components": "off" },
  },
  {
    // テストは describe の中が長くなるため
    files: ["**/*.test.{ts,tsx}", "e2e/**/*.spec.ts"],
    rules: { "max-lines-per-function": "off" },
  },
  // 整形は Prettier に任せる（最後に置く）
  prettier,
]);
