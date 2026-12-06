import { setupServer } from "msw/node";

import { handlers } from "./handlers";

/** テスト（Node）で通信を横取りする MSW のサーバー。 */
export const server = setupServer(...handlers);
