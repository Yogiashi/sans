import type { RequestHandler } from "msw";

/** テストで使う API のモック。外部への通信はテストではすべてここで差し替える。 */
export const handlers: RequestHandler[] = [];
