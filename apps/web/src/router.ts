import { QueryClient } from "@tanstack/react-query";
import { type RouterHistory, createRouter } from "@tanstack/react-router";

import { routeTree } from "./routeTree.gen";

/** アプリ全体で使う TanStack Query のクライアント。 */
export const queryClient = new QueryClient();

/** アプリのルーター。テストでは履歴（createMemoryHistory など）を渡して同じ定義から作る。 */
export function createAppRouter(history?: RouterHistory) {
  return createRouter({ routeTree, history });
}

declare module "@tanstack/react-router" {
  interface Register {
    router: ReturnType<typeof createAppRouter>;
  }
}
