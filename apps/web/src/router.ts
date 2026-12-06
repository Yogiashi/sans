import { QueryClient } from "@tanstack/react-query";
import { createRouter } from "@tanstack/react-router";

import { routeTree } from "./routeTree.gen";

/** アプリ全体で使う TanStack Query のクライアント。 */
export const queryClient = new QueryClient();

/** アプリのルーター。テストでも同じ定義から作る。 */
export function createAppRouter() {
  return createRouter({ routeTree });
}

declare module "@tanstack/react-router" {
  interface Register {
    router: ReturnType<typeof createAppRouter>;
  }
}
