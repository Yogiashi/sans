import "@testing-library/jest-dom/vitest";
import { cleanup } from "@testing-library/react";
import { afterAll, afterEach, beforeAll, vi } from "vitest";

import { server } from "@/mocks/server";

// モックしていない通信はエラーにする（テストが外部に届かないようにするため）
beforeAll(() => server.listen({ onUnhandledFrame: "error" }));
afterEach(() => {
  server.resetHandlers();
  cleanup();
});
afterAll(() => server.close());

// jsdom は scrollTo を実装していない。TanStack Router が画面の移動のたびに呼ぶため差し替える
vi.spyOn(window, "scrollTo").mockImplementation(() => undefined);
